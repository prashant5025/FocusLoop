"""Request/response models for the AI endpoints. Mirrors docs/API_CONTRACT.md."""
from __future__ import annotations

from typing import Literal, Optional

from pydantic import BaseModel, Field

EnergyLevel = Literal["low", "medium", "high"]
TaskContext = Literal["home", "work", "school", "errand", "digital", "other"]
FocusMinutes = Literal[5, 10, 15, 25]


# ---- breakdown (matches AI_task.json) -------------------------------------------------
class BreakdownStep(BaseModel):
    title: str
    estimated_minutes: int
    energy_level: EnergyLevel
    context: TaskContext


class ReminderSuggestion(BaseModel):
    title: str
    suggested_time_description: str


class Breakdown(BaseModel):
    summary: str
    next_tiny_action: str
    estimated_total_minutes: int
    suggested_focus_minutes: FocusMinutes
    steps: list[BreakdownStep] = Field(min_length=1, max_length=8)
    reminder_suggestions: list[ReminderSuggestion] = Field(max_length=3)
    safety_note: str


class BreakdownRequest(BaseModel):
    user_id: str
    brain_dump: str = Field(min_length=1)
    context_hint: Optional[TaskContext] = None
    energy_hint: Optional[EnergyLevel] = None
    is_premium: bool = False
    entitlement_jws: Optional[str] = None


class BreakdownResponse(BaseModel):
    breakdown: Breakdown
    flagged: bool = False
    safety_message: Optional[str] = None


# ---- organize -------------------------------------------------------------------------
class OrganizeItem(BaseModel):
    title: str
    reason: Optional[str] = None
    estimated_minutes: Optional[int] = None
    energy_level: Optional[str] = None


class OrganizeGroups(BaseModel):
    do_now: list[OrganizeItem] = Field(default_factory=list)
    schedule: list[OrganizeItem] = Field(default_factory=list)
    later: list[OrganizeItem] = Field(default_factory=list)
    maybe_delete: list[OrganizeItem] = Field(default_factory=list)


class OrganizeRequest(BaseModel):
    user_id: str
    brain_dump: str = Field(min_length=1)
    is_premium: bool = False
    entitlement_jws: Optional[str] = None


class OrganizeResponse(BaseModel):
    groups: OrganizeGroups
    flagged: bool = False
    safety_message: Optional[str] = None


# ---- coach ----------------------------------------------------------------------------
class CoachMessage(BaseModel):
    role: Literal["user", "assistant"]
    content: str


class CoachRequest(BaseModel):
    user_id: str
    messages: list[CoachMessage] = Field(min_length=1)


class CoachResponse(BaseModel):
    reply: str
    flagged: bool = False
    safety_message: Optional[str] = None
    crisis: bool = False


# ---- weekly reflection (premium) ------------------------------------------------------
# AGGREGATE NUMBERS ONLY — never task/journal content. The server processes and discards.
class ReflectionRequest(BaseModel):
    user_id: str
    period: str = "this week"
    focus_sessions: int = 0
    total_focus_minutes: int = 0
    tasks_started: int = 0
    best_focus_time: str = "—"
    distractions: int = 0
    completion_rate: int = 0  # 0-100
    days_active: int = 0


class ReflectionResponse(BaseModel):
    reflection: str
    flagged: bool = False
    safety_message: Optional[str] = None
