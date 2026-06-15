"""Pure unit tests for Clerk JWT verification (always run, no DB).

Generates an RSA keypair, signs Clerk-shaped tokens, and stubs the JWKS client
so the real verification logic in app.security is exercised end to end.
"""
import datetime

import jwt
import pytest
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import rsa

import app.security as security
from app.config import get_settings

ISSUER = "https://test-app.clerk.accounts.dev"


@pytest.fixture
def rsa_keys():
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    private_pem = key.private_bytes(
        serialization.Encoding.PEM,
        serialization.PrivateFormat.PKCS8,
        serialization.NoEncryption(),
    )
    return private_pem, key.public_key()


@pytest.fixture
def configured(monkeypatch, rsa_keys):
    _, public_key = rsa_keys
    monkeypatch.setenv("CLERK_ISSUER", ISSUER)
    monkeypatch.setenv("CLERK_AUTHORIZED_PARTIES", "fittrack-ios")
    get_settings.cache_clear()

    class _FakeKey:
        key = public_key

    class _FakeClient:
        def get_signing_key_from_jwt(self, token):
            return _FakeKey()

    monkeypatch.setattr(security, "_jwks_client", lambda: _FakeClient())
    yield
    get_settings.cache_clear()


def _make_token(private_pem, **overrides):
    now = datetime.datetime.now(tz=datetime.timezone.utc)
    claims = {
        "sub": "user_123",
        "iss": ISSUER,
        "azp": "fittrack-ios",
        "exp": now + datetime.timedelta(minutes=5),
        "nbf": now - datetime.timedelta(seconds=5),
    }
    claims.update(overrides)
    return jwt.encode(claims, private_pem, algorithm="RS256")


def test_valid_token_returns_claims(configured, rsa_keys):
    private_pem, _ = rsa_keys
    claims = security.verify_clerk_token(_make_token(private_pem))
    assert claims["sub"] == "user_123"


def test_expired_token_rejected(configured, rsa_keys):
    private_pem, _ = rsa_keys
    past = datetime.datetime.now(tz=datetime.timezone.utc) - datetime.timedelta(minutes=10)
    token = _make_token(private_pem, exp=past)
    with pytest.raises(jwt.PyJWTError):
        security.verify_clerk_token(token)


def test_wrong_issuer_rejected(configured, rsa_keys):
    private_pem, _ = rsa_keys
    token = _make_token(private_pem, iss="https://evil.example.com")
    with pytest.raises(jwt.PyJWTError):
        security.verify_clerk_token(token)


def test_unrecognized_azp_rejected(configured, rsa_keys):
    private_pem, _ = rsa_keys
    token = _make_token(private_pem, azp="some-other-app")
    with pytest.raises(jwt.PyJWTError):
        security.verify_clerk_token(token)
