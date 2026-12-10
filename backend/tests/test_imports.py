from datetime import datetime

from httpx import AsyncClient

from tests.conftest import FIXTURES
from tests.fixtures.make_fixtures import ledger_between
from tests.test_transactions import make_tx

XLSX = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"


async def preview(client: AsyncClient, headers: dict, name: str) -> dict:
    content = (FIXTURES / name).read_bytes()
    r = await client.post(
        "/api/v1/imports/preview", files={"file": (name, content, XLSX)}, headers=headers
    )
    assert r.status_code == 200, r.text
    return r.json()


async def confirm(client: AsyncClient, headers: dict, pv: dict, indexes: list[int]) -> dict:
    r = await client.post(
        f"/api/v1/imports/{pv['preview_id']}/confirm",
        json={"accepted_row_indexes": indexes},
        headers=headers,
    )
    assert r.status_code == 200, r.text
    return r.json()


def new_rows(pv: dict) -> list[int]:
    return [row["row_index"] for row in pv["rows"] if row["status"] == "new"]


async def test_overlapping_periods_only_add_new_month(
    client: AsyncClient, auth_headers: dict
) -> None:
    nov_jan = ledger_between(datetime(2026, 11, 1), datetime(2027, 2, 1))
    feb = ledger_between(datetime(2027, 2, 1), datetime(2027, 3, 1))

    first = await preview(client, auth_headers, "mbank_nov_jan.xlsx")
    assert first["bank"] == "mbank"
    assert first["summary"] == {"new": len(nov_jan), "existing": 0, "conflict": 0}
    # The two identical coffees in the same minute get distinct fingerprints.
    assert len({row["fingerprint"] for row in first["rows"]}) == len(nov_jan)
    done = await confirm(client, auth_headers, first, new_rows(first))
    assert len(done["imported"]) == len(nov_jan)
    assert all(t["source"] == "imported" for t in done["imported"])

    second = await preview(client, auth_headers, "mbank_dec_feb.xlsx")
    assert second["summary"] == {"new": len(feb), "existing": 14 - len(feb), "conflict": 0}
    existing = [r for r in second["rows"] if r["status"] == "existing"]
    assert all(r["matched_transaction_id"] for r in existing)
    assert {r["date"][:7] for r in second["rows"] if r["status"] == "new"} == {"2027-02"}

    # Even if the client sends every row, existing ones are never duplicated.
    done = await confirm(client, auth_headers, second, [r["row_index"] for r in second["rows"]])
    assert len(done["imported"]) == len(feb)

    txs = (await client.get("/api/v1/transactions", headers=auth_headers)).json()["transactions"]
    assert len(txs) == len(nov_jan) + len(feb)

    # Re-importing the same file again changes nothing.
    third = await preview(client, auth_headers, "mbank_dec_feb.xlsx")
    assert third["summary"]["new"] == 0

    batches = (await client.get("/api/v1/imports", headers=auth_headers)).json()["batches"]
    assert len(batches) == 2
    assert batches[0]["file_name"] == "mbank_dec_feb.xlsx"
    assert batches[0]["new_count"] == len(feb)
    assert set(batches[0]) == {
        "id",
        "file_name",
        "imported_at",
        "new_count",
        "existing_count",
        "conflict_count",
    }


async def test_conflict_detection_and_external_id(client: AsyncClient, auth_headers: dict) -> None:
    # A manual entry on the same day with the same amount but a different description.
    manual = make_tx(
        amount_minor=235050,
        description="Groceries",
        date="2026-11-03T18:00:00",
        category_name="Food",
    )
    await client.post(
        "/api/v1/transactions/sync", json={"transactions": [manual]}, headers=auth_headers
    )

    pv = await preview(client, auth_headers, "mbank_sample.xlsx")
    assert pv["summary"] == {"new": 4, "existing": 0, "conflict": 1}
    conflict = next(r for r in pv["rows"] if r["status"] == "conflict")
    assert conflict["matched_transaction_id"] == manual["id"]
    assert conflict["external_id"] == "MB-0002-1180"

    # Accept everything including the conflict -> all 5 rows inserted, manual row kept.
    done = await confirm(client, auth_headers, pv, list(range(5)))
    assert len(done["imported"]) == 5
    assert done["summary"] == pv["summary"]

    again = await preview(client, auth_headers, "mbank_sample.xlsx")
    assert again["summary"] == {"new": 0, "existing": 5, "conflict": 0}
    txs = (await client.get("/api/v1/transactions", headers=auth_headers)).json()["transactions"]
    assert len(txs) == 6

    # A preview is single-use.
    r = await client.post(
        f"/api/v1/imports/{pv['preview_id']}/confirm",
        json={"accepted_row_indexes": [0]},
        headers=auth_headers,
    )
    assert r.status_code == 404


async def test_invalid_upload_rejected(client: AsyncClient, auth_headers: dict) -> None:
    r = await client.post(
        "/api/v1/imports/preview",
        files={"file": ("notes.txt", b"hello", "text/plain")},
        headers=auth_headers,
    )
    assert r.status_code == 400 and "detail" in r.json()
