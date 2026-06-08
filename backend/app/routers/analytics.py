"""Privacy-respecting analytics — event names only."""
from __future__ import annotations

from datetime import datetime, timezone

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from ..database import get_db
from ..models import AnalyticsEvent
from ..schemas.analytics import AnalyticsEventIn, AnalyticsResponse

router = APIRouter(prefix="/v1/analytics", tags=["analytics"])


@router.post("/event", response_model=AnalyticsResponse)
def log_event(event: AnalyticsEventIn, db: Session = Depends(get_db)) -> AnalyticsResponse:
    db.add(
        AnalyticsEvent(
            user_id=event.user_id,
            name=event.name,
            ts=event.ts or datetime.now(timezone.utc),
        )
    )
    db.commit()
    return AnalyticsResponse(ok=True)
