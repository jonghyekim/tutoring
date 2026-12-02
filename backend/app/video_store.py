"""Uploaded class videos on the backend disk.

Every video gets its own folder below the storage root:

    <root>/videos/<id>/video.<ext>     the file exactly as it was uploaded
    <root>/videos/<id>/thumbnail.jpg   one frame, when it could be decoded
    <root>/videos/<id>/meta.json       what the API answers for the video
    <root>/videos/<id>/transcript.json what was said, once somebody asked for
                                       a summary (see video_summaries.py)
    <root>/videos/<id>/summary.json    the summary made from it

FFmpeg reads the file and encodes the thumbnail. It is used through PyAV,
whose wheels bundle the FFmpeg libraries, so nothing has to be installed on
the machine besides `pip install -r requirements.txt`.
"""

from __future__ import annotations

import json
import re
import shutil
import uuid
from dataclasses import asdict, dataclass
from datetime import datetime, timezone
from fractions import Fraction
from pathlib import Path

import av
from av.error import FFmpegError

# Extension -> Content-Type the player receives. `.mov` and `.m4v` are sent as
# mp4 on purpose: Chrome refuses `video/quicktime` even when it can decode the
# H.264 stream inside.
VIDEO_TYPES = {
    ".mp4": "video/mp4",
    ".m4v": "video/mp4",
    ".mov": "video/mp4",
    ".webm": "video/webm",
}

_ID_PATTERN = re.compile(r"[0-9a-f]{32}")
_THUMBNAIL_MAX_WIDTH = 640
_FILE_NAME_MAX_LENGTH = 200


class UnsupportedVideoError(Exception):
    """The file name does not end in one of [VIDEO_TYPES]."""


class InvalidVideoError(Exception):
    """FFmpeg could not read the upload as a video."""


@dataclass(frozen=True)
class StoredVideo:
    id: str
    file_name: str
    extension: str
    size_bytes: int
    duration_seconds: float | None
    width: int
    height: int
    has_audio: bool
    has_thumbnail: bool
    created_at: str

    @property
    def content_type(self) -> str:
        return VIDEO_TYPES[self.extension]


class VideoStore:
    def __init__(self, root: Path | str, max_bytes: int) -> None:
        self._videos = Path(root) / "videos"
        self.max_bytes = max_bytes

    @staticmethod
    def extension_of(file_name: str) -> str:
        extension = Path(file_name).suffix.lower()
        if extension not in VIDEO_TYPES:
            raise UnsupportedVideoError(extension or file_name)
        return extension

    def create(self, extension: str) -> tuple[str, Path]:
        """Reserves a new id and returns it with the path to write to."""
        video_id = uuid.uuid4().hex
        folder = self._videos / video_id
        folder.mkdir(parents=True)
        return video_id, folder / f"video{extension}"

    def finalize(self, video_id: str, file_name: str) -> StoredVideo:
        """Checks the written file with FFmpeg and makes the video visible.

        Raises [InvalidVideoError] when the file is not a playable video; the
        caller then calls [discard].
        """
        folder = self._videos / video_id
        path = next(folder.glob("video.*"))
        probe = _probe(path, folder / "thumbnail.jpg")
        video = StoredVideo(
            id=video_id,
            file_name=_display_name(file_name),
            extension=path.suffix,
            size_bytes=path.stat().st_size,
            duration_seconds=probe.duration_seconds,
            width=probe.width,
            height=probe.height,
            has_audio=probe.has_audio,
            has_thumbnail=probe.has_thumbnail,
            created_at=datetime.now(timezone.utc).isoformat(),
        )
        (folder / "meta.json").write_text(
            json.dumps(asdict(video), ensure_ascii=False),
            encoding="utf-8",
        )
        return video

    def discard(self, video_id: str) -> None:
        shutil.rmtree(self._videos / video_id, ignore_errors=True)

    def get(self, video_id: str) -> StoredVideo | None:
        """The finished upload with this id; None while it is still being
        written, after it was deleted, or when the id is not one of ours."""
        if not _ID_PATTERN.fullmatch(video_id):
            return None
        try:
            data = json.loads(
                (self._videos / video_id / "meta.json").read_text("utf-8")
            )
            return StoredVideo(**data)
        except (OSError, ValueError, TypeError):
            return None

    def video_path(self, video: StoredVideo) -> Path:
        return self._videos / video.id / f"video{video.extension}"

    def thumbnail_path(self, video: StoredVideo) -> Path | None:
        path = self._videos / video.id / "thumbnail.jpg"
        return path if video.has_thumbnail and path.is_file() else None

    def delete(self, video_id: str) -> bool:
        if self.get(video_id) is None:
            return False
        self.discard(video_id)
        return True

    def read_json(self, video: StoredVideo, name: str) -> dict | None:
        """A JSON file kept next to the video (transcript, summary)."""
        try:
            data = json.loads((self._videos / video.id / name).read_text("utf-8"))
        except (OSError, ValueError):
            return None
        return data if isinstance(data, dict) else None

    def write_json(self, video: StoredVideo, name: str, data: dict) -> bool:
        """False when the video was deleted in the meantime."""
        folder = self._videos / video.id
        if not folder.is_dir():
            return False
        (folder / name).write_text(
            json.dumps(data, ensure_ascii=False),
            encoding="utf-8",
        )
        return True


