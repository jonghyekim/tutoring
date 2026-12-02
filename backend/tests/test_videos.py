from __future__ import annotations

import struct
from fractions import Fraction
from pathlib import Path

import av
import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.video_store import VideoStore
from app.videos import get_video_store

WIDTH = 64
HEIGHT = 48
MAX_BYTES = 2 * 1024 * 1024


def make_video(path: Path, *, audio: bool = True) -> bytes:
    """A 3 second clip whose left half is bright and right half is dark."""
    with av.open(str(path), "w") as container:
        video = container.add_stream("mpeg4", rate=10)
        video.width, video.height, video.pix_fmt = WIDTH, HEIGHT, "yuv420p"
        sound = (
            container.add_stream("aac", rate=16000, layout="mono")
            if audio
            else None
        )
        for index in range(30):
            frame = av.VideoFrame(WIDTH, HEIGHT, "yuv420p")
            luma = frame.planes[0]
            row = bytes([235]) * (WIDTH // 2) + bytes([16]) * (
                luma.line_size - WIDTH // 2
            )
            luma.update(row * HEIGHT)
            for chroma in frame.planes[1:]:
                chroma.update(bytes([128]) * chroma.buffer_size)
            frame.pts = index
            container.mux(video.encode(frame))
        if sound is not None:
            for index in range(47):
                silence = av.AudioFrame(format="fltp", layout="mono", samples=1024)
                silence.sample_rate = 16000
                silence.time_base = Fraction(1, 16000)
                silence.pts = index * 1024
                for plane in silence.planes:
                    plane.update(bytes(plane.buffer_size))
                container.mux(sound.encode(silence))
            container.mux(sound.encode(None))
        container.mux(video.encode(None))
    return path.read_bytes()


def turn_like_a_portrait_phone_recording(data: bytes) -> bytes:
    """Marks the clip "rotate 90° clockwise when shown", the way a phone held
    upright stores its video: landscape pixels plus a display matrix in the
    track header (QuickTime `tkhd`)."""
    box = data.index(b"tkhd")
    assert data[box + 4] == 0, "expected a version 0 track header"
    matrix_at = box + 4 + 40
    matrix = struct.pack(
        ">9i",
        0, 0x00010000, 0,
        -0x00010000, 0, 0,
        HEIGHT << 16, 0, 0x40000000,
    )
    return data[:matrix_at] + matrix + data[matrix_at + len(matrix) :]


