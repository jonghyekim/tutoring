"""Speech to text for class videos, entirely on this machine.

FFmpeg (through PyAV) takes the sound out of the video as 16 kHz mono
samples, and Whisper, the open-source speech recognition model, turns them
into text. Whisper is run by faster-whisper; the model file is downloaded
from Hugging Face the first time it is used and cached after that. No audio
leaves the computer.
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
from typing import Callable

import av

# What Whisper expects.
_SAMPLE_RATE = 16000


class TranscriberUnavailableError(Exception):
    """faster-whisper is not installed, or the model could not be loaded."""


class NoSpeechError(Exception):
    """The video has no sound track, or nobody speaks in it."""


@dataclass(frozen=True)
class Transcript:
    language: str
    duration_seconds: float
    text: str


class WhisperTranscriber:
    def __init__(self, model_name: str, language: str | None = None) -> None:
        self._model_name = model_name
        self._language = language or None

    def transcribe(
        self,
        path: Path,
        on_progress: Callable[[float], None] | None = None,
    ) -> Transcript:
        """Blocking, and slow: about a quarter of the video's length with the
        `small` model on a laptop CPU. Call it from a worker thread.

        [on_progress] receives the share of the video done so far, 0 to 1.
        """
        try:
            from faster_whisper import WhisperModel
        except ImportError as exc:
            raise TranscriberUnavailableError("faster-whisper missing") from exc

        samples = _speech_samples(path)
        try:
            # Loaded per call and dropped afterwards: it takes a second, and
            # keeping it would hold about 1 GB of memory between requests.
            model = WhisperModel(self._model_name, device="cpu", compute_type="int8")
        except Exception as exc:  # no network on first use, bad model name
            raise TranscriberUnavailableError(str(exc)) from exc

        segments, info = model.transcribe(
            samples,
            language=self._language,
            # Skips silence, where Whisper otherwise invents sentences.
            vad_filter=True,
            beam_size=5,
        )
        parts: list[str] = []
        for segment in segments:
            # A segment can end in the middle of a word; its text carries the
            # leading space itself when a new word starts.
            parts.append(segment.text)
            if on_progress is not None and info.duration:
                on_progress(min(1.0, segment.end / info.duration))
        text = " ".join("".join(parts).split())
        if not text:
            raise NoSpeechError("no speech recognised")
        return Transcript(
            language=info.language,
            duration_seconds=round(float(info.duration), 3),
            text=text,
        )


def _speech_samples(path: Path):
    """The first sound track of [path] as float32 samples in -1..1."""
    import numpy as np

    resampler = av.AudioResampler(format="s16", layout="mono", rate=_SAMPLE_RATE)
    chunks = []
    try:
        with av.open(str(path)) as container:
            if not container.streams.audio:
                raise NoSpeechError("no audio stream")
            for frame in container.decode(container.streams.audio[0]):
                for converted in resampler.resample(frame):
                    chunks.append(converted.to_ndarray().reshape(-1))
            for converted in resampler.resample(None):
                chunks.append(converted.to_ndarray().reshape(-1))
    except av.error.FFmpegError as exc:
        raise NoSpeechError(str(exc)) from exc
    if not chunks:
        raise NoSpeechError("empty audio stream")
    return np.concatenate(chunks).astype(np.float32) / 32768.0
