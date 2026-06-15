"""Clerk-based authentication.

Verifies the Clerk session JWT (RS256) against Clerk's JWKS, checks issuer and
authorized parties, then maps the Clerk user id (`sub`) to a local User row,
auto-provisioning one on first sight. Clerk owns all credentials/sessions.
"""
from functools import lru_cache
from typing import Any, Dict, Optional

import jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from jwt import PyJWKClient
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import get_settings
from app.database import get_session
from app.models.user import User

bearer_scheme = HTTPBearer(auto_error=False)


@lru_cache
def _jwks_client() -> PyJWKClient:
    """Cached JWKS client. Caches signing keys so we don't refetch per request."""
    return PyJWKClient(get_settings().clerk_jwks_url)


def verify_clerk_token(token: str) -> Dict[str, Any]:
    """Verify a Clerk session JWT and return its claims.

    Raises jwt exceptions on any failure (caller maps to 401).
    """
    settings = get_settings()
    signing_key = _jwks_client().get_signing_key_from_jwt(token).key
    claims = jwt.decode(
        token,
        signing_key,
        algorithms=["RS256"],
        issuer=settings.clerk_issuer or None,
        # Clerk session tokens have no `aud`; identity is the `azp` claim.
        options={"verify_aud": False},
    )
    parties = settings.authorized_parties_list
    if parties:
        azp = claims.get("azp")
        if azp is not None and azp not in parties:
            raise jwt.InvalidTokenError("Unrecognized authorized party (azp)")
    return claims


async def _provision_user(claims: Dict[str, Any], session: AsyncSession) -> User:
    clerk_user_id = claims.get("sub")
    if not clerk_user_id:
        raise jwt.InvalidTokenError("Token missing subject")

    result = await session.execute(
        select(User).where(User.clerk_user_id == clerk_user_id)
    )
    user = result.scalar_one_or_none()
    if user is not None:
        return user

    # First time we've seen this Clerk user — create a local record. Display
    # name / email come from custom JWT-template claims when present, else a
    # default the client can update via PATCH /users/me.
    user = User(
        clerk_user_id=clerk_user_id,
        email=claims.get("email"),
        display_name=claims.get("name") or claims.get("display_name") or "Athlete",
    )
    session.add(user)
    await session.commit()
    await session.refresh(user)
    return user


async def get_current_user(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(bearer_scheme),
    session: AsyncSession = Depends(get_session),
) -> User:
    unauthorized = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Could not validate credentials",
        headers={"WWW-Authenticate": "Bearer"},
    )
    if credentials is None or not credentials.credentials:
        raise unauthorized
    try:
        claims = verify_clerk_token(credentials.credentials)
    except jwt.PyJWTError:
        raise unauthorized
    return await _provision_user(claims, session)
