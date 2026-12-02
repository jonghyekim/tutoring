"""AI summary of a class video, made the first time somebody asks for it.

    GET  /api/videos/{id}/summary   where the summary stands
    POST /api/videos/{id}/summary   ask for it; answers the same way

A request starts a background job: Whisper writes down what is said in the
video (minutes of work), then the language model summarises that text. The
app polls GET while the job runs. Both results are stored next to the video,
so the next student gets the summary at once, and a failed summary step is
retried without transcribing again.

Only one video is transcribed at a time; the others wait as `queued`. The
job lives in this process, so restarting the server forgets a running one
and the student simply asks again.
"""

from __future__ import annotations

import asyncio
import logging
from dataclasses import dataclass
from datetime import datetime, timezone
from typing import Literal, Protocol

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict
from pydantic.alias_generators import to_camel

from .config import settings
from .gemini_client import (
    GeminiAuthenticationError,
    GeminiClient,
    GeminiClientError,
    GeminiConfigurationError,
    GeminiRateLimitError,
    GeminiTimeoutError,
    GeminiUnavailableError,
)
from .summarizer import GeminiSummarizer
from .transcriber import (
    NoSpeechError,
    Transcript,
    TranscriberUnavailableError,
    WhisperTranscriber,
)
from .video_store import StoredVideo, VideoStore
from .videos import get_video_store

logger = logging.getLogger(__name__)

SummaryStatus = Literal[
    "none", "queued", "transcribing", "summarizing", "done", "failed"
]

_TRANSCRIPT_FILE = "transcript.json"
_SUMMARY_FILE = "summary.json"


class Transcriber(Protocol):
    def transcribe(self, path, on_progress=None) -> Transcript: ...


class Summarizer(Protocol):
    async def summarize(self, transcript: str) -> str: ...


class SummaryInfo(BaseModel):
    model_config = ConfigDict(alias_generator=to_camel, populate_by_name=True)

    status: SummaryStatus
    # Share of the video transcribed so far, 0 to 1, while `transcribing`.
    progress: float | None = None
    summary: str | None = None
    # Why it failed, written for the student.
    message: str | None = None
    created_at: str | None = None


@dataclass
class _Job:
    status: SummaryStatus = "queued"
    progress: float = 0.0
    message: str | None = None


class _VideoDeleted(Exception):
    """The video was removed while its summary was being made."""


class VideoSummaryService:
    def __init__(
        self,
        store: VideoStore,
        transcriber: Transcriber,
        summarizer: Summarizer,
    ) -> None:
        self._store = store
        self._transcriber = transcriber
        self._summarizer = summarizer
        self._jobs: dict[str, _Job] = {}
        # Keeps the running jobs from being garbage collected.
        self._tasks: set[asyncio.Task] = set()
        self._one_transcription = asyncio.Lock()

    def state(self, video: StoredVideo) -> SummaryInfo:
        job = self._jobs.get(video.id)
        if job is not None:
            return SummaryInfo(
                status=job.status,
                progress=(
                    round(job.progress, 3)
                    if job.status == "transcribing"
                    else None
                ),
                message=job.message,
            )
        saved = self._store.read_json(video, _SUMMARY_FILE)
        if saved is not None and isinstance(saved.get("summary"), str):
            return SummaryInfo(
                status="done",
                summary=saved["summary"],
                created_at=saved.get("createdAt"),
            )
        return SummaryInfo(status="none")

    def request(self, video: StoredVideo) -> SummaryInfo:
        """Starts the job unless the summary exists or is being made."""
        current = self.state(video)
        if current.status not in ("none", "failed"):
            return current
        job = _Job()
        self._jobs[video.id] = job
        task = asyncio.create_task(self._run(video, job))
        self._tasks.add(task)
        task.add_done_callback(self._tasks.discard)
        return self.state(video)

    async def _run(self, video: StoredVideo, job: _Job) -> None:
        try:
            text = await self._transcript(video, job)
            job.status = "summarizing"
            summary = await self._summarizer.summarize(text)
            self._store.write_json(
                video,
                _SUMMARY_FILE,
                {
                    "summary": summary,
                    "createdAt": datetime.now(timezone.utc).isoformat(),
                },
            )
            # From here on the answer comes from the stored file.
            self._jobs.pop(video.id, None)
        except _VideoDeleted:
            self._jobs.pop(video.id, None)
        except Exception as exc:  # noqa: BLE001 - every failure becomes a message
            if not isinstance(exc, (GeminiClientError, NoSpeechError)):
                logger.exception("video summary failed: %s", video.id)
            job.status = "failed"
            job.message = _failure_message(exc)

    async def _transcript(self, video: StoredVideo, job: _Job) -> str:
        async with self._one_transcription:
            saved = self._store.read_json(video, _TRANSCRIPT_FILE)
            if saved is not None and isinstance(saved.get("text"), str):
                return saved["text"]
            job.status = "transcribing"

            def on_progress(done: float) -> None:
                job.progress = done

            transcript = await asyncio.to_thread(
                self._transcriber.transcribe,
                self._store.video_path(video),
                on_progress,
            )
            kept = self._store.write_json(
                video,
                _TRANSCRIPT_FILE,
                {
                    "language": transcript.language,
                    "durationSeconds": transcript.duration_seconds,
                    "text": transcript.text,
                },
            )
            if not kept:
                # Nobody can read a summary of it; do not spend a model call.
                raise _VideoDeleted(video.id)
            return transcript.text


