"""AI orchestration: moderation -> model (or deterministic mock) -> output moderation.

Every public function returns fully-validated Pydantic response models and never raises for
ordinary failures — the iOS app must always get a usable, schema-valid answer.
"""
from __future__ import annotations

import json
import logging
import re
from functools import lru_cache
from pathlib import Path

logger = logging.getLogger(__name__)

from ..config import get_settings
from ..schemas.ai import (
    Breakdown,
    BreakdownRequest,
    BreakdownResponse,
    BreakdownStep,
    CoachRequest,
    CoachResponse,
    OrganizeGroups,
    OrganizeItem,
    OrganizeRequest,
    OrganizeResponse,
    ReflectionRequest,
    ReflectionResponse,
    ReminderSuggestion,
)
from . import moderation, openai_client
from .structured import BREAKDOWN_SCHEMA, ORGANIZE_SCHEMA

_FOCUS_CHOICES = (5, 10, 15, 25)

_FALLBACK_COACH_PROMPT = (
    "You are Loop, a warm, calm, non-judgmental ADHD coach. Keep replies to 2-5 sentences, "
    "lead with one tiny next action, never use shame or streak-loss framing (say 'let's restart "
    "today'), and you are not a doctor. If someone is in crisis, respond with care and share "
    "crisis resources."
)


@lru_cache
def coach_system_prompt() -> str:
    """Load prompts/coach_system_prompt.md from the repo root; fall back to a short version."""
    here = Path(__file__).resolve()
    for parent in here.parents:
        candidate = parent / "prompts" / "coach_system_prompt.md"
        if candidate.exists():
            return candidate.read_text(encoding="utf-8")
    return _FALLBACK_COACH_PROMPT


# --------------------------------------------------------------------------------------
# small helpers
# --------------------------------------------------------------------------------------
def _pick_focus(total_minutes: int) -> int:
    if total_minutes <= 10:
        return 5
    if total_minutes <= 20:
        return 10
    if total_minutes <= 40:
        return 15
    return 25


def _split_into_chunks(text: str) -> list[str]:
    raw = re.split(r"[\n;,•]+|\.\s+|\s+(?:and then|then)\s+", text)
    chunks = [c.strip(" \t-•") for c in raw if c and c.strip(" \t-•")]
    # de-dupe, preserve order
    seen: set[str] = set()
    out: list[str] = []
    for c in chunks:
        key = c.lower()
        if key not in seen:
            seen.add(key)
            out.append(c)
    return out


def _short_title(text: str, limit: int = 60) -> str:
    t = " ".join(text.split())
    return t if len(t) <= limit else t[: limit - 1].rstrip() + "…"


def _structured_call(system: str, user: str, schema: dict, name: str) -> dict:
    """Call the model with strict Structured Outputs and return parsed JSON."""
    client = openai_client.get_client()
    resp = client.chat.completions.create(
        model=get_settings().openai_model,
        messages=[
            {"role": "system", "content": system},
            {"role": "user", "content": user},
        ],
        response_format={
            "type": "json_schema",
            "json_schema": {"name": name, "strict": True, "schema": schema},
        },
        temperature=0.4,
    )
    return json.loads(resp.choices[0].message.content)


# --------------------------------------------------------------------------------------
# mock generators (used when OPENAI_API_KEY is unset, and as a safety fallback)
# --------------------------------------------------------------------------------------
def _mock_breakdown(req: BreakdownRequest) -> Breakdown:
    chunks = _split_into_chunks(req.brain_dump) or [req.brain_dump.strip()]
    energy = req.energy_hint or "medium"
    context = req.context_hint or "other"
    steps: list[BreakdownStep] = []
    for i, chunk in enumerate(chunks[:8]):
        minutes = 5 if len(chunk) < 40 else 10
        steps.append(
            BreakdownStep(
                title=_short_title(chunk),
                estimated_minutes=minutes,
                energy_level="low" if i == 0 else energy,
                context=context,
            )
        )
    total = sum(s.estimated_minutes for s in steps)
    first = steps[0].title
    return Breakdown(
        summary=f"Here's a calm way through “{_short_title(req.brain_dump, 80)}”. "
        "Small steps, no rush.",
        next_tiny_action=f"Just start: {first.lower()}",
        estimated_total_minutes=total,
        suggested_focus_minutes=_pick_focus(total),
        steps=steps,
        reminder_suggestions=[
            ReminderSuggestion(
                title=f"Nudge: {first}", suggested_time_description="in about an hour"
            )
        ],
        safety_note="This is a supportive planning aid, not medical advice.",
    )


