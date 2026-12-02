"""Class video API: the tutor uploads a file, class members stream it.

    POST   /api/videos?fileName=...   raw file bytes as the request body
    GET    /api/videos/{id}           size, duration, ...
    GET    /api/videos/{id}/file      the video; honours `Range` so players
                                      can seek
    GET    /api/videos/{id}/thumbnail JPEG poster frame
    DELETE /api/videos/{id}

Like `/api/chat`, these endpoints do not check who is calling. The app keeps
the title and the class a video belongs to in Firestore, where the security
rules apply; this server only holds the bytes.
"""

from __future__ import annotations

import anyio
from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response
from fastapi.concurrency import run_in_threadpool
from fastapi.responses import FileResponse
from pydantic import BaseModel, ConfigDict
from pydantic.alias_generators import to_camel

from .config import settings
from .video_store import (
    InvalidVideoError,
    StoredVideo,
    UnsupportedVideoError,
    VideoStore,
)

router = APIRouter(prefix="/api/videos", tags=["videos"])

_store = VideoStore(settings.video_storage_dir, settings.video_max_bytes)


def get_video_store() -> VideoStore:
    return _store


class VideoInfo(BaseModel):
    model_config = ConfigDict(alias_generator=to_camel, populate_by_name=True)

    id: str
    file_name: str
    size_bytes: int
    duration_seconds: float | None
    width: int
    height: int
    has_audio: bool
    has_thumbnail: bool
    created_at: str

    @classmethod
    def of(cls, video: StoredVideo) -> "VideoInfo":
        return cls(
            id=video.id,
            file_name=video.file_name,
            size_bytes=video.size_bytes,
            duration_seconds=video.duration_seconds,
            width=video.width,
            height=video.height,
            has_audio=video.has_audio,
            has_thumbnail=video.has_thumbnail,
            created_at=video.created_at,
        )


def _too_large(store: VideoStore) -> HTTPException:
    megabytes = store.max_bytes // (1024 * 1024)
    return HTTPException(
        status_code=413,
        detail=f"영상은 {megabytes}MB까지 올릴 수 있어요.",
    )


def _not_found() -> HTTPException:
    return HTTPException(status_code=404, detail="영상을 찾을 수 없어요.")


@router.post(
    "",
    status_code=201,
    response_model=VideoInfo,
    # Lets the /docs page offer a file chooser for the raw body.
    openapi_extra={
        "requestBody": {
            "required": True,
            "content": {
                "application/octet-stream": {
                    "schema": {"type": "string", "format": "binary"}
                }
            },
        }
    },
)
async def upload_video(
    request: Request,
    file_name: str = Query(alias="fileName", min_length=1, max_length=300),
    store: VideoStore = Depends(get_video_store),
) -> VideoInfo:
    try:
        extension = store.extension_of(file_name)
    except UnsupportedVideoError as exc:
        raise HTTPException(
            status_code=400,
            detail="mp4, mov, m4v, webm 영상만 올릴 수 있어요.",
        ) from exc

    declared = request.headers.get("content-length", "")
    if declared.isdigit() and int(declared) > store.max_bytes:
        raise _too_large(store)

    video_id, target = store.create(extension)
    try:
        size = 0
        async with await anyio.open_file(target, "wb") as output:
            async for chunk in request.stream():
                size += len(chunk)
                if size > store.max_bytes:
                    raise _too_large(store)
                await output.write(chunk)
        if size == 0:
            raise HTTPException(status_code=400, detail="영상 파일이 비어 있어요.")
        video = await run_in_threadpool(store.finalize, video_id, file_name)
    except InvalidVideoError as exc:
        store.discard(video_id)
        raise HTTPException(
            status_code=400,
            detail="영상 파일을 읽을 수 없어요. 다른 파일로 다시 시도해주세요.",
        ) from exc
    except BaseException:
        # Too large, empty, or the client went away: leave nothing behind.
        store.discard(video_id)
        raise
    return VideoInfo.of(video)


@router.get("/{video_id}", response_model=VideoInfo)
async def video_info(
    video_id: str,
    store: VideoStore = Depends(get_video_store),
) -> VideoInfo:
    video = store.get(video_id)
    if video is None:
        raise _not_found()
    return VideoInfo.of(video)


@router.get("/{video_id}/file")
async def video_file(
    video_id: str,
    store: VideoStore = Depends(get_video_store),
) -> FileResponse:
    video = store.get(video_id)
    if video is None:
        raise _not_found()
    return FileResponse(store.video_path(video), media_type=video.content_type)


@router.get("/{video_id}/thumbnail")
async def video_thumbnail(
    video_id: str,
    store: VideoStore = Depends(get_video_store),
) -> FileResponse:
    video = store.get(video_id)
    path = store.thumbnail_path(video) if video is not None else None
    if path is None:
        raise _not_found()
    return FileResponse(path, media_type="image/jpeg")


@router.delete("/{video_id}", status_code=204)
async def delete_video(
    video_id: str,
    store: VideoStore = Depends(get_video_store),
) -> Response:
    if not store.delete(video_id):
        raise _not_found()
    return Response(status_code=204)
