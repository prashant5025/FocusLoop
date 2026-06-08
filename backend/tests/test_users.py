def test_delete_user_purges_everything(client):
    uid = "delete-me"
    client.post("/v1/consent", json={"user_id": uid, "granted": True, "version": "v1"})
    client.post("/v1/analytics/event", json={"user_id": uid, "name": "app_opened"})
    client.post("/v1/analytics/event", json={"user_id": uid, "name": "task_started"})

    r = client.delete(f"/v1/users/{uid}")
    assert r.status_code == 200
    body = r.json()
    assert body["deleted"] is True
    assert body["consent_records_deleted"] == 1
    assert body["analytics_events_deleted"] == 2

    # consent is gone afterwards
    assert client.get(f"/v1/consent/{uid}").status_code == 404
