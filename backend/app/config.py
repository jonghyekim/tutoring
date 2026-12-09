from __future__ import annotations

import os
from dataclasses import dataclass, field
from pathlib import Path

from dotenv import load_dotenv

load_dotenv()


def _boolean_env(name: str, default: bool) -> bool:
    value = os.getenv(name)
    if value is None:
        return default
    return value.strip().lower() in {"1", "true", "yes", "on"}


@dataclass(frozen=True)
class Settings:
    gemini_api_key: str = field(
        default_factory=lambda: os.getenv("GEMINI_API_KEY", "").strip()
    )
    gemini_base_url: str = field(
        default_factory=lambda: os.getenv(
            "GEMINI_BASE_URL", "https://generativelanguage.googleapis.com"
        ).rstrip("/")
    )
    gemini_model: str = field(
        default_factory=lambda: os.getenv(
            "GEMINI_MODEL", "gemini-3.5-flash-lite"
        ).strip()
    )
    gemini_timeout_seconds: float = field(
        default_factory=lambda: float(os.getenv("GEMINI_TIMEOUT_SECONDS", "45"))
    )
    firebase_project_id: str = field(
        default_factory=lambda: os.getenv(
            "FIREBASE_PROJECT_ID",
            os.getenv("GOOGLE_CLOUD_PROJECT", "tugether-a3dea"),
        ).strip()
    )
    require_firebase_auth: bool = field(
        default_factory=lambda: _boolean_env("REQUIRE_FIREBASE_AUTH", True)
    )
    allowed_origins: tuple[str, ...] = field(
        default_factory=lambda: tuple(
            origin.strip()
            for origin in os.getenv(
                "ALLOWED_ORIGINS",
                "http://localhost:*,http://127.0.0.1:*,"
                "https://tugether-a3dea.web.app",
            ).split(",")
            if origin.strip()
        )
    )
    # Uploaded class videos (see video_store.py). The default folder is
    # backend/storage, which Git ignores.
    video_storage_dir: str = field(
        default_factory=lambda: os.getenv("VIDEO_STORAGE_DIR", "").strip()
        or str(Path(__file__).resolve().parent.parent / "storage")
    )
    video_max_bytes: int = field(
        default_factory=lambda: int(os.getenv("VIDEO_MAX_MB", "200"))
        * 1024
        * 1024
    )
    # Speech recognition for video summaries (see transcriber.py). Bigger
    # models (medium, large-v3) hear better and need more time and memory.
    whisper_model: str = field(
        default_factory=lambda: os.getenv("WHISPER_MODEL", "small").strip()
        or "small"
    )
    # Language code such as "ko"; empty lets Whisper detect it.
    whisper_language: str = field(
        default_factory=lambda: os.getenv("WHISPER_LANGUAGE", "").strip()
    )


settings = Settings()
