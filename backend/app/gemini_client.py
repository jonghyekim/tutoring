from __future__ import annotations

import re
from urllib.parse import quote

import httpx

from .config import Settings


class GeminiClientError(Exception):
    pass


class GeminiConfigurationError(GeminiClientError):
    pass


class GeminiAuthenticationError(GeminiClientError):
    pass


class GeminiRateLimitError(GeminiClientError):
    pass


class GeminiUnavailableError(GeminiClientError):
    pass


class GeminiTimeoutError(GeminiClientError):
    pass


class GeminiClient:
    def __init__(
        self,
        settings: Settings,
        transport: httpx.AsyncBaseTransport | None = None,
    ) -> None:
        self._settings = settings
        self._transport = transport

    async def chat(
        self,
        messages: list[dict[str, str]],
        max_output_tokens: int = 1024,
    ) -> str:
        if not self._settings.gemini_api_key:
            raise GeminiConfigurationError("GEMINI_API_KEY is missing")

        system_instruction = "\n\n".join(
            item["content"] for item in messages if item["role"] == "system"
        )
        contents = [
            {
                "role": "model" if item["role"] == "assistant" else "user",
                "parts": [{"text": item["content"]}],
            }
            for item in messages
            if item["role"] != "system"
        ]
        payload = {
            "systemInstruction": {"parts": [{"text": system_instruction}]},
            "contents": contents,
            "generationConfig": {
                "temperature": 0.3,
                "maxOutputTokens": max_output_tokens,
            },
        }
        model = quote(self._settings.gemini_model, safe="")
        path = f"/v1beta/models/{model}:generateContent"

        try:
            async with httpx.AsyncClient(
                base_url=self._settings.gemini_base_url,
                timeout=self._settings.gemini_timeout_seconds,
                transport=self._transport,
            ) as client:
                response = await client.post(
                    path,
                    headers={"x-goog-api-key": self._settings.gemini_api_key},
                    json=payload,
                )
        except httpx.TimeoutException as exc:
            raise GeminiTimeoutError from exc
        except httpx.RequestError as exc:
            raise GeminiUnavailableError from exc

        if response.status_code in (401, 403):
            raise GeminiAuthenticationError(_gemini_error(response))
        if response.status_code == 429:
            raise GeminiRateLimitError(_gemini_error(response))
        if response.status_code >= 400:
            raise GeminiUnavailableError(_gemini_error(response))

        try:
            candidates = response.json()["candidates"]
            parts = candidates[0]["content"]["parts"]
            answer = "\n".join(
                part["text"]
                for part in parts
                if isinstance(part.get("text"), str)
                and not part.get("thought", False)
            )
        except (IndexError, KeyError, TypeError, ValueError) as exc:
            raise GeminiClientError("invalid Gemini response") from exc
        if not answer.strip():
            raise GeminiClientError("empty Gemini response")
        return _remove_emphasis_markers(answer).strip()


def _gemini_error(response: httpx.Response) -> str:
    try:
        value = response.json().get("error", {}).get("message")
        if isinstance(value, str):
            return value
    except (AttributeError, ValueError):
        pass
    return f"Gemini returned {response.status_code}"


def _remove_emphasis_markers(value: str) -> str:
    value = re.sub(r"\*\*(?=\S)(.+?)(?<=\S)\*\*", r"\1", value, flags=re.DOTALL)
    return re.sub(
        r"(?<!\*)\*(?=\S)([^*\n]+?)(?<=\S)\*(?!\*)",
        r"\1",
        value,
    )
