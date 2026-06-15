import uuid

import pytest

REGISTER_PAYLOAD = {
    "email": "runner@example.com",
    "password": "supersecret",
    "display_name": "Runner",
}


async def test_register_returns_tokens(client):
    resp = await client.post("/auth/register", json=REGISTER_PAYLOAD)
    assert resp.status_code == 201
    body = resp.json()
    assert body["access_token"]
    assert body["refresh_token"]
    assert body["token_type"] == "bearer"


async def test_register_duplicate_email_conflicts(client):
    first = await client.post("/auth/register", json=REGISTER_PAYLOAD)
    assert first.status_code == 201
    second = await client.post("/auth/register", json=REGISTER_PAYLOAD)
    assert second.status_code == 409


async def test_login_succeeds_with_correct_credentials(client):
    await client.post("/auth/register", json=REGISTER_PAYLOAD)
    resp = await client.post(
        "/auth/login",
        json={
            "email": REGISTER_PAYLOAD["email"],
            "password": REGISTER_PAYLOAD["password"],
        },
    )
    assert resp.status_code == 200
    assert resp.json()["access_token"]


async def test_login_wrong_password_unauthorized(client):
    await client.post("/auth/register", json=REGISTER_PAYLOAD)
    resp = await client.post(
        "/auth/login",
        json={"email": REGISTER_PAYLOAD["email"], "password": "wrongpass"},
    )
    assert resp.status_code == 401


async def test_login_unknown_email_unauthorized(client):
    resp = await client.post(
        "/auth/login",
        json={"email": "nobody@example.com", "password": "whatever"},
    )
    assert resp.status_code == 401


async def test_get_current_user_resolves_valid_token(db_app):
    """Drive get_current_user directly with a freshly issued access token."""
    from app.database import get_sessionmaker
    from app.models.user import User
    from app.security import create_access_token, get_current_user, hash_password

    session_maker = get_sessionmaker()
    user_id = uuid.uuid4()
    async with session_maker() as session:
        session.add(
            User(
                id=user_id,
                email="probe@example.com",
                hashed_password=hash_password("supersecret"),
                display_name="Probe",
            )
        )
        await session.commit()

        token = create_access_token(str(user_id))
        resolved = await get_current_user(token=token, session=session)
        assert resolved.id == user_id


async def test_get_current_user_rejects_bad_token(db_app):
    from fastapi import HTTPException

    from app.database import get_sessionmaker
    from app.security import get_current_user

    session_maker = get_sessionmaker()
    async with session_maker() as session:
        with pytest.raises(HTTPException) as exc:
            await get_current_user(token="not-a-real-token", session=session)
        assert exc.value.status_code == 401


async def test_refresh_returns_new_tokens(client):
    reg = await client.post("/auth/register", json={
        "email": "refresh@example.com", "password": "supersecret", "display_name": "R",
    })
    refresh_token = reg.json()["refresh_token"]
    resp = await client.post("/auth/refresh", json={"refresh_token": refresh_token})
    assert resp.status_code == 200
    body = resp.json()
    assert body["access_token"] and body["refresh_token"]


async def test_refresh_rejects_access_token(client):
    reg = await client.post("/auth/register", json={
        "email": "refresh2@example.com", "password": "supersecret", "display_name": "R",
    })
    access_token = reg.json()["access_token"]
    # An access token must not be usable as a refresh token.
    resp = await client.post("/auth/refresh", json={"refresh_token": access_token})
    assert resp.status_code == 401
