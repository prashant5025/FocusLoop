"""Free-tier rate limiting for productivity AI (breakdown + organize).

Premium users bypass entirely. The coach endpoint is intentionally never limited.

NOTE: `is_premium` currently comes from the client. For production, verify the user's
entitlement server-side (App Store Server API / Google Play) instead of trusting the flag.
"""
from __future__ import annotations

from datetime import date

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..config import get_settings
from ..models import AIUsage


def check_and_increment(db: Session, user_id: str, is_premium: bool) -> bool:
    """Return True if the call is allowed (and record it); False if the free limit is hit."""
    if is_premium:
        return True

    limit = get_settings().free_daily_ai_limit
    today = date.today().isoformat()

    row = db.execute(
        select(AIUsage).where(AIUsage.user_id == user_id, AIUsage.day == today)
    ).scalar_one_or_none()

    current = row.count if row else 0
    if current >= limit:
        return False

    if row:
        row.count += 1
    else:
        db.add(AIUsage(user_id=user_id, day=today, count=1))
    db.commit()
    return True