def _mock_organize(req: OrganizeRequest) -> OrganizeGroups:
    chunks = _split_into_chunks(req.brain_dump) or [req.brain_dump.strip()]
    groups = OrganizeGroups()
    for chunk in chunks:
        low = chunk.lower()
        item = OrganizeItem(title=_short_title(chunk))
        if any(w in low for w in ("maybe", "someday", "not sure", "delete", "drop")):
            groups.maybe_delete.append(item)
        elif any(w in low for w in ("schedule", "appointment", "meeting", "tomorrow", "monday",
                                    "tuesday", "wednesday", "thursday", "friday", "deadline")):
            groups.schedule.append(item)
        elif any(w in low for w in ("later", "eventually", "after", "next week")):
            groups.later.append(item)
        else:
            groups.do_now.append(item)
    # make sure there's at least one actionable suggestion
    if not groups.do_now and (groups.schedule or groups.later or groups.maybe_delete):
        moved = (groups.schedule or groups.later or groups.maybe_delete).pop(0)
        groups.do_now.append(moved)
    return groups


def _mock_coach_reply(req: CoachRequest) -> str:
    last = next((m.content for m in reversed(req.messages) if m.role == "user"), "")
    snippet = _short_title(last, 50)
    return (
        f"Thanks for telling me about “{snippet}”. Let's make the first step almost silly-small — "
        "what's the tiniest physical thing you could do in the next two minutes? "
        "We can build from there, and if today's been rough, we just restart today."
    )


# --------------------------------------------------------------------------------------
# public API
# --------------------------------------------------------------------------------------
def _crisis_breakdown(message: str) -> Breakdown:
    return Breakdown(
        summary="Let's keep things gentle for a moment.",
        next_tiny_action="Take one slow breath, and consider reaching out to someone you trust.",
        estimated_total_minutes=5,
        suggested_focus_minutes=5,
        steps=[
            BreakdownStep(
                title="Take one slow breath",
                estimated_minutes=1,
                energy_level="low",
                context="home",
            )
        ],
        reminder_suggestions=[],
        safety_note=message,
    )


def breakdown(req: BreakdownRequest) -> BreakdownResponse:
    pre = moderation.moderate(req.brain_dump)
    if pre.crisis:
        msg = moderation.CRISIS_RESOURCES
        return BreakdownResponse(
            breakdown=_crisis_breakdown(msg), flagged=True, safety_message=msg
        )
    if pre.flagged:
        msg = moderation.GENERIC_SAFETY_MESSAGE
        return BreakdownResponse(
            breakdown=_crisis_breakdown(msg), flagged=True, safety_message=msg
        )

    if openai_client.is_configured():
        try:
            system = (
                "You are FocusLoop's task planner for people with ADHD. Turn the user's brain "
                "dump into one tiny next action plus a short, energy-aware plan (max 8 steps). "
                "Be warm, concrete, and non-judgmental. Use 1 to 8 steps and at most 3 "
                "reminder_suggestions. estimated_minutes are rough. "
                "suggested_focus_minutes must be one of 5, 10, 15, 25."
            )
            hint = ""
            if req.context_hint:
                hint += f" Context hint: {req.context_hint}."
            if req.energy_hint:
                hint += f" Current energy: {req.energy_hint}."
            data = _structured_call(
                system, req.brain_dump + hint, BREAKDOWN_SCHEMA, "adhd_task_breakdown"
            )
            bd = Breakdown.model_validate(data)
        except Exception:
            logger.exception("AI breakdown call failed; using mock fallback")
            bd = _mock_breakdown(req)
    else:
        bd = _mock_breakdown(req)

    # output moderation on the summary + next action
    post = moderation.moderate(f"{bd.summary} {bd.next_tiny_action}")
    if post.flagged:
        msg = moderation.CRISIS_RESOURCES if post.crisis else moderation.GENERIC_SAFETY_MESSAGE
        return BreakdownResponse(
            breakdown=_crisis_breakdown(msg), flagged=True, safety_message=msg
        )
    return BreakdownResponse(breakdown=bd, flagged=False, safety_message=None)


def organize(req: OrganizeRequest) -> OrganizeResponse:
    pre = moderation.moderate(req.brain_dump)
    if pre.flagged:
        msg = moderation.CRISIS_RESOURCES if pre.crisis else moderation.GENERIC_SAFETY_MESSAGE
        return OrganizeResponse(groups=OrganizeGroups(), flagged=True, safety_message=msg)

    if openai_client.is_configured():
        try:
            system = (
                "You help someone with ADHD triage a brain dump into four buckets: do_now "
                "(quick, high-impact), schedule (needs a time), later (not urgent), and "
                "maybe_delete (probably not worth it). Keep titles short and kind. "
                "reason/estimated_minutes/energy_level may be null."
            )
            data = _structured_call(system, req.brain_dump, ORGANIZE_SCHEMA, "adhd_organize")
            groups = OrganizeGroups.model_validate(data)
        except Exception:
            logger.exception("AI organize call failed; using mock fallback")
            groups = _mock_organize(req)
    else:
        groups = _mock_organize(req)

    # Output moderation over everything the model produced.
    texts: list[str] = []
    for bucket in (groups.do_now, groups.schedule, groups.later, groups.maybe_delete):
        for item in bucket:
            texts.append(item.title)
            if item.reason:
                texts.append(item.reason)
    post = moderation.moderate(" ".join(texts))
    if post.flagged:
        msg = moderation.CRISIS_RESOURCES if post.crisis else moderation.GENERIC_SAFETY_MESSAGE
        return OrganizeResponse(groups=OrganizeGroups(), flagged=True, safety_message=msg)

    return OrganizeResponse(groups=groups, flagged=False, safety_message=None)


