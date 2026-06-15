import uuid
from datetime import datetime, timedelta, timezone

import pytest
from jose import jwt
from jose.exceptions import JWTError

from app.config import get_settings
from app.security import (
    create_access_token,
    create_refresh_token,
    decode_token,
    hash_password,
    verify_password,
)


def test_password_hash_round_trip():
    hashed = hash_password("correct horse battery")
    assert hashed != "correct horse battery"
    assert verify_password("correct horse battery", hashed) is True
    assert verify_password("wrong password", hashed) is False


def test_access_token_carries_sub_and_type():
    subject = str(uuid.uuid4())
    token = create_access_token(subject)
    payload = decode_token(token)
    assert payload["sub"] == subject
    assert payload["type"] == "access"


def test_refresh_token_carries_sub_and_type():
    subject = str(uuid.uuid4())
    token = create_refresh_token(subject)
    payload = decode_token(token)
    assert payload["sub"] == subject
    assert payload["type"] == "refresh"


def test_decode_tampered_token_raises():
    token = create_access_token(str(uuid.uuid4()))
    tampered = token[:-2] + ("aa" if not token.endswith("aa") else "bb")
    with pytest.raises(JWTError):
        decode_token(tampered)


def test_decode_expired_token_raises():
    settings = get_settings()
    past = datetime.now(timezone.utc) - timedelta(minutes=5)
    expired = jwt.encode(
        {"sub": "someone", "type": "access", "exp": past},
        settings.jwt_secret,
        algorithm=settings.jwt_algorithm,
    )
    with pytest.raises(JWTError):
        decode_token(expired)
