# Deploying the FocusLoop backend

Goal: put the API behind a public **HTTPS** URL so the iOS app works anywhere — no same-Wi-Fi
requirement. Everything here is prepared and was **verified by running the production Docker
image locally** (health, breakdown, and the crisis path all returned correctly).

> What you must do yourself (I can't, and shouldn't, do these): create the hosting account,
> paste your `OPENAI_API_KEY` into the host's dashboard, and click Deploy. Your key never goes
> in git or chat.

## Recommended: Render (simplest — managed Postgres + automatic HTTPS)

A `render.yaml` blueprint is included; it provisions the web service **and** a Postgres database
and wires `DATABASE_URL` automatically.

1. Push this repo to GitHub (if it isn't already).
2. Go to **render.com** → sign in → **New → Blueprint** → pick this repo. Render reads
   `backend/render.yaml`.
3. When prompted, set the secret **`OPENAI_API_KEY`** = your `sk-…` key. (Leave it blank to run
   in mock mode first — the app still works, with canned AI.)
4. Click **Apply**. Render builds, runs `uvicorn`, creates the DB, and gives you a URL like
   `https://focusloop-api.onrender.com`.
5. Verify: open `https://<your-url>/v1/health` → `{"status":"ok","ai_configured":true}`.

Notes:
- Free tier **spins down when idle** (~30s cold start on the next request) and free Postgres is
  time-limited — fine to start; upgrade when you have users.
- `ALLOW_UNVERIFIED_PREMIUM` is `"1"` in the blueprint so you can test premium without real
  purchases. **Flip it to `"0"` for App Store production** (then only server-verified StoreKit
  transactions grant premium) and set `APPLE_ROOT_CA_PATH` to AppleRootCA-G3.

## Alternative: any container host (Fly.io, Railway, Cloud Run, …)

A production `Dockerfile` is included and verified. Build context is this `backend/` dir.
```bash
docker build -t focusloop-api ./backend
docker run -p 8000:8000 -e OPENAI_API_KEY=sk-… -e DATABASE_URL=postgresql://… focusloop-api
```
- Railway/Heroku: a `Procfile` is included (`web: uvicorn …`).
- Always set `DATABASE_URL` to a managed **Postgres** (the app rewrites `postgres://` →
  `postgresql+psycopg://` automatically). Don't rely on SQLite in the cloud — it's wiped on redeploy.

## Required / useful env vars
| Var | Purpose |
|---|---|
| `OPENAI_API_KEY` | real AI (blank = mock mode) |
| `DATABASE_URL` | managed Postgres connection string |
| `ALLOW_UNVERIFIED_PREMIUM` | `1` dev/testing, `0` production |
| `APPLE_ROOT_CA_PATH` | path to AppleRootCA-G3 (PEM) for strict entitlement checks |
| `OPENAI_MODEL` | default `gpt-4o-mini` |
| `CONSENT_VERSION`, `CORS_ORIGINS` | optional |

## Point the iOS app at it
The app reads `BackendBaseURL` (Info.plist) and allows a runtime override. Two ways:
1. **No rebuild:** in the app → **Settings → Developer → Backend URL** → enter
   `https://<your-url>` → Save.
2. **Bake it in (recommended for TestFlight):** set `BackendBaseURL` in `FocusLoop/Info.plist`
   to `https://<your-url>` so every install defaults to production.

HTTPS just works under iOS App Transport Security — no plist exceptions needed (the local-network
keys are only for dev). Once pointed at the deployed URL, the app works without your Mac running.

## Before the App Store
- `ALLOW_UNVERIFIED_PREMIUM=0` + Apple root cert (server-verified entitlements only).
- Add request rate limiting / basic abuse protection and structured logging.
- Use Alembic for DB migrations once the schema evolves (today the app `create_all`s on startup).
- Consider Apple's `app-store-server-library` for fuller receipt/notification handling.
