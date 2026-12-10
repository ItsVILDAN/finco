from httpx import AsyncClient

from tests.conftest import bearer, register_and_login


async def test_register_login_me(client: AsyncClient) -> None:
    r = await client.post(
        "/api/v1/auth/register", json={"email": "A@Example.com", "password": "password123"}
    )
    assert r.status_code == 201
    body = r.json()
    assert body["email"] == "a@example.com" and set(body) == {"id", "email"}

    dup = await client.post(
        "/api/v1/auth/register", json={"email": "a@example.com", "password": "password123"}
    )
    assert dup.status_code == 409

    bad = await client.post(
        "/api/v1/auth/login", json={"email": "a@example.com", "password": "wrong-password"}
    )
    assert bad.status_code == 401 and "detail" in bad.json()

    r = await client.post(
        "/api/v1/auth/login", json={"email": "a@example.com", "password": "password123"}
    )
    tokens = r.json()
    assert tokens["token_type"] == "bearer" and tokens["expires_in"] == 900
    me = await client.get("/api/v1/auth/me", headers=bearer(tokens))
    assert me.status_code == 200 and me.json() == body


async def test_short_password_rejected(client: AsyncClient) -> None:
    r = await client.post(
        "/api/v1/auth/register", json={"email": "b@example.com", "password": "short"}
    )
    assert r.status_code == 422


async def test_protected_endpoints_require_token(client: AsyncClient) -> None:
    assert (await client.get("/api/v1/auth/me")).status_code == 401
    assert (await client.get("/api/v1/transactions")).status_code == 401
    bad = {"Authorization": "Bearer not-a-jwt"}
    assert (await client.get("/api/v1/transactions", headers=bad)).status_code == 401


async def test_refresh_rotation_and_logout(client: AsyncClient) -> None:
    tokens = await register_and_login(client)

    r = await client.post("/api/v1/auth/refresh", json={"refresh_token": tokens["refresh_token"]})
    assert r.status_code == 200
    rotated = r.json()
    assert rotated["refresh_token"] != tokens["refresh_token"]

    # The old refresh token is invalidated by rotation.
    reuse = await client.post(
        "/api/v1/auth/refresh", json={"refresh_token": tokens["refresh_token"]}
    )
    assert reuse.status_code == 401

    out = await client.post(
        "/api/v1/auth/logout",
        json={"refresh_token": rotated["refresh_token"]},
        headers=bearer(rotated),
    )
    assert out.status_code == 204
    after = await client.post(
        "/api/v1/auth/refresh", json={"refresh_token": rotated["refresh_token"]}
    )
    assert after.status_code == 401
