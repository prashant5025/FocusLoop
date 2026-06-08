# FocusLoop Backend

FastAPI service wrapping OpenAI (Structured Outputs + moderation) for the FocusLoop app.

## Setup
```bash
python3.12 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env     # fill in OPENAI_API_KEY for real AI; leave blank for mock mode
```

## Run
```bash
uvicorn app.main:app --reload --port 8000
```
Open http://localhost:8000/docs for interactive API docs.

## Mock vs. real
- **No `OPENAI_API_KEY`** → mock mode: deterministic, schema-valid responses; moderation falls
  back to a local crisis keyword heuristic. `GET /v1/health` reports `"ai_configured": false`.
- **With a key** → real OpenAI: `chat.completions` with strict `json_schema` for breakdown/organize,
  and `omni-moderation-latest` run before and after every AI call.

## Test
```bash
pytest          # 17 tests; green without an API key (OpenAI is not called in mock mode)
```

## Layout
```
app/
├── main.py             # FastAPI app, CORS, router includes, /v1/health
├── config.py           # env/.env settings (pydantic-settings)
├── database.py         # SQLAlchemy engine/session (SQLite default; any DATABASE_URL)
├── models.py           # ConsentRecord, AnalyticsEvent (NO journal content stored)
├── schemas/            # Pydantic request/response models
├── services/
│   ├── structured.py   # JSON Schemas for Structured Outputs (mirrors AI_task.json)
│   ├── openai_client.py# lazy OpenAI client
│   ├── moderation.py   # before/after moderation + crisis detection + resources
│   └── ai_service.py   # orchestration + deterministic mock generators
└── routers/            # ai, consent, analytics, users
```

## Endpoints
See [`../docs/API_CONTRACT.md`](../docs/API_CONTRACT.md).

## Production notes
- Put secrets in a real secrets manager; `.env` is for local dev only and is gitignored.
- Swap SQLite for Postgres/Supabase via `DATABASE_URL=postgresql+psycopg://…`.
- Add auth (the per-install `user_id` is not an auth token) and rate limiting before shipping.
