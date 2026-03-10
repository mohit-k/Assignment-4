"""Authentication helpers — JWT creation and verification."""

import os
import time
from typing import Optional

import jwt as pyjwt

JWT_SECRET = os.getenv("JWT_SECRET", "change-me-in-production")
JWT_ALGORITHM = "HS256"
JWT_EXPIRY_SECONDS = int(os.getenv("JWT_EXPIRY_SECONDS", "1800"))  # 30 min


def create_token(username: str) -> str:
    """Create a signed JWT for the given username."""
    now = int(time.time())
    payload = {
        "sub": username,
        "iss": "user-service",
        "iat": now,
        "exp": now + JWT_EXPIRY_SECONDS,
    }
    return pyjwt.encode(payload, JWT_SECRET, algorithm=JWT_ALGORITHM)


def verify_token(token: str) -> Optional[dict]:
    """Verify and decode a JWT. Returns payload dict or None on failure."""
    try:
        payload = pyjwt.decode(
            token,
            JWT_SECRET,
            algorithms=[JWT_ALGORITHM],
            options={"require": ["sub", "iat", "exp"]},
        )
        return payload
    except pyjwt.InvalidTokenError:
        return None
