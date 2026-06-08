def test_record_and_fetch_consent(client):
    uid = "consent-user-1"
    r = client.post(
        "/v1/consent",
        json={"user_id": uid, "consent_type": "ai_processing", "granted": True,
              "version": "2026-06-07"},
    )
    assert r.status_code == 200
    assert r.json()["ok"] is True

    r2 = client.get(f"/v1/consent/{uid}")
    assert r2.status_code == 200
    body = r2.json()
    assert body["granted"] is True
    assert body["version"] == "2026-06-07"


def test_latest_consent_wins(client):
    uid = "consent-user-2"
    client.post("/v1/consent", json={"user_id": uid, "granted": True, "version": "v1"})
    client.post("/v1/consent", json={"user_id": uid, "granted": False, "version": "v2"})
    body = client.get(f"/v1/consent/{uid}").json()
    assert body["granted"] is False
    assert body["version"] == "v2"


def test_consent_not_found(client):
    r = client.get("/v1/consent/nobody")
    assert r.status_code == 404
