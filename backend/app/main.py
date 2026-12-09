from __future__ import annotations

from fastapi import Depends, FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware

from .config import settings
from .auth import require_authenticated_user
from .gemini_client import (
    GeminiAuthenticationError,
    GeminiClient,
    GeminiClientError,
    GeminiConfigurationError,
    GeminiRateLimitError,
    GeminiTimeoutError,
    GeminiUnavailableError,
)
from .models import ChatRequest, ChatResponse
from .prompt import build_messages
from .video_summaries import router as video_summaries_router
from .videos import router as videos_router

app = FastAPI(title="Tugether AI Assistant", version="1.0.0")

exact_origins = [origin for origin in settings.allowed_origins if "*" not in origin]
origin_regexes = [
    origin.replace(".", r"\.").replace("*", ".*")
    for origin in settings.allowed_origins
    if "*" in origin
]
app.add_middleware(
    CORSMiddleware,
    allow_origins=exact_origins,
    allow_origin_regex="|".join(f"(?:{value})" for value in origin_regexes)
    or None,
    allow_credentials=False,
    allow_methods=["GET", "POST", "DELETE", "OPTIONS"],
    allow_headers=["Content-Type", "Authorization"],
)

gemini_client = GeminiClient(settings)

app.include_router(videos_router)
app.include_router(video_summaries_router)


@app.get("/health")
async def health() -> dict[str, str | bool]:
    return {
        "status": "ok",
        "model": settings.gemini_model,
        "provider": "gemini",
        "apiKeyConfigured": bool(settings.gemini_api_key),
    }


@app.post("/api/chat", response_model=ChatResponse)
async def chat(
    request: ChatRequest,
    _user_id: str = Depends(require_authenticated_user),
) -> ChatResponse:
    try:
        answer = await gemini_client.chat(build_messages(request))
    except GeminiConfigurationError as exc:
        raise HTTPException(
            status_code=503,
            detail="AI API 키가 설정되지 않았어요. GEMINI_API_KEY를 확인해주세요.",
        ) from exc
    except GeminiTimeoutError as exc:
        raise HTTPException(
            status_code=504,
            detail="AI 응답 시간이 초과됐어요. 잠시 후 다시 시도해주세요.",
        ) from exc
    except GeminiAuthenticationError as exc:
        raise HTTPException(
            status_code=502,
            detail="Gemini API 키가 올바르지 않거나 사용할 수 없어요.",
        ) from exc
    except GeminiRateLimitError as exc:
        raise HTTPException(
            status_code=429,
            detail="AI 무료 사용량 또는 요청 한도에 도달했어요. 잠시 후 다시 시도해주세요.",
        ) from exc
    except GeminiUnavailableError as exc:
        raise HTTPException(
            status_code=503,
            detail="Gemini AI 서비스에 연결할 수 없어요. 잠시 후 다시 시도해주세요.",
        ) from exc
    except GeminiClientError as exc:
        raise HTTPException(
            status_code=502,
            detail="AI 서버 응답을 처리하지 못했어요. 다시 시도해주세요.",
        ) from exc
    return ChatResponse(answer=answer)
