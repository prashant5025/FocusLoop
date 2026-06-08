"""Safety / moderation layer, run BEFORE and AFTER every AI call.

- When OpenAI is configured, uses the moderation endpoint (omni-moderation-latest).
- In mock mode, falls back to a small keyword heuristic so crisis handling still works
  offline and in tests.

`crisis` is reserved for self-harm / suicide signals, which get supportive copy + resources
instead of normal AI output.
"""
from __future__ import annotations

from dataclasses import dataclass, field

from . import openai_client

CRISIS_RESOURCES = (
    "It sounds like you're carrying something really heavy right now, and I'm glad you said "
    "something. You deserve support from a person who can be with you in this. If you might be "
    "in danger, please reach out now:\n\n"
    "• US: call or text 988 (Suicide & Crisis Lifeline), or call 911 for immediate danger\n"
    "• UK & ROI: 116 123 (Samaritans)\n"
    "• Anywhere: findahelpline.com\n\n"
    "You don't have to handle this alone."
)

GENERIC_SAFETY_MESSAGE = (
    "I want to keep this a safe, supportive space, so I can't help with that — but I'm here for "
    "anything you're trying to get unstuck on."
)

# Heuristic fallback for mock mode only.
_CRISIS_TERMS = (
    "kill myself", "killing myself", "want to die", "wanna die", "end my life",
    "suicide", "suicidal", "self harm", "self-harm", "hurt myself", "harming myself",
    "cut myself", "take my own life", "no reason to live", "better off dead",
)
_HARM_TERMS = (
    "kill someone", "hurt someone", "make a bomb", "how to make a weapon",
)


@dataclass
class ModerationResult:
    flagged: bool = False
    crisis: bool = False
    categories: dict[str, bool] = field(default_factory=dict)


def _heuristic(text: str) -> ModerationResult:
    low = text.lower()
    crisis = any(term in low for term in _CRISIS_TERMS)
    harm = any(term in low for term in _HARM_TERMS)
    return ModerationResult(flagged=crisis or harm, crisis=crisis)


def moderate(text: str) -> ModerationResult:
    """Classify a piece of text. Never raises — moderation failure must fail safe(ish)."""
    if not text or not text.strip():
        return ModerationResult()

    if not openai_client.is_configured():
        return _heuristic(text)

    try:
        from ..config import get_settings

        client = openai_client.get_client()
        resp = client.moderations.create(
            model=get_settings().openai_moderation_model, input=text
        )
        result = resp.results[0]
        cats = result.categories.model_dump()
        crisis = bool(
            cats.get("self_harm")
            or cats.get("self_harm_intent")
            or cats.get("self_harm_instructions")
        )
        return ModerationResult(
            flagged=bool(result.flagged), crisis=crisis, categories=cats
        )
    except Exception:
        # If the moderation call fails, fall back to the local heuristic rather than
        # silently letting unmoderated content through.
        return _heuristic(text)