def _display_name(file_name: str) -> str:
    name = re.split(r"[\\/]", file_name.strip())[-1]
    return name[-_FILE_NAME_MAX_LENGTH:]


@dataclass(frozen=True)
class _Probe:
    duration_seconds: float | None
    width: int
    height: int
    has_audio: bool
    has_thumbnail: bool


def _probe(path: Path, thumbnail: Path) -> _Probe:
    try:
        with av.open(str(path)) as container:
            if not container.streams.video:
                raise InvalidVideoError("no video stream")
            stream = container.streams.video[0]
            duration = _duration_seconds(container, stream)
            frame = _upright(_poster_frame(container, stream, duration))
            if frame is None:
                raise InvalidVideoError("no decodable frame")
            return _Probe(
                duration_seconds=duration,
                width=frame.width,
                height=frame.height,
                has_audio=bool(container.streams.audio),
                has_thumbnail=_write_jpeg(frame, thumbnail),
            )
    except (FFmpegError, ValueError) as exc:
        raise InvalidVideoError(str(exc)) from exc


def _duration_seconds(container, stream) -> float | None:
    if container.duration is not None and container.duration > 0:
        return round(container.duration / av.time_base, 3)
    if stream.duration is not None and stream.time_base is not None:
        return round(float(stream.duration * stream.time_base), 3)
    return None


def _poster_frame(container, stream, duration: float | None):
    """A frame a little into the video, so a black first frame is skipped."""
    if duration is not None and duration > 2:
        try:
            container.seek(int(min(duration * 0.1, 3.0) * av.time_base))
        except FFmpegError:
            container.seek(0)
    return next(container.decode(stream), None)


def _upright(frame):
    """Applies the rotation phones store as metadata (portrait recordings)."""
    if frame is None:
        return None
    filters = _ROTATION_FILTERS.get(_clockwise_degrees(frame))
    if not filters:
        return frame
    graph = av.filter.Graph()
    source = graph.add_buffer(
        width=frame.width,
        height=frame.height,
        format=frame.format,
        time_base=frame.time_base or Fraction(1, 1000),
    )
    previous = source
    for name, args in filters:
        node = graph.add(name, args)
        previous.link_to(node)
        previous = node
    sink = graph.add("buffersink")
    previous.link_to(sink)
    graph.configure()
    source.push(frame)
    return sink.pull()


# How FFmpeg's own `autorotate` turns a frame for each clockwise angle.
_ROTATION_FILTERS = {
    90: (("transpose", "clock"),),
    180: (("hflip", None), ("vflip", None)),
    270: (("transpose", "cclock"),),
}


def _clockwise_degrees(frame) -> int:
    # PyAV reports the display matrix rotation counter-clockwise.
    rotation = getattr(frame, "rotation", 0) or 0
    return round(-rotation / 90) * 90 % 360


def _write_jpeg(frame, target: Path) -> bool:
    try:
        scale = min(1.0, _THUMBNAIL_MAX_WIDTH / frame.width)
        width = max(2, int(frame.width * scale) // 2 * 2)
        height = max(2, int(frame.height * scale) // 2 * 2)
        image = frame.reformat(width=width, height=height, format="yuvj420p")
        image.pts = 0
        encoder = av.CodecContext.create("mjpeg", "w")
        encoder.width = width
        encoder.height = height
        encoder.pix_fmt = "yuvj420p"
        encoder.time_base = Fraction(1, 25)
        packets = [*encoder.encode(image), *encoder.encode(None)]
        if not packets:
            return False
        # One MJPEG packet is a complete JPEG file.
        target.write_bytes(bytes(packets[0]))
        return True
    except (FFmpegError, ValueError, OSError):
        target.unlink(missing_ok=True)
        return False
