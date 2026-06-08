"""Application configuration, loaded from environment / `.env`.

Secrets live only in the environment — never in source. See `.env.example`.
"""
from __future__ import annotations

from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    # OpenAI. When the key is blank the app runs in deterministic MOCK mode.
    openai_api_key: str | None = None
    openai_model: str = "gpt-4o-mini"
    openai_moderation_model: str = "omni-moderation-latest"

    # Persistence. SQLite by default; set DATABASE_URL for Postgres/Supabase.
    database_url: str = "sqlite:///./focusloop.db"

    # Misc
    cors_origins: str = "*"
    consent_version: str = "2026-06-07"

    # Free tier: max productivity-AI calls (breakdown + organize) per user per day.
    # The coach is intentionally NOT rate-limited (it's the support surface).
    free_daily_ai_limit: int = 5

    # Premium entitlement verification.
    # Path to the Apple root CA (PEM) used to anchor StoreKit JWS chains. Unset → no root pinning.
    apple_root_ca_path: str | None = None
    # When True (dev), a client-sent is_premium flag is honored if no/invalid signed transaction
    # is present. Set to False in production so only server-verified entitlements grant premium.
    allow_unverified_premium: bool = True

    @property
    def ai_configured(self) -> bool:
        return bool(self.openai_api_key and self.openai_api_key.strip())

    @property
    def cors_origin_list(self) -> list[str]:
        if self.cors_origins.strip() == "*":
            return ["*"]
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()
