from __future__ import annotations

import json
import logging
import os
from dataclasses import dataclass, field

logger = logging.getLogger("payshield.config")

_DEV_FALLBACK_SECRET = "dev-only-payshield-ephemeral-secret-32chars"


def _parse_bool(raw: str | None, default: bool = False) -> bool:
    if raw is None:
        return default
    return raw.strip().lower() in {"1", "true", "yes", "on"}


def _parse_cors_origins(raw: str | None) -> list[str]:
    if not raw:
        return []
    stripped = raw.strip()
    if stripped.startswith("["):
        parsed = json.loads(stripped)
        return [str(item) for item in parsed]
    return [item.strip() for item in stripped.split(",") if item.strip()]


@dataclass(frozen=True, slots=True)
class Settings:
    database_url: str = "sqlite+aiosqlite:///./payshield.db"
    jwt_secret: str = ""
    demo_mode: bool = False
    cors_origins: list[str] = field(default_factory=list)
    cors_origin_regex: str = r"^https?://(localhost|127\.0\.0\.1)(:\d+)?$"
    copilot_api_key: str | None = None
    copilot_timeout_seconds: float = 5.0

    @classmethod
    def from_env(cls) -> Settings:
        demo_mode = _parse_bool(os.getenv("PAYSHIELD_DEMO_MODE"), default=False)
        jwt_secret = os.getenv("PAYSHIELD_JWT_SECRET", "")

        if not demo_mode and len(jwt_secret) < 32:
            raise RuntimeError(
                "PAYSHIELD_JWT_SECRET must be set and at least 32 characters "
                "when PAYSHIELD_DEMO_MODE is false."
            )
        if demo_mode and len(jwt_secret) < 32:
            logger.warning(
                "PAYSHIELD_DEMO_MODE=true with missing/short PAYSHIELD_JWT_SECRET; "
                "using dev-only fallback secret."
            )
            jwt_secret = _DEV_FALLBACK_SECRET

        timeout_raw = os.getenv("PAYSHIELD_COPILOT_TIMEOUT_SECONDS", "5.0")
        return cls(
            database_url=os.getenv(
                "PAYSHIELD_DATABASE_URL", "sqlite+aiosqlite:///./payshield.db"
            ),
            jwt_secret=jwt_secret,
            demo_mode=demo_mode,
            cors_origins=_parse_cors_origins(os.getenv("PAYSHIELD_CORS_ORIGINS")),
            copilot_api_key=os.getenv("PAYSHIELD_COPILOT_API_KEY") or None,
            copilot_timeout_seconds=float(timeout_raw),
        )
