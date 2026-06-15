"""Provision the FitTrack schema against DATABASE_URL.

Stop-gap until alembic migrations exist. Enables the PostGIS extension and
creates all tables via SQLAlchemy metadata. Safe to re-run (create_all is
idempotent; CREATE EXTENSION uses IF NOT EXISTS).

Usage:
    cd backend && .venv/bin/python -m scripts.init_db
"""
import asyncio

from sqlalchemy import text

from app.database import Base, get_engine

# Import all models so they register on Base.metadata before create_all.
import app.models.user  # noqa: F401
import app.models.workout  # noqa: F401
import app.models.segment  # noqa: F401


async def main() -> None:
    engine = get_engine()
    async with engine.begin() as conn:
        await conn.execute(text("CREATE EXTENSION IF NOT EXISTS postgis;"))
        await conn.run_sync(Base.metadata.create_all)
    await engine.dispose()
    print("FitTrack schema provisioned (PostGIS enabled, tables created).")


if __name__ == "__main__":
    asyncio.run(main())
