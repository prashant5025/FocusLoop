"""AI endpoints: task breakdown, organize, coach. All run the safety layer.

Breakdown and organize are rate-limited on the free tier; the coach is not (it's the
support surface and must always be reachable).
"""
from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from ..database import get_db
from ..schemas.ai import (
    BreakdownRequest,
    BreakdownResponse,
    CoachRequest,
    CoachResponse,
    OrganizeRequest,
    OrganizeResponse,
    ReflectionRequest,
    ReflectionResponse,
)
from ..services import ai_service, entitlements, usage

router = APIRouter(prefix="/v1/ai", tags=["ai"])

_LIMIT_DETAIL = (
    "You've used today's free AI. Upgrade to FocusLoop Plus for unlimited breakdowns — "
    "or come back tomorrow."
)


@router.post("/breakdown", response_model=BreakdownResponse)
def breakdown(req: BreakdownRequest, db: Session = Depends(get_db)) -> BreakdownResponse:
    premium = entitlements.resolve_premium(req.entitlement_jws, req.is_premium)
    if not usage.check_and_increment(db, req.user_id, premium):
        raise HTTPException(status_code=429, detail=_LIMIT_DETAIL)
    return ai_service.breakdown(req)


@router.post("/organize", response_model=OrganizeResponse)
def organize(req: OrganizeRequest, db: Session = Depends(get_db)) -> OrganizeResponse:
    premium = entitlements.resolve_premium(req.entitlement_jws, req.is_premium)
    if not usage.check_and_increment(db, req.user_id, premium):
        raise HTTPException(status_code=429, detail=_LIMIT_DETAIL)
    return ai_service.organize(req)


@router.post("/coach", response_model=CoachResponse)
def coach(req: CoachRequest) -> CoachResponse:
    # Intentionally not rate-limited — the coach is the support surface.
    return ai_service.coach(req)


@router.post("/reflection", response_model=ReflectionResponse)
def reflection(req: ReflectionRequest) -> ReflectionResponse:
    # Premium-only (gated client-side); aggregate stats only, no content. Not rate-limited.
    return ai_service.reflection(req)
