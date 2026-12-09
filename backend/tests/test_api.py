from __future__ import annotations

import asyncio
import time
from collections.abc import Iterator
from datetime import datetime, timedelta, timezone

import httpx
import jwt
import pytest
from cryptography import x509
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.x509.oid import NameOID
from fastapi.testclient import TestClient

from app.config import Settings
from app import main
from app.auth import FirebaseTokenVerifier, require_authenticated_user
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


@pytest.fixture(autouse=True)
def _authenticated_user() -> Iterator[None]:
    app.dependency_overrides[require_authenticated_user] = lambda: "test-user"
    yield
    app.dependency_overrides.clear()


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


def test_chat_requires_a_firebase_user() -> None:
    app.dependency_overrides.clear()

    response = TestClient(app).post("/api/chat", json=_request())

    assert response.status_code == 401
    assert "로그인" in response.json()["detail"]


def test_firebase_token_signature_and_claims_are_verified() -> None:
    private_key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "Firebase test")])
    certificate = (
        x509.CertificateBuilder()
        .subject_name(name)
        .issuer_name(name)
        .public_key(private_key.public_key())
        .serial_number(x509.random_serial_number())
        .not_valid_before(datetime.now(timezone.utc) - timedelta(minutes=1))
        .not_valid_after(datetime.now(timezone.utc) + timedelta(hours=1))
        .sign(private_key, hashes.SHA256())
        .public_bytes(serialization.Encoding.PEM)
    )
    now = int(time.time())
    token = jwt.encode(
        {
            "aud": "tugether-a3dea",
            "iss": "https://securetoken.google.com/tugether-a3dea",
            "sub": "user-123",
            "iat": now,
            "exp": now + 3600,
            "auth_time": now,
        },
        private_key,
        algorithm="RS256",
        headers={"kid": "test-key"},
    )
    verifier = FirebaseTokenVerifier()
    verifier._certificates = {"test-key": certificate.decode()}
    verifier._expires_at = time.time() + 60

    assert asyncio.run(verifier.verify(token)) == "user-123"
