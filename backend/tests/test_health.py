def test_health(client):
    r = client.get("/v1/health")
    assert r.status_code == 200
    body = r.json()
    assert body["status"] == "ok"
    # tests force mock mode
    assert body["ai_configured"] is False
