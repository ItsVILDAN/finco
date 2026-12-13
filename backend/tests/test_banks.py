async def test_banks_lists_mbank_with_absolute_logo_url(client):
    r = await client.get("/api/v1/banks")
    assert r.status_code == 200
    banks = r.json()
    assert [b["id"] for b in banks] == ["mbank"]
    mbank = banks[0]
    assert mbank["formats"] == ["xls", "xlsx", "pdf"]
    assert mbank["logo_url"].startswith("http")
    assert mbank["logo_url"].endswith("/static/banks/mbank.png")


async def test_bank_logo_is_served_as_png(client):
    r = await client.get("/static/banks/mbank.png")
    assert r.status_code == 200
    assert r.headers["content-type"] == "image/png"
    assert r.content[:8] == b"\x89PNG\r\n\x1a\n"
