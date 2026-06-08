"""Privacy-respecting analytics schema. Event NAME only — content is rejected."""
from __future__ import annotations

from datetime import datetime
from typing import Literal, Optional

from pydantic import BaseModel, ConfigDict

# Allow-list of event names. Anything else is rejected so we can't accidentally
# start logging free-form (content-bearing) strings.
EventName = Literal[
    "app_opened",
    "task_started",
    "focus_session_started",
    "routine_attempted",
    "plan_organized",
    "coach_message_sent",
]


class AnalyticsEventIn(BaseModel):
    # forbid extra fields so no content-like payload can ride along
    model_config = ConfigDict(extra="forbid")

    user_id: str
    name: EventName
    ts: Optional[datetime] = None


class AnalyticsResponse(BaseModel):
    ok: bool = True