def brightness(jpeg: Path) -> tuple[int, int, int, int, int, int]:
    """(width, height, top, bottom, left, right) of a decoded JPEG."""
    with av.open(str(jpeg)) as container:
        frame = next(container.decode(video=0)).reformat(format="gray")
    plane = frame.planes[0]
    pixels = bytes(plane)

    def at(x: int, y: int) -> int:
        return pixels[y * plane.line_size + x]

    w, h = frame.width, frame.height
    return (
        w,
        h,
        at(w // 2, 2),
        at(w // 2, h - 3),
        at(2, h // 2),
        at(w - 3, h // 2),
    )


@pytest.fixture
def store(tmp_path: Path):
    store = VideoStore(tmp_path / "storage", max_bytes=MAX_BYTES)
    app.dependency_overrides[get_video_store] = lambda: store
    yield store
    app.dependency_overrides.clear()


@pytest.fixture
def client(store: VideoStore) -> TestClient:
    return TestClient(app)


def stored_folders(tmp_path: Path) -> list[Path]:
    videos = tmp_path / "storage" / "videos"
    return sorted(videos.iterdir()) if videos.exists() else []


def upload(client: TestClient, data: bytes, name: str = "lecture.mp4"):
    return client.post("/api/videos", params={"fileName": name}, content=data)


def test_upload_stores_the_file_and_reports_what_ffmpeg_found(
    client: TestClient, tmp_path: Path
) -> None:
    data = make_video(tmp_path / "source.mp4")

    response = upload(client, data, "C:\\강의\\1주차 호모그래피.MP4")

    assert response.status_code == 201
    body = response.json()
    assert len(body["id"]) == 32
    assert body["fileName"] == "1주차 호모그래피.MP4"
    assert body["sizeBytes"] == len(data)
    assert body["durationSeconds"] == pytest.approx(3.0, abs=0.1)
    assert (body["width"], body["height"]) == (WIDTH, HEIGHT)
    assert body["hasAudio"] is True
    assert body["hasThumbnail"] is True
    assert body["createdAt"].endswith("+00:00")

    again = client.get(f"/api/videos/{body['id']}")
    assert again.status_code == 200
    assert again.json() == body


def test_file_is_served_whole_and_in_ranges(
    client: TestClient, tmp_path: Path
) -> None:
    data = make_video(tmp_path / "source.mp4")
    video_id = upload(client, data).json()["id"]

    whole = client.get(f"/api/videos/{video_id}/file")
    assert whole.status_code == 200
    assert whole.headers["content-type"] == "video/mp4"
    assert whole.headers["accept-ranges"] == "bytes"
    assert whole.content == data

    part = client.get(
        f"/api/videos/{video_id}/file",
        headers={"Range": "bytes=100-299"},
    )
    assert part.status_code == 206
    assert part.headers["content-range"] == f"bytes 100-299/{len(data)}"
    assert part.content == data[100:300]


def test_mov_is_served_as_mp4_so_chrome_plays_it(
    client: TestClient, tmp_path: Path
) -> None:
    data = make_video(tmp_path / "source.mp4")
    video_id = upload(client, data, "phone.mov").json()["id"]

    response = client.get(f"/api/videos/{video_id}/file")

    assert response.headers["content-type"] == "video/mp4"


def test_thumbnail_is_a_jpeg_of_the_video(
    client: TestClient, tmp_path: Path
) -> None:
    video_id = upload(client, make_video(tmp_path / "source.mp4")).json()["id"]

    response = client.get(f"/api/videos/{video_id}/thumbnail")

    assert response.status_code == 200
    assert response.headers["content-type"] == "image/jpeg"
    assert response.content[:2] == b"\xff\xd8"
    (tmp_path / "thumbnail.jpg").write_bytes(response.content)
    width, height, _, _, left, right = brightness(tmp_path / "thumbnail.jpg")
    assert (width, height) == (WIDTH, HEIGHT)
    assert left > 180 and right < 60


def test_portrait_phone_recording_is_turned_upright(
    client: TestClient, tmp_path: Path
) -> None:
    data = turn_like_a_portrait_phone_recording(
        make_video(tmp_path / "source.mp4", audio=False)
    )

    body = upload(client, data).json()

    # Shown size, not stored size.
    assert (body["width"], body["height"]) == (HEIGHT, WIDTH)
    thumbnail = client.get(f"/api/videos/{body['id']}/thumbnail")
    (tmp_path / "thumbnail.jpg").write_bytes(thumbnail.content)
    width, height, top, bottom, _, _ = brightness(tmp_path / "thumbnail.jpg")
    assert (width, height) == (HEIGHT, WIDTH)
    # Turning clockwise brings the bright left half to the top.
    assert top > 180 and bottom < 60


def test_video_without_sound_says_so(
    client: TestClient, tmp_path: Path
) -> None:
    data = make_video(tmp_path / "source.mp4", audio=False)

    assert upload(client, data).json()["hasAudio"] is False


def test_other_file_types_are_refused(
    client: TestClient, tmp_path: Path
) -> None:
    data = make_video(tmp_path / "source.mp4")

    response = upload(client, data, "notes.pdf")

    assert response.status_code == 400
    assert "mp4" in response.json()["detail"]
    assert stored_folders(tmp_path) == []


def test_a_file_ffmpeg_cannot_read_is_refused_and_removed(
    client: TestClient, tmp_path: Path
) -> None:
    response = upload(client, b"this is not a video" * 200)

    assert response.status_code == 400
    assert "읽을 수 없어요" in response.json()["detail"]
    assert stored_folders(tmp_path) == []


def test_empty_upload_is_refused(client: TestClient, tmp_path: Path) -> None:
    response = upload(client, b"")

    assert response.status_code == 400
    assert stored_folders(tmp_path) == []


def test_upload_over_the_limit_is_refused_before_reading(
    client: TestClient, tmp_path: Path
) -> None:
    response = upload(client, bytes(MAX_BYTES + 1))

    assert response.status_code == 413
    assert "2MB" in response.json()["detail"]
    assert stored_folders(tmp_path) == []


def test_upload_over_the_limit_without_a_length_is_cut_off(
    client: TestClient, tmp_path: Path
) -> None:
    def chunks():
        for _ in range(3):
            yield bytes(MAX_BYTES // 2)

    response = client.post(
        "/api/videos",
        params={"fileName": "lecture.mp4"},
        content=chunks(),
    )

    assert response.status_code == 413
    assert stored_folders(tmp_path) == []


@pytest.mark.parametrize("video_id", ["0" * 32, "abc", "..", "A" * 32])
def test_unknown_ids_are_not_found(client: TestClient, video_id: str) -> None:
    assert client.get(f"/api/videos/{video_id}").status_code == 404
    assert client.get(f"/api/videos/{video_id}/file").status_code == 404
    assert client.get(f"/api/videos/{video_id}/thumbnail").status_code == 404
    assert client.delete(f"/api/videos/{video_id}").status_code == 404


def test_delete_removes_the_files(client: TestClient, tmp_path: Path) -> None:
    video_id = upload(client, make_video(tmp_path / "source.mp4")).json()["id"]
    assert len(stored_folders(tmp_path)) == 1

    assert client.delete(f"/api/videos/{video_id}").status_code == 204

    assert stored_folders(tmp_path) == []
    assert client.get(f"/api/videos/{video_id}").status_code == 404
    assert client.get(f"/api/videos/{video_id}/file").status_code == 404
    assert client.delete(f"/api/videos/{video_id}").status_code == 404


@pytest.mark.parametrize("method", ["GET", "POST", "DELETE"])
def test_browser_app_may_call_the_video_api(
    client: TestClient, method: str
) -> None:
    response = client.options(
        "/api/videos",
        headers={
            "Origin": "http://localhost:5000",
            "Access-Control-Request-Method": method,
            "Access-Control-Request-Headers": "content-type",
        },
    )

    assert response.status_code == 200
    assert response.headers["access-control-allow-origin"] == (
        "http://localhost:5000"
    )
    assert method in response.headers["access-control-allow-methods"]