def coach(req: CoachRequest) -> CoachResponse:
    last_user = next((m.content for m in reversed(req.messages) if m.role == "user"), "")
    pre = moderation.moderate(last_user)
    if pre.crisis:
        return CoachResponse(
            reply=moderation.CRISIS_RESOURCES,
            flagged=True,
            safety_message=moderation.CRISIS_RESOURCES,
            crisis=True,
        )
    if pre.flagged:
        return CoachResponse(
            reply=moderation.GENERIC_SAFETY_MESSAGE,
            flagged=True,
            safety_message=moderation.GENERIC_SAFETY_MESSAGE,
        )

    if openai_client.is_configured():
        try:
            client = openai_client.get_client()
            messages = [{"role": "system", "content": coach_system_prompt()}]
            messages += [{"role": m.role, "content": m.content} for m in req.messages]
            resp = client.chat.completions.create(
                model=get_settings().openai_model, messages=messages, temperature=0.7
            )
            reply = (resp.choices[0].message.content or "").strip() or _mock_coach_reply(req)
        except Exception:
            logger.exception("AI coach call failed; using mock fallback")
            reply = _mock_coach_reply(req)
    else:
        reply = _mock_coach_reply(req)

    post = moderation.moderate(reply)
    if post.flagged:
        # Crisis content in the model's OWN output must still surface resources, not a refusal.
        msg = moderation.CRISIS_RESOURCES if post.crisis else moderation.GENERIC_SAFETY_MESSAGE
        return CoachResponse(
            reply=msg,
            flagged=True,
            safety_message=msg,
            crisis=post.crisis,
        )
    return CoachResponse(reply=reply, flagged=False, safety_message=None, crisis=False)


def _mock_reflection(req: ReflectionRequest) -> str:
    if req.focus_sessions == 0 and req.tasks_started == 0:
        return (
            "This week was quiet — and that's allowed. Every week is a clean start. "
            "Pick one tiny thing today and let it count."
        )
    parts: list[str] = []
    if req.focus_sessions:
        s = "session" if req.focus_sessions == 1 else "sessions"
        parts.append(f"You showed up for {req.focus_sessions} focus {s} — that's the brave part.")
    if req.tasks_started:
        t = "thing" if req.tasks_started == 1 else "things"
        parts.append(f"You got {req.tasks_started} {t} going, and starting is the win.")
    if req.total_focus_minutes:
        when = f" often in the {req.best_focus_time.lower()}" if req.best_focus_time != "—" else ""
        parts.append(f"That's {req.total_focus_minutes} minutes of choosing to begin{when}.")
    parts.append("Be gentle with the rest — you can always restart today.")
    return " ".join(parts)


def reflection(req: ReflectionRequest) -> ReflectionResponse:
    if openai_client.is_configured():
        try:
            system = (
                "You are FocusLoop's warm ADHD coach writing a short weekly reflection from the "
                "user's anonymized stats (numbers only — there is no personal content). Be "
                "encouraging and non-judgmental, celebrate starting (never streaks), use "
                "'restart today' energy, and never shame. Keep it to 3-5 short sentences."
            )
            user = (
                f"Period: {req.period}. Focus sessions started: {req.focus_sessions}. "
                f"Total focus minutes: {req.total_focus_minutes}. Tasks started: "
                f"{req.tasks_started}. Best focus time: {req.best_focus_time}. Distractions "
                f"noted: {req.distractions}. Completion rate: {req.completion_rate}%. "
                f"Days active: {req.days_active}."
            )
            client = openai_client.get_client()
            resp = client.chat.completions.create(
                model=get_settings().openai_model,
                messages=[
                    {"role": "system", "content": system},
                    {"role": "user", "content": user},
                ],
                temperature=0.7,
            )
            text = (resp.choices[0].message.content or "").strip() or _mock_reflection(req)
        except Exception:
            logger.exception("AI reflection call failed; using mock fallback")
            text = _mock_reflection(req)
    else:
        text = _mock_reflection(req)

    post = moderation.moderate(text)
    if post.flagged:
        msg = moderation.CRISIS_RESOURCES if post.crisis else moderation.GENERIC_SAFETY_MESSAGE
        return ReflectionResponse(reflection=msg, flagged=True, safety_message=msg)
    return ReflectionResponse(reflection=text, flagged=False, safety_message=None)
