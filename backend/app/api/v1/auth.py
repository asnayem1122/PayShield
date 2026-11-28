from __future__ import annotations

from fastapi import APIRouter, Depends

from app.core.config import Settings
from app.core.errors import PayShieldError
from app.core.security import (
    DEMO_SUBJECTS,
    JWT_TTL_SECONDS,
    AuthUser,
    create_access_token,
    get_current_user,
    get_settings,
)
from app.schemas import AuthUserOut, DemoLoginRequest, DemoLoginResponse

router = APIRouter(prefix="/auth", tags=["auth"])


@router.post("/demo-login", response_model=DemoLoginResponse)
async def demo_login(
    body: DemoLoginRequest,
    settings: Settings = Depends(get_settings),
) -> DemoLoginResponse:
    if not settings.demo_mode:
        raise PayShieldError(
            status_code=403,
            code="DEMO_MODE_DISABLED",
            message="Demo login is disabled when PAYSHIELD_DEMO_MODE is false.",
        )
    token = create_access_token(role=body.role, secret=settings.jwt_secret)
    return DemoLoginResponse(
        access_token=token,
        expires_in_seconds=JWT_TTL_SECONDS,
        user=AuthUserOut(sub=DEMO_SUBJECTS[body.role], role=body.role),
    )


@router.get("/me", response_model=AuthUserOut)
async def get_me(user: AuthUser = Depends(get_current_user)) -> AuthUserOut:
    return AuthUserOut(sub=user.sub, role=user.role)