def _failure_message(exc: Exception) -> str:
    if isinstance(exc, NoSpeechError):
        return "영상에서 말소리를 찾지 못했어요."
    if isinstance(exc, TranscriberUnavailableError):
        return (
            "받아쓰기 모델(Whisper)을 준비하지 못했어요. 서버에 faster-whisper가 "
            "설치돼 있는지, 처음 실행이라면 인터넷이 연결돼 있는지 확인해주세요."
        )
    if isinstance(exc, GeminiConfigurationError):
        return (
            "받아쓰기는 끝났지만 AI API 키가 없어 요약하지 못했어요. "
            "backend/.env의 GEMINI_API_KEY를 설정한 뒤 다시 요청해주세요."
        )
    if isinstance(exc, GeminiAuthenticationError):
        return "Gemini API 키가 올바르지 않거나 사용할 수 없어요."
    if isinstance(exc, GeminiRateLimitError):
        return "AI 무료 사용량 또는 요청 한도에 도달했어요. 잠시 후 다시 요청해주세요."
    if isinstance(exc, (GeminiTimeoutError, GeminiUnavailableError)):
        return "Gemini AI 서비스에 연결할 수 없어요. 잠시 후 다시 요청해주세요."
    return "요약을 만들지 못했어요. 잠시 후 다시 요청해주세요."


router = APIRouter(prefix="/api/videos", tags=["video summaries"])

_service: VideoSummaryService | None = None


def get_summary_service(
    store: VideoStore = Depends(get_video_store),
) -> VideoSummaryService:
    global _service
    if _service is None:
        _service = VideoSummaryService(
            store,
            WhisperTranscriber(
                settings.whisper_model,
                settings.whisper_language,
            ),
            GeminiSummarizer(GeminiClient(settings)),
        )
    return _service


def _video(video_id: str, store: VideoStore) -> StoredVideo:
    video = store.get(video_id)
    if video is None:
        raise HTTPException(status_code=404, detail="영상을 찾을 수 없어요.")
    return video


@router.get("/{video_id}/summary", response_model=SummaryInfo)
async def video_summary(
    video_id: str,
    store: VideoStore = Depends(get_video_store),
    service: VideoSummaryService = Depends(get_summary_service),
) -> SummaryInfo:
    return service.state(_video(video_id, store))


@router.post("/{video_id}/summary", response_model=SummaryInfo)
async def request_video_summary(
    video_id: str,
    store: VideoStore = Depends(get_video_store),
    service: VideoSummaryService = Depends(get_summary_service),
) -> SummaryInfo:
    video = _video(video_id, store)
    if not video.has_audio:
        raise HTTPException(
            status_code=409,
            detail="소리가 없는 영상은 요약할 수 없어요.",
        )
    return service.request(video)
