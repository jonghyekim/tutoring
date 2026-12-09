from __future__ import annotations

import asyncio
import re
import time
from typing import Annotated, Any

import httpx
import jwt
from cryptography import x509
from fastapi import Header, HTTPException
from jwt import InvalidTokenError, PyJWTError

from .config import settings

_FIREBASE_CERTIFICATES_URL = (
    "https://www.googleapis.com/robot/v1/metadata/x509/"
    "securetoken@system.gserviceaccount.com"
)


class FirebaseTokenVerifier:
    def __init__(self) -> None:
        self._certificates: dict[str, str] = {}
        self._expires_at = 0.0
        self._lock = asyncio.Lock()

    async def verify(self, id_token: str) -> str:
        try:
            header = jwt.get_unverified_header(id_token)
            key_id = header.get("kid")
            if header.get("alg") != "RS256" or not isinstance(key_id, str):
                raise InvalidTokenError("invalid Firebase token header")
            certificates = await self._get_certificates()
            certificate = certificates.get(key_id)
            if certificate is None:
                # Google may have rotated keys before the cached max-age.
                certificates = await self._get_certificates(force_refresh=True)
                certificate = certificates.get(key_id)
            if certificate is None:
                raise InvalidTokenError("unknown Firebase signing key")
            project_id = settings.firebase_project_id
            decoded: dict[str, Any] = jwt.decode(
                id_token,
                _verification_key(certificate),
                algorithms=["RS256"],
                audience=project_id,
                issuer=f"https://securetoken.google.com/{project_id}",
                leeway=30,
                options={
                    "require": ["exp", "iat", "aud", "iss", "sub", "auth_time"],
                },
            )
            uid = decoded.get("sub")
            auth_time = decoded.get("auth_time")
            if not isinstance(uid, str) or not uid or len(uid) > 128:
                raise InvalidTokenError("invalid Firebase uid")
            if not isinstance(auth_time, (int, float)) or auth_time > time.time() + 30:
                raise InvalidTokenError("invalid Firebase authentication time")
            return uid
        except (PyJWTError, httpx.HTTPError, ValueError, TypeError) as exc:
            raise HTTPException(
                status_code=401,
                detail="로그인 정보가 만료되었어요. 다시 로그인해주세요.",
            ) from exc

    async def _get_certificates(
        self,
        *,
        force_refresh: bool = False,
    ) -> dict[str, str]:
        if not force_refresh and self._certificates and time.time() < self._expires_at:
            return self._certificates
        async with self._lock:
            if (
                not force_refresh
                and self._certificates
                and time.time() < self._expires_at
            ):
                return self._certificates
            async with httpx.AsyncClient(timeout=8) as client:
                response = await client.get(_FIREBASE_CERTIFICATES_URL)
                response.raise_for_status()
            payload = response.json()
            if not isinstance(payload, dict) or not all(
                isinstance(key, str) and isinstance(value, str)
                for key, value in payload.items()
            ):
                raise ValueError("invalid Firebase certificate response")
            max_age = _cache_max_age(response.headers.get("cache-control", ""))
            self._certificates = payload
            self._expires_at = time.time() + max_age
            return self._certificates


def _verification_key(certificate: str) -> Any:
    """Extract the RSA key from Firebase's PEM X.509 certificate."""
    if "-----BEGIN CERTIFICATE-----" not in certificate:
        return certificate
    return x509.load_pem_x509_certificate(certificate.encode("ascii")).public_key()


def _cache_max_age(cache_control: str) -> int:
    match = re.search(r"(?:^|,)\s*max-age=(\d+)", cache_control)
    return int(match.group(1)) if match else 3600


token_verifier = FirebaseTokenVerifier()


async def require_authenticated_user(
    authorization: Annotated[str | None, Header()] = None,
) -> str:
    if not settings.require_firebase_auth:
        return "local-development"
    if authorization is None or not authorization.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="로그인이 필요한 기능입니다.")
    id_token = authorization.removeprefix("Bearer ").strip()
    if not id_token:
        raise HTTPException(status_code=401, detail="로그인이 필요한 기능입니다.")
    return await token_verifier.verify(id_token)
