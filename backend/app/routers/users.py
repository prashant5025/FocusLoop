"""User data deletion — GDPR-style right to erasure for backend-held data."""
from __future__ import annotations

from fastapi import APIRouter, Depends
from sqlalchemy import delete
from sqlalchemy.orm import Session

from ..database import get_db
from ..models import AnalyticsEvent, ConsentRecord
from ..schemas.consent import DeleteUserResponse

router = APIRouter(prefix="/v1/users", tags=["users"])


@router.delete("/{user_id}", response_model=DeleteUserResponse)
def delete_user(user_id: str, db: Session = Depends(get_db)) -> DeleteUserResponse:
    consent_deleted = db.execute(
        delete(ConsentRecord).where(ConsentRecord.user_id == user_id)
    ).rowcount
    events_deleted = db.execute(
        delete(AnalyticsEvent).where(AnalyticsEvent.user_id == user_id)
    ).rowcount
    db.commit()
    return DeleteUserResponse(
        deleted=True,
        consent_records_deleted=consent_deleted or 0,
        analytics_events_deleted=events_deleted or 0,
    )
