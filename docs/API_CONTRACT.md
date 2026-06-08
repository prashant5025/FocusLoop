# FocusLoop API Contract (v1)

The iOS app is **local-first**: all task / routine / focus / journal data lives on-device in
SwiftData. The backend is used **only** for AI features, AI-consent tracking, privacy-respecting
analytics, and a user-data-deletion endpoint. The backend **does not persist** brain-dump text,
coach messages, or any other journal content — it processes and discards them.

- Base URL (local dev): `http://localhost:8000`
- All routes are namespaced under `/v1`.
- All requests/responses are JSON (`Content-Type: application/json`).
- `user_id` is a stable per-install UUID generated on the device on first launch.

---

## `GET /v1/health`
Liveness probe.

**200**
```json
{ "status": "ok", "ai_configured": true }
```
`ai_configured` is `false` when no `OPENAI_API_KEY` is set (the server still runs and returns
deterministic mock AI responses so the app is fully usable in development).

---

## `POST /v1/ai/breakdown`
Turn a brain dump / overwhelming task into one tiny next action plus a short, energy-aware plan.
Moderates the input **before** the model call and the summary **after**.

**Request**
```json
{
  "user_id": "uuid",
  "brain_dump": "string (the thing the user is overwhelmed by)",
  "context_hint": "home | work | school | errand | digital | other | null",
  "energy_hint": "low | medium | high | null"
}
```

**200** — `breakdown` matches `AI_task.json` exactly.
```json
{
  "breakdown": {
    "summary": "string",
    "next_tiny_action": "string",
    "estimated_total_minutes": 30,
    "suggested_focus_minutes": 10,
    "steps": [
      { "title": "string", "estimated_minutes": 5, "energy_level": "low|medium|high",
        "context": "home|work|school|errand|digital|other" }
    ],
    "reminder_suggestions": [
      { "title": "string", "suggested_time_description": "string" }
    ],
    "safety_note": "string"
  },
  "flagged": false,
  "safety_message": null
}
```
When the input is flagged by moderation, `flagged` is `true`, `safety_message` carries a gentle,
non-judgmental message (plus crisis resources for self-harm content), and `breakdown` still returns
a safe, minimal fallback so the UI never breaks.

---

## `POST /v1/ai/organize`
Group a brain dump into action buckets for the Plan screen.

**Request**
```json
{ "user_id": "uuid", "brain_dump": "string" }
```

**200**
```json
{
  "groups": {
    "do_now":      [ { "title": "string", "reason": "string|null", "estimated_minutes": 5,  "energy_level": "low|medium|high|null" } ],
    "schedule":    [ { "title": "string", "reason": "string|null", "estimated_minutes": null, "energy_level": null } ],
    "later":       [ { "title": "string", "reason": "string|null", "estimated_minutes": null, "energy_level": null } ],
    "maybe_delete":[ { "title": "string", "reason": "string|null", "estimated_minutes": null, "energy_level": null } ]
  },
  "flagged": false,
  "safety_message": null
}
```

---

## `POST /v1/ai/coach`
ADHD coach chat. Moderates the latest user message **before** the model call and the reply
**after**. On crisis content, returns supportive copy + resources and sets `crisis: true`.

**Request**
```json
{
  "user_id": "uuid",
  "messages": [ { "role": "user|assistant", "content": "string" } ]
}
```

**200**
```json
{ "reply": "string", "flagged": false, "safety_message": null, "crisis": false }
```

---

## `POST /v1/consent`
Record AI-processing consent (required before any `/v1/ai/*` call from the app).

**Request**
```json
{ "user_id": "uuid", "consent_type": "ai_processing", "granted": true, "version": "2026-06-07" }
```

**200**
```json
{ "ok": true, "recorded_at": "2026-06-07T12:00:00Z" }
```

## `GET /v1/consent/{user_id}`
**200**
```json
{ "user_id": "uuid", "consent_type": "ai_processing", "granted": true, "version": "2026-06-07", "recorded_at": "..." }
```
**404** when no consent has been recorded.

---

## `DELETE /v1/users/{user_id}`
Purge **all** backend data for the user (consent records + analytics events). The app also wipes
local SwiftData when the user invokes "Delete my data".

**200**
```json
{ "deleted": true, "consent_records_deleted": 1, "analytics_events_deleted": 12 }
```

---

## `POST /v1/analytics/event`
Privacy-respecting analytics. **Event names only — never content.** The server rejects any payload
that includes content-like fields.

**Request**
```json
{ "user_id": "uuid", "name": "task_started | focus_session_started | routine_attempted | app_opened | plan_organized | coach_message_sent", "ts": "2026-06-07T12:00:00Z" }
```

**200**
```json
{ "ok": true }
```

---

## Error shape
All errors use:
```json
{ "detail": "human-readable message" }
```
with the appropriate HTTP status (`400` validation, `404` not found, `429` rate-limited upstream,
`503` AI unavailable).
