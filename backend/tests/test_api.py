from __future__ import annotations

import httpx
from fastapi.testclient import TestClient

from app.config import Settings
from app import main
from app.gemini_client import GeminiClient
from app.main import app


def _request() -> dict:
    return {
        "noteTitle": "호모그래피",
        "noteContent": "호모그래피는 3×3 행렬로 표현된다.",
        "selectedText": "3×3 행렬로 표현된다.",
        "question": "왜 2×2가 아니라 3×3이야?",
        "history": [{"role": "user", "content": "호모그래피가 뭐야?"}],
    }


def test_chat_returns_answer_and_sends_context() -> None:
    captured: dict = {}

    def handler(request: httpx.Request) -> httpx.Response:
        captured["body"] = request.read().decode()
        captured["api_key"] = request.headers.get("x-goog-api-key")
        captured["path"] = request.url.path
        return httpx.Response(
            200,
            json={
                "candidates": [
                    {
                        "content": {
                            "role": "model",
                            "parts": [
                                {"text": "**동차좌표**를 사용하기 때문입니다."}
                            ],
                        }
                    }
                ]
            },
        )

    settings = Settings(gemini_api_key="test-api-key")
    main.gemini_client = GeminiClient(
        settings,
        transport=httpx.MockTransport(handler),
    )
    response = TestClient(app).post("/api/chat", json=_request())

    assert response.status_code == 200
    assert response.json()["answer"] == "동차좌표를 사용하기 때문입니다."
    assert "호모그래피" in captured["body"]
    assert "3×3 행렬" in captured["body"]
    assert '"thinkingConfig"' not in captured["body"]
    assert captured["api_key"] == "test-api-key"
    assert captured["path"].endswith(
        "/models/gemini-3.5-flash-lite:generateContent"
    )


def test_chat_maps_gemini_failure_to_korean_message() -> None:
    def handler(_: httpx.Request) -> httpx.Response:
        raise httpx.ConnectError("offline")

    main.gemini_client = GeminiClient(
        Settings(gemini_api_key="test-api-key"),
        transport=httpx.MockTransport(handler),
    )
    response = TestClient(app).post("/api/chat", json=_request())

    assert response.status_code == 503
    assert "Gemini" in response.json()["detail"]


def test_chat_explains_missing_api_key() -> None:
    main.gemini_client = GeminiClient(Settings(gemini_api_key=""))

    response = TestClient(app).post("/api/chat", json=_request())

    assert response.status_code == 503
    assert "GEMINI_API_KEY" in response.json()["detail"]
