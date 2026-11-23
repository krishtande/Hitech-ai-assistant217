import time
import uuid
from typing import Optional
import jwt
from fastapi import Header, HTTPException, status
from backend.config import get_settings


def create_device_token(device_id: Optional[str] = None) -> tuple[str, str, int]:
    """
    Issues a short-lived cryptographically signed token for anonymous device authentication.
    Returns (token, device_id, expires_in_minutes).
    
    Upgrade Path to Production Auth:
    -------------------------------
    This anonymous device registration pattern binds rate limits and state to a stable hardware
    or generated device UUID. In a multi-tenant cloud environment, this endpoint can be upgraded
    to OAuth 2.0 PKCE / OIDC (e.g., Supabase Auth, Firebase Auth, or Auth0) by replacing the
    token generation logic with an authenticated user profile check while maintaining the same
    downstream `verify_device_token` dependency signature.
    """
    settings = get_settings()
    assigned_device_id = device_id.strip() if (device_id and device_id.strip()) else f"dev_{uuid.uuid4().hex[:16]}"
    
    expires_in_minutes = settings.DEVICE_TOKEN_EXPIRY_MINUTES
    now = int(time.time())
    expiry = now + (expires_in_minutes * 60)

    payload = {
        "sub": assigned_device_id,
        "iat": now,
        "exp": expiry,
        "iss": "hitech-sovereign-proxy",
    }

    token = jwt.encode(payload, settings.JWT_SECRET, algorithm="HS256")
    return token, assigned_device_id, expires_in_minutes


def verify_device_token(authorization: Optional[str] = Header(None)) -> str:
    """
    FastAPI dependency validating the Authorization: Bearer <token> header.
    Returns the verified device identifier.
    """
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing or invalid Authorization header. Expected Bearer token.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    token = authorization.split(" ", 1)[1].strip()
    settings = get_settings()

    try:
        payload = jwt.decode(
            token,
            settings.JWT_SECRET,
            algorithms=["HS256"],
            issuer="hitech-sovereign-proxy",
        )
        device_id = payload.get("sub")
        if not device_id:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Malformed token: missing subject",
            )
        return device_id
    except jwt.ExpiredSignatureError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Device token expired. Please refresh token via /v1/auth/register.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    except jwt.PyJWTError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid signature or corrupted token.",
            headers={"WWW-Authenticate": "Bearer"},
        )
