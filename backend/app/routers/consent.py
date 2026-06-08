"""AI-consent tracking."""
from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..database import get_db
from ..models import ConsentRecord
from ..schemas.consent import ConsentRecordOut, ConsentRequest, ConsentResponse

router = APIRouter(prefix="/v1/consent", tags=["consent"])


@router.post("", response_model=ConsentResponse)
def record_consent(req: ConsentRequest, db: Session = Depends(get_db)) -> ConsentResponse:
    rec = ConsentRecord(
        user_id=req.user_id,
        consent_type=req.consent_type,
        granted=req.granted,
        version=req.version,
    )
    db.add(rec)
    db.commit()
    db.refresh(rec)
    return ConsentResponse(ok=True, recorded_at=rec.recorded_at)


@router.get("/{user_id}", response_model=ConsentRecordOut)
def latest_consent(user_id: str, db: Session = Depends(get_db)) -> ConsentRecordOut:
    rec = db.execute(
        select(ConsentRecord)
        .where(ConsentRecord.user_id == user_id)
        .order_by(ConsentRecord.recorded_at.desc())
        .limit(1)
    ).scalar_one_or_none()
    if rec is None:
        raise HTTPException(status_code=404, detail="No consent recorded for this user.")
    return ConsentRecordOut(
        user_id=rec.user_id,
        consent_type=rec.consent_type,
        granted=rec.granted,
        version=rec.version,
        recorded_at=rec.recorded_at,
    )
