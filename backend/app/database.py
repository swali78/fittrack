from functools import lru_cache
from typing import AsyncGenerator

from sqlalchemy.ext.asyncio import (
    AsyncEngine,
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)
from sqlalchemy.orm import DeclarativeBase

from app.config import get_settings


class Base(DeclarativeBase):
    """Declarative base for all ORM models."""


@lru_cache
def get_engine() -> AsyncEngine:
    """Build (and cache) the async engine lazily.

    Created on first use rather than at import time so DB-free tests can
    override the database URL and clear this cache before the engine is built.
    """
    return create_async_engine(
        get_settings().database_url, pool_pre_ping=True, echo=False
    )


@lru_cache
def get_sessionmaker() -> async_sessionmaker[AsyncSession]:
    """Build (and cache) the async sessionmaker lazily."""
    return async_sessionmaker(
        bind=get_engine(), class_=AsyncSession, expire_on_commit=False
    )


async def get_session() -> AsyncGenerator[AsyncSession, None]:
    """FastAPI dependency that yields an async database session."""
    session_maker = get_sessionmaker()
    async with session_maker() as session:
        yield session
