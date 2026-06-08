# FocusLoop

An ADHD-friendly self-management app that helps you turn overwhelm into **one clear next action**.
Native SwiftUI iOS app (iOS 26.5, Liquid Glass) + a FastAPI backend that wraps OpenAI with a
safety/moderation layer, AI-consent tracking, privacy-respecting analytics, and a data-deletion
endpoint.

```
ADHD/
├── FocusLoop/              # iOS app (open FocusLoop/FocusLoop.xcodeproj in Xcode 26.5)
│   └── FocusLoop/
│       ├── App/            # @main app, AppState, RootTabView bootstrap
│       ├── DesignSystem/   # Theme tokens + Liquid Glass / content-card modifiers
│       ├── Models/         # SwiftData @Model types + sample/preview data
│       ├── Networking/     # AppConfig, API DTOs, BackendClient (+ MockBackendService)
│       ├── Services/       # NotificationManager, Haptics
│       ├── Components/     # 12 reusable views (tab bar, buttons, cards, chips, ring…)
│       ├── Views/          # 10 screens (Today, Plan, Focus, Coach, Insights, …)
│       └── Resources/      # Assets (AccentColor, AppIcon)
├── backend/               # FastAPI service (OpenAI Structured Outputs + safety)
├── prompts/               # coach_system_prompt.md (the ADHD coach persona)
├── docs/                  # API_CONTRACT.md, IOS_VIEW_CONTRACT.md
└── AI_task.json           # OpenAI structured-output schema for task breakdowns
```

## What's built

**iOS app** — all 5 tabs (Today / Plan / Focus / Coach / Insights), onboarding + AI consent,
brain dump, AI task breakdown, full-screen focus timer with "I got distracted" (no shame),
coach chat, weekly insights with charts, and settings (consent review, reminders, **delete my
data**, backend URL override). Local-first persistence via SwiftData; reminders via
UserNotifications. Accessibility-first: VoiceOver labels, Dynamic Type, dark mode, Reduce Motion.

**Backend** — `/v1/ai/breakdown`, `/v1/ai/organize`, `/v1/ai/coach` (each runs moderation
**before and after** the model call), `/v1/consent`, `/v1/users/{id}` (deletion),
`/v1/analytics/event` (event names only — content is rejected), `/v1/health`. Runs in a
deterministic **mock mode** with no API key so the whole app works offline in development.

## Privacy & safety model
- Your tasks, notes, brain dumps, and coach messages live **on your device** (SwiftData).
- The backend **does not store** journal/chat content — it processes a request and discards it.
- A moderation layer runs around every AI call; crisis content returns supportive copy +
  resources (988 / Samaritans / findahelpline.com) instead of normal AI output.
- Analytics records **event names only** (`task_started`, `focus_session_started`, …).
- "Delete my data" wipes both local SwiftData and the backend's consent/analytics rows.

---

## Run it

### 1) Backend
```bash
cd backend
python3.12 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env          # optional: add your OPENAI_API_KEY to enable real AI
uvicorn app.main:app --reload --port 8000
```
- **No key?** It runs in mock mode and returns realistic, schema-valid responses.
- **Real AI?** Put your key in `backend/.env` as `OPENAI_API_KEY=sk-…` (never commit it).
- Tests: `pytest` (green without a key — OpenAI is mocked).

### 2) iOS app
1. Open `FocusLoop/FocusLoop.xcodeproj` in **Xcode 26.5**.
2. Select an **iPhone (iOS 26.5)** simulator and Run (⌘R).
3. The app talks to `http://localhost:8000` by default (overridable in Settings → Developer).
   The simulator reaches your Mac's localhost directly; ATS allows local networking in dev.

> The app is fully usable even if the backend isn't running for some flows, but AI features
> (breakdown / organize / coach) need the backend up (mock mode is fine).

## OpenAI configuration
- `OPENAI_MODEL` (default `gpt-4o-mini`) — any model that supports Structured Outputs.
- `OPENAI_MODERATION_MODEL` (default `omni-moderation-latest`).
- `DATABASE_URL` (default SQLite) — set a `postgresql+psycopg://…` URL for Postgres/Supabase.

See `docs/API_CONTRACT.md` for the full request/response contract.

## Deploy the backend
To run the app anywhere (no same-Wi-Fi requirement), deploy the backend behind public HTTPS.
A `Dockerfile`, `render.yaml` (Render Blueprint + managed Postgres), and `Procfile` are included
and verified by running the production image locally. Step-by-step: **[`backend/DEPLOY.md`](backend/DEPLOY.md)**.
Then point the app at the URL (Settings → Developer → Backend URL, or `BackendBaseURL` in Info.plist).
