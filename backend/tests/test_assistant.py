from httpx import AsyncClient

from app.main import app
from app.services.ai_client import get_ai_client
from tests.conftest import FakeAIClient
from tests.test_transactions import make_tx

BODY = {"from": "2026-11-01", "to": "2026-12-31"}


async def seed(client: AsyncClient, headers: dict) -> None:
    txs = [
        make_tx(
            type="income",
            amount_minor=8_500_000,
            category_name="Salary",
            description="ACME payroll",
            date="2026-11-01T10:00:00",
        ),
        make_tx(
            amount_minor=250_000,
            category_name="Food",
            description="Secret shop",
            date="2026-11-03T10:00:00",
        ),
        make_tx(
            amount_minor=400_000,
            category_name="Food",
            description="Secret shop 2",
            date="2026-12-03T10:00:00",
        ),
    ]
    r = await client.post("/api/v1/transactions/sync", json={"transactions": txs}, headers=headers)
    assert len(r.json()["synced_ids"]) == 3


async def test_assistant_returns_503_when_not_configured(
    client: AsyncClient, auth_headers: dict
) -> None:
    app.dependency_overrides[get_ai_client] = lambda: None
    r = await client.post("/api/v1/assistant/analyze", json=BODY, headers=auth_headers)
    assert r.status_code == 503
    assert r.json() == {"detail": "AI assistant is not configured"}


async def test_assistant_caches_and_sends_only_aggregates(
    client: AsyncClient, auth_headers: dict, fake_ai: FakeAIClient
) -> None:
    await seed(client, auth_headers)

    r1 = await client.post("/api/v1/assistant/analyze", json=BODY, headers=auth_headers)
    assert r1.status_code == 200
    assert r1.json()["cached"] is False and "not financial advice" in r1.json()["summary"]
    _, prompt = fake_ai.calls[0]
    assert "Secret shop" not in prompt and "ACME" not in prompt  # no descriptions sent
    assert "Food" in prompt and "2026-12" in prompt

    r2 = await client.post("/api/v1/assistant/analyze", json=BODY, headers=auth_headers)
    assert r2.json()["cached"] is True
    assert r2.json()["summary"] == r1.json()["summary"]
    assert len(fake_ai.calls) == 1

    # A different question or force_refresh triggers a new generation.
    r3 = await client.post(
        "/api/v1/assistant/analyze",
        json={**BODY, "question": "Where can I save?"},
        headers=auth_headers,
    )
    assert r3.json()["cached"] is False and len(fake_ai.calls) == 2
    r4 = await client.post(
        "/api/v1/assistant/analyze", json={**BODY, "force_refresh": True}, headers=auth_headers
    )
    assert r4.json()["cached"] is False and len(fake_ai.calls) == 3

    # New data changes the data hash -> cache miss.
    await client.post(
        "/api/v1/transactions/sync",
        json={"transactions": [make_tx(date="2026-12-20T10:00:00")]},
        headers=auth_headers,
    )
    r5 = await client.post("/api/v1/assistant/analyze", json=BODY, headers=auth_headers)
    assert r5.json()["cached"] is False and len(fake_ai.calls) == 4


async def test_assistant_rejects_inverted_range(client: AsyncClient, auth_headers: dict) -> None:
    r = await client.post(
        "/api/v1/assistant/analyze",
        json={"from": "2026-12-31", "to": "2026-11-01"},
        headers=auth_headers,
    )
    assert r.status_code == 422
