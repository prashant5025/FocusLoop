"""JSON Schemas for OpenAI Structured Outputs (strict mode).

The breakdown schema mirrors the project's AI_task.json verbatim. The organize schema is
defined here. Both satisfy strict-mode rules: every property is listed in `required` and
`additionalProperties` is false; optional values are expressed as nullable types.
"""
from __future__ import annotations

# Mirrors ../../AI_task.json. NOTE: OpenAI Structured Outputs (strict mode) does not support
# the array-size keywords `minItems`/`maxItems`, so they are intentionally omitted here — the
# 1-8 steps / max-3 reminders bounds are enforced by the Pydantic `Breakdown` model and the
# system prompt instead. AI_task.json keeps them as design documentation.
BREAKDOWN_SCHEMA: dict = {
    "type": "object",
    "additionalProperties": False,
    "properties": {
        "summary": {"type": "string"},
        "next_tiny_action": {"type": "string"},
        "estimated_total_minutes": {"type": "integer"},
        "suggested_focus_minutes": {"type": "integer", "enum": [5, 10, 15, 25]},
        "steps": {
            "type": "array",
            "items": {
                "type": "object",
                "additionalProperties": False,
                "properties": {
                    "title": {"type": "string"},
                    "estimated_minutes": {"type": "integer"},
                    "energy_level": {"type": "string", "enum": ["low", "medium", "high"]},
                    "context": {
                        "type": "string",
                        "enum": ["home", "work", "school", "errand", "digital", "other"],
                    },
                },
                "required": ["title", "estimated_minutes", "energy_level", "context"],
            },
        },
        "reminder_suggestions": {
            "type": "array",
            "items": {
                "type": "object",
                "additionalProperties": False,
                "properties": {
                    "title": {"type": "string"},
                    "suggested_time_description": {"type": "string"},
                },
                "required": ["title", "suggested_time_description"],
            },
        },
        "safety_note": {"type": "string"},
    },
    "required": [
        "summary",
        "next_tiny_action",
        "estimated_total_minutes",
        "suggested_focus_minutes",
        "steps",
        "reminder_suggestions",
        "safety_note",
    ],
}

_ORGANIZE_ITEM = {
    "type": "object",
    "additionalProperties": False,
    "properties": {
        "title": {"type": "string"},
        "reason": {"type": ["string", "null"]},
        "estimated_minutes": {"type": ["integer", "null"]},
        "energy_level": {"type": ["string", "null"]},
    },
    "required": ["title", "reason", "estimated_minutes", "energy_level"],
}

ORGANIZE_SCHEMA: dict = {
    "type": "object",
    "additionalProperties": False,
    "properties": {
        "do_now": {"type": "array", "items": _ORGANIZE_ITEM},
        "schedule": {"type": "array", "items": _ORGANIZE_ITEM},
        "later": {"type": "array", "items": _ORGANIZE_ITEM},
        "maybe_delete": {"type": "array", "items": _ORGANIZE_ITEM},
    },
    "required": ["do_now", "schedule", "later", "maybe_delete"],
}
