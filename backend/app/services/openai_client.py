"""Thin lazy wrapper around the OpenAI client.

The client is created lazily so the app boots fine with no key (mock mode). Callers should
check `is_configured()` before using `get_client()`.
"""
from __future__ import annotations

from functools import lru_cache
from typing import Optional

from ..config import get_settings


def is_configured() -> bool:
    return get_settings().ai_configured


@lru_cache
def get_client():  # -> openai.OpenAI
    """Return a cached OpenAI client. Only call when is_configured() is True."""
    from openai import OpenAI

    settings = get_settings()
    return OpenAI(api_key=settings.openai_api_key)


def reset_client_cache() -> None:
    """Test hook — drop the cached client (e.g. after monkeypatching settings)."""
    get_client.cache_clear()
