"""Shared test helpers for the Clerk-stubbed auth flow (see conftest._fake_verify)."""


def auth_header(clerk_id: str, name: str = "") -> dict:
    """Build an Authorization header carrying a fake Clerk token for `clerk_id`."""
    token = f"fake.{clerk_id}.{name}" if name else f"fake.{clerk_id}"
    return {"Authorization": f"Bearer {token}"}
