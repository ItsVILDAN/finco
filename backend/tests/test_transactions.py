import uuid

from httpx import AsyncClient

from tests.conftest import bearer, register_and_login


def make_tx(**overrides: object) -> dict[str, object]:
    tx: dict[str, object] = {
        "id": str(uuid.uuid4()),
        "type": "expense",
        "amount_minor": 12345,
        "currency": "KGS",
        "category_name": "Food",
        "description": "Lunch",
        "date": "2026-11-03T14:22:00",
        "source": "manual",
        "external_id": None,
        "fingerprint": None,
        "updated_at": "2026-11-03T14:22:00Z",
    }
    tx.update(overrides)
    return tx


async def test_sync_upsert_last_write_wins(client: AsyncClient, auth_headers: dict) -> None:
    tx = make_tx()
    r = await client.post(
        "/api/v1/transactions/sync", json={"transactions": [tx]}, headers=auth_headers
    )
    assert r.status_code == 200
    assert r.json()["synced_ids"] == [tx["id"]]

    # Newer version wins.
    newer = {
        **tx,
        "amount_minor": 20000,
        "category_name": "transport",
        "updated_at": "2026-11-04T10:00:00Z",
    }
    await client.post(
        "/api/v1/transactions/sync", json={"transactions": [newer]}, headers=auth_headers
    )
    # Older version is ignored (but acknowledged).
    older = {**tx, "amount_minor": 1, "updated_at": "2026-11-01T00:00:00Z"}
    r = await client.post(
        "/api/v1/transactions/sync", json={"transactions": [older]}, headers=auth_headers
    )
    assert r.json()["synced_ids"] == [tx["id"]]

    r = await client.get("/api/v1/transactions", headers=auth_headers)
    body = r.json()
    assert "server_time" in body
    [stored] = body["transactions"]
    assert stored["amount_minor"] == 20000
    assert stored["category_name"] == "Transport"  # matched case-insensitively to default
    assert stored["date"] == "2026-11-03T14:22:00"
    assert stored["updated_at"] == "2026-11-04T10:00:00Z"
    assert set(stored) == set(tx)


async def test_unknown_category_created_and_updated_since(
    client: AsyncClient, auth_headers: dict
) -> None:
    a = make_tx(category_name="Pets", updated_at="2026-11-01T00:00:00Z")
    b = make_tx(category_name=None, updated_at="2026-11-10T00:00:00Z")
    await client.post(
        "/api/v1/transactions/sync", json={"transactions": [a, b]}, headers=auth_headers
    )
    r = await client.get(
        "/api/v1/transactions",
        params={"updated_since": "2026-11-05T00:00:00Z"},
        headers=auth_headers,
    )
    txs = r.json()["transactions"]
    assert [t["id"] for t in txs] == [b["id"]] and txs[0]["category_name"] is None
    r = await client.get("/api/v1/transactions", headers=auth_headers)
    names = {t["id"]: t["category_name"] for t in r.json()["transactions"]}
    assert names[a["id"]] == "Pets"


async def test_delete_transaction(client: AsyncClient, auth_headers: dict) -> None:
    tx = make_tx()
    await client.post(
        "/api/v1/transactions/sync", json={"transactions": [tx]}, headers=auth_headers
    )
    r = await client.delete(f"/api/v1/transactions/{tx['id']}", headers=auth_headers)
    assert r.status_code == 204
    r = await client.get("/api/v1/transactions", headers=auth_headers)
    assert r.json()["transactions"] == []


async def test_user_isolation(client: AsyncClient) -> None:
    alice = bearer(await register_and_login(client, "alice@example.com"))
    bob = bearer(await register_and_login(client, "bob@example.com"))
    tx = make_tx()
    await client.post("/api/v1/transactions/sync", json={"transactions": [tx]}, headers=alice)

    assert (await client.get("/api/v1/transactions", headers=bob)).json()["transactions"] == []
    # Bob can neither overwrite nor delete Alice's transaction.
    hijack = {**tx, "amount_minor": 1, "updated_at": "2030-01-01T00:00:00Z"}
    r = await client.post("/api/v1/transactions/sync", json={"transactions": [hijack]}, headers=bob)
    assert r.json()["synced_ids"] == []
    await client.delete(f"/api/v1/transactions/{tx['id']}", headers=bob)

    [stored] = (await client.get("/api/v1/transactions", headers=alice)).json()["transactions"]
    assert stored["amount_minor"] == tx["amount_minor"]
    assert (await client.get("/api/v1/imports", headers=bob)).json() == {"batches": []}
