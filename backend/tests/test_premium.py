def _breakdown(client, uid, premium=False):
    return client.post(
        "/v1/ai/breakdown",
        json={"user_id": uid, "brain_dump": "clean kitchen", "is_premium": premium},
    )


def test_free_tier_breakdown_limit(client):
    uid = "free-user-1"
    # Default free limit is 5/day (breakdown + organize share the counter).
    for _ in range(5):
        assert _breakdown(client, uid).status_code == 200
    r = _breakdown(client, uid)
    assert r.status_code == 429
    assert "Plus" in r.json()["detail"]


def test_breakdown_and_organize_share_counter(client):
    uid = "free-user-2"
    for _ in range(3):
        assert _breakdown(client, uid).status_code == 200
    for _ in range(2):
        assert client.post(
            "/v1/ai/organize", json={"user_id": uid, "brain_dump": "a; b; c"}
        ).status_code == 200
    # 6th overall call is over the limit
    assert _breakdown(client, uid).status_code == 429


def test_premium_bypasses_limit(client):
    uid = "premium-user-1"
    for _ in range(12):
        assert _breakdown(client, uid, premium=True).status_code == 200


def test_coach_is_not_rate_limited(client):
    uid = "free-user-3"
    # Exhaust the productivity-AI limit first.
    for _ in range(5):
        _breakdown(client, uid)
    assert _breakdown(client, uid).status_code == 429
    # Coach must still respond — support is never paywalled.
    for _ in range(8):
        r = client.post(
            "/v1/ai/coach",
            json={"user_id": uid, "messages": [{"role": "user", "content": "help me start"}]},
        )
        assert r.status_code == 200
