"""FocusLoop backend — FastAPI app entrypoint.

Run locally:  uvicorn app.main:app --reload --port 8000
"""
from __future__ import annotations

from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .config import get_settings
from .database import init_db
from .routers import ai, analytics, consent, users


@asynccontextmanager
async def lifespan(app: FastAPI):
    init_db()
    yield


app = FastAPI(title="FocusLoop API", version="1.0.0", lifespan=lifespan)

settings = get_settings()
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origin_list,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(ai.router)
app.include_router(consent.router)
app.include_router(analytics.router)
app.include_router(users.router)


@app.get("/v1/health", tags=["health"])
def health() -> dict:
    return {"status": "ok", "ai_configured": get_settings().ai_configured}
