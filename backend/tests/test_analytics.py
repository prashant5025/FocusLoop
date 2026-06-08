def test_valid_event(client):
    r = client.post(
        "/v1/analytics/event", json={"user_id": "a1", "name": "focus_session_started"}
    )
    assert r.status_code == 200
    assert r.json()["ok"] is True


def test_rejects_unknown_event_name(client):
    r = client.post("/v1/analytics/event", json={"user_id": "a1", "name": "read_journal_entry"})
    assert r.status_code == 422


def test_rejects_content_payload(client):
    # Extra fields are forbidden so no content can ride along with an event.
    r = client.post(
        "/v1/analytics/event",
        json={"user_id": "a1", "name": "task_started", "task_title": "my private task"},
    )
    assert r.status_code == 422
