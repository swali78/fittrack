import os
from typing import AsyncGenerator

import httpx
import pytest
import pytest_asyncio


def _reset_settings_caches() -> None:
    """Clear the lru_caches so the app rebuilds against the test DB URL."""
    from app.config import get_settings
    from app.database import get_engine, get_sessionmaker

    get_settings.cache_clear()
    get_engine.cache_clear()
    get_sessionmaker.cache_clear()


@pytest_asyncio.fixture
async def db_app():
    """Point the app at TEST_DATABASE_URL and create the schema.

    Skips (loudly) when TEST_DATABASE_URL is unset so DB-dependent tests
    never silently pass and never touch a real database.
    """
    test_db_url = os.environ.get("TEST_DATABASE_URL")
    if not test_db_url:
        pytest.skip(
            "TEST_DATABASE_URL not set; skipping DB-backed integration tests"
        )

    original = os.environ.get("DATABASE_URL")
    os.environ["DATABASE_URL"] = test_db_url
    _reset_settings_caches()

    # Import after caches are reset so models register on Base.metadata.
    from sqlalchemy import text

    from app.database import Base, get_engine
    from app.main import app
    import app.models.user  # noqa: F401  ensure User table is registered
    import app.models.workout  # noqa: F401  ensure Workout table is registered
    import app.models.segment  # noqa: F401  ensure Segment tables are registered

    engine = get_engine()
    async with engine.begin() as conn:
        # PostGIS geometry columns require the postgis extension.
        await conn.execute(text("CREATE EXTENSION IF NOT EXISTS postgis;"))
        await conn.run_sync(Base.metadata.create_all)

    # Stub Clerk JWT verification so tests exercise the full auth/provision path
    # without a live Clerk instance. A test "token" is "fake.<clerk_id>.<name>".
    import app.security as security

    original_verify = security.verify_clerk_token

    def _fake_verify(token: str):
        parts = token.split(".")
        if len(parts) < 2 or parts[0] != "fake":
            import jwt as _jwt
            raise _jwt.InvalidTokenError("bad test token")
        clerk_id = parts[1]
        name = parts[2] if len(parts) > 2 else None
        claims = {"sub": clerk_id}
        if name:
            claims["name"] = name
        return claims

    security.verify_clerk_token = _fake_verify

    try:
        yield app
    finally:
        security.verify_clerk_token = original_verify
        async with engine.begin() as conn:
            await conn.run_sync(Base.metadata.drop_all)
        await engine.dispose()
        if original is None:
            os.environ.pop("DATABASE_URL", None)
        else:
            os.environ["DATABASE_URL"] = original
        _reset_settings_caches()


@pytest_asyncio.fixture
async def client(db_app) -> AsyncGenerator[httpx.AsyncClient, None]:
    transport = httpx.ASGITransport(app=db_app)
    async with httpx.AsyncClient(
        transport=transport, base_url="http://test"
    ) as ac:
        yield ac
