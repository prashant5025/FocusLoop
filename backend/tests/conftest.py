"""Test config: force MOCK mode (no OpenAI key) and an isolated temp SQLite DB.

These env vars are set BEFORE importing the app so config/database pick them up.
"""
import os
import tempfile

os.environ["OPENAI_API_KEY"] = ""
_TMP = tempfile.mkdtemp(prefix="focusloop_test_")
os.environ["DATABASE_URL"] = f"sqlite:///{_TMP}/test.db"
os.environ["CONSENT_VERSION"] = "2026-06-07"

import pytest  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402

from app.main import app  # noqa: E402


@pytest.fixture()
def client():
    with TestClient(app) as c:
        yield c
