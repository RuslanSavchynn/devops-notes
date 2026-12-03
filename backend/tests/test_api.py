"""Integration tests: they need a real Postgres (DATABASE_URL), same as in CI."""

import pytest
from fastapi.testclient import TestClient

from app.main import app, connect


@pytest.fixture()
def client():
    with TestClient(app) as c:
        with connect() as conn:
            conn.execute("TRUNCATE notes RESTART IDENTITY")
        yield c


def test_health(client):
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json()["db"] == "ok"


def test_crud_flow(client):
    r = client.post("/notes", json={"title": "Buy milk"})
    assert r.status_code == 201
    note = r.json()
    assert note["title"] == "Buy milk" and note["done"] is False

    assert [n["id"] for n in client.get("/notes").json()] == [note["id"]]

    r = client.put(f"/notes/{note['id']}", json={"title": "Buy milk", "done": True})
    assert r.status_code == 200 and r.json()["done"] is True

    assert client.delete(f"/notes/{note['id']}").status_code == 204
    assert client.get("/notes").json() == []


def test_validation_and_404(client):
    assert client.post("/notes", json={"title": ""}).status_code == 422
    assert client.put("/notes/999", json={"title": "x"}).status_code == 404
    assert client.delete("/notes/999").status_code == 404
