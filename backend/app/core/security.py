from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from enum import StrEnum

import jwt
from fastapi import Depends, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.core.config import Settings
from app.core.errors import PayShieldError


class Role(StrEnum):
    FRAUD_ANALYST = "FRAUD_ANALYST"
    OPS_LEAD = "OPS_LEAD"


@dataclass(frozen=True, slots=True)
class AuthUser:
    sub: str
    role: Role


_bearer_scheme = HTTPBearer(auto_error=False)

DEMO_SUBJECTS: dict[Role, str] = {
    Role.FRAUD_ANALYST: "demo-analyst",
    Role.OPS_LEAD: "demo-ops-lead",
}

JWT_TTL_SECONDS = 8 * 60 * 60


def create_access_token(*, role: Role, secret: str) -> str:
    now = datetime.now(timezone.utc)
    payload = {
        "sub": DEMO_SUBJECTS[role],
        "role": role.value,
        "iat": int(now.timestamp()),
        "exp": int((now + timedelta(seconds=JWT_TTL_SECONDS)).timestamp()),
    }
    return jwt.encode(payload, secret, algorithm="HS256")


def decode_access_token(*, token: str, secret: str) -> AuthUser:
    try:
        payload = jwt.decode(token, secret, algorithms=["HS256"])
    except jwt.ExpiredSignatureError as exc:
        raise PayShieldError(
            status_code=401,
            code="TOKEN_EXPIRED",
            message="Authentication token has expired.",
        ) from exc
    except jwt.PyJWTError as exc:
        raise PayShieldError(
            status_code=401,
            code="UNAUTHORIZED",
            message="Invalid authentication token.",
        ) from exc

    sub = payload.get("sub")
    role_raw = payload.get("role")
    try:
        role = Role(role_raw)
    except ValueError as exc:
        raise PayShieldError(
            status_code=401,
            code="UNAUTHORIZED",
            message="Invalid role claim in authentication token.",
        ) from exc

    if not isinstance(sub, str) or not sub.strip():
        raise PayShieldError(
            status_code=401,
            code="UNAUTHORIZED",
            message="Missing subject claim in authentication token.",
        )

    return AuthUser(sub=sub, role=role)


def get_settings(request: Request) -> Settings:
    return request.app.state.settings


async def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer_scheme),
    settings: Settings = Depends(get_settings),
) -> AuthUser:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise PayShieldError(
            status_code=401,
            code="UNAUTHORIZED",
            message="Bearer authentication token is required.",
        )
    return decode_access_token(token=credentials.credentials, secret=settings.jwt_secret)
