"""Consent + user-data-deletion schemas."""
from __future__ import annotations

from datetime import datetime
from typing import Literal

from pydantic import BaseModel


class ConsentRequest(BaseModel):
    user_id: str
    consent_type: Literal["ai_processing"] = "ai_processing"
    granted: bool
    version: str


class ConsentResponse(BaseModel):
    ok: bool = True
    recorded_at: datetime


class ConsentRecordOut(BaseModel):
    user_id: str
    consent_type: str
    granted: bool
    version: str
    recorded_at: datetime


class DeleteUserResponse(BaseModel):
    deleted: bool = True
    consent_records_deleted: int
    analytics_events_deleted: int
