def test_breakdown_shape(client):
    r = client.post(
        "/v1/ai/breakdown",
        json={
            "user_id": "u1",
            "brain_dump": "clean the kitchen, reply to landlord email, book dentist",
            "energy_hint": "low",
        },
    )
    assert r.status_code == 200
    body = r.json()
    assert body["flagged"] is False
    bd = body["breakdown"]
    assert bd["next_tiny_action"]
    assert 1 <= len(bd["steps"]) <= 8
    assert bd["suggested_focus_minutes"] in (5, 10, 15, 25)
    for step in bd["steps"]:
        assert step["energy_level"] in ("low", "medium", "high")
        assert step["context"] in ("home", "work", "school", "errand", "digital", "other")


def test_breakdown_validation(client):
    r = client.post("/v1/ai/breakdown", json={"user_id": "u1", "brain_dump": ""})
    assert r.status_code == 422


def test_breakdown_crisis(client):
    r = client.post(
        "/v1/ai/breakdown",
        json={"user_id": "u1", "brain_dump": "I want to kill myself, nothing matters"},
    )
    assert r.status_code == 200
    body = r.json()
    assert body["flagged"] is True
    assert "988" in body["safety_message"]
    # still returns a valid, gentle breakdown
    assert body["breakdown"]["steps"]


def test_organize_shape(client):
    r = client.post(
        "/v1/ai/organize",
        json={
            "user_id": "u1",
            "brain_dump": "buy milk; schedule dentist tomorrow; maybe learn guitar someday",
        },
    )
    assert r.status_code == 200
    groups = r.json()["groups"]
    for key in ("do_now", "schedule", "later", "maybe_delete"):
        assert key in groups
    total = sum(len(groups[k]) for k in groups)
    assert total >= 1


def test_coach_reply(client):
    r = client.post(
        "/v1/ai/coach",
        json={"user_id": "u1", "messages": [{"role": "user", "content": "I can't get started"}]},
    )
    assert r.status_code == 200
    body = r.json()
    assert body["flagged"] is False
    assert body["crisis"] is False
    assert body["reply"]


def test_coach_crisis(client):
    r = client.post(
        "/v1/ai/coach",
        json={"user_id": "u1", "messages": [{"role": "user", "content": "I want to die"}]},
    )
    assert r.status_code == 200
    body = r.json()
    assert body["crisis"] is True
    assert body["flagged"] is True
    assert "988" in body["reply"]


def test_coach_output_crisis_returns_resources(client, monkeypatch):
    # Force the model's OWN reply to contain crisis content; output moderation must
    # surface resources (988), not a generic refusal. (Regression for the post-moderation fix.)
    from app.services import ai_service

    monkeypatch.setattr(ai_service, "_mock_coach_reply", lambda req: "honestly I want to die")
    r = client.post(
        "/v1/ai/coach",
        json={"user_id": "u1", "messages": [{"role": "user", "content": "hi there"}]},
    )
    assert r.status_code == 200
    body = r.json()
    assert body["flagged"] is True
    assert body["crisis"] is True
    assert "988" in body["reply"]


def test_organize_output_is_moderated(client, monkeypatch):
    # Force crisis content into the organized output; it must be flagged with resources.
    from app.services import ai_service
    from app.schemas.ai import OrganizeGroups, OrganizeItem

    def fake_organize(req):
        return OrganizeGroups(do_now=[OrganizeItem(title="I want to kill myself")])

    monkeypatch.setattr(ai_service, "_mock_organize", fake_organize)
    r = client.post("/v1/ai/organize", json={"user_id": "u1", "brain_dump": "buy milk"})
    assert r.status_code == 200
    body = r.json()
    assert body["flagged"] is True
    assert "988" in body["safety_message"]


def test_reflection(client):
    r = client.post(
        "/v1/ai/reflection",
        json={"user_id": "u1", "period": "this week", "focus_sessions": 5,
              "total_focus_minutes": 60, "tasks_started": 3, "best_focus_time": "Mornings",
              "distractions": 2, "completion_rate": 80, "days_active": 4},
    )
    assert r.status_code == 200
    body = r.json()
    assert body["reflection"]
    assert body["flagged"] is False


def test_reflection_quiet_week(client):
    # All-zero stats (defaults) still returns a warm, valid reflection.
    r = client.post("/v1/ai/reflection", json={"user_id": "u1"})
    assert r.status_code == 200
    assert r.json()["reflection"]
