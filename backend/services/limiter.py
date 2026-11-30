import asyncio
import time
from collections import defaultdict
from typing import Dict, List

from fastapi import HTTPException, Request, status
from fastapi.responses import JSONResponse
from slowapi import Limiter
from slowapi.errors import RateLimitExceeded
from slowapi.util import get_remote_address

from backend.config import get_settings


def get_client_ip(request: Request) -> str:
    """Extracts client IP cleanly behind Render/reverse proxies without trusting blank headers."""
    forwarded = request.headers.get("x-forwarded-for", "")
    if forwarded:
        first_ip = forwarded.split(",", 1)[0].strip()
        if first_ip:
            return first_ip
    real_ip = request.headers.get("x-real-ip", "").strip()
    if real_ip:
        return real_ip
    return get_remote_address(request) or "127.0.0.1"


def ai_rate_limit() -> str:
    """Per-IP limit string for AI chat/title/transcription endpoints."""
    return f"{get_settings().effective_ai_rate_limit}/minute"


def image_rate_limit() -> str:
    """Stricter per-IP limit string for Image Studio generation/edit endpoints."""
    return f"{get_settings().effective_image_rate_limit}/minute"


def auth_rate_limit() -> str:
    """Per-IP limit string for device registration and key updates."""
    return f"{get_settings().effective_auth_rate_limit}/minute"


limiter = Limiter(key_func=get_client_ip, headers_enabled=False)


async def rate_limit_exceeded_handler(request: Request, exc: RateLimitExceeded) -> JSONResponse:
    """Returns a clean HTTP 429 JSON error with Retry-After when SlowAPI limit triggers."""
    return JSONResponse(
        status_code=status.HTTP_429_TOO_MANY_REQUESTS,
        content={
            "detail": f"Rate limit exceeded ({exc.detail}). Please slow down and try again shortly.",
        },
        headers={"Retry-After": "60"},
    )


class DeviceRateLimiter:
    """
    In-memory sliding window rate limiter per device ID.
    Protects free-tier upstream quotas and prevents client denial of service.
    """

    def __init__(self, requests_per_minute: int = 15):
        self.requests_per_minute = requests_per_minute
        self._history: Dict[str, List[float]] = defaultdict(list)
        self._lock = asyncio.Lock()

    async def check(self, device_id: str) -> None:
        """
        Validates whether the given device is within its allocated RPM window.
        Raises HTTP 429 if the request threshold is exceeded.
        """
        now = time.time()
        window_start = now - 60.0

        async with self._lock:
            timestamps = self._history[device_id]
            valid_timestamps = [t for t in timestamps if t > window_start]

            if len(valid_timestamps) >= self.requests_per_minute:
                retry_after = int(valid_timestamps[0] - window_start) + 1
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail="HiTech rate limit reached. Please wait before issuing additional requests.",
                    headers={"Retry-After": str(max(1, retry_after))},
                )

            valid_timestamps.append(now)
            self._history[device_id] = valid_timestamps


class FreeTierRequestQueue:
    """
    Server-side queue and concurrency limiter.
    Ensures outgoing requests to free-tier cloud models do not exceed burst limits.
    """

    def __init__(self, concurrency_limit: int = 2):
        self._semaphore = asyncio.Semaphore(concurrency_limit)

    async def acquire(self, timeout: float = 20.0):
        """Attempts to acquire a slot in the request queue within timeout."""
        try:
            await asyncio.wait_for(self._semaphore.acquire(), timeout=timeout)
        except asyncio.TimeoutError:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="HiTech free-tier queue is currently full. Please try again shortly.",
                headers={"Retry-After": "5"},
            )

    def release(self):
        """Releases the slot back to the queue."""
        self._semaphore.release()


_limiter: DeviceRateLimiter | None = None
_queue: FreeTierRequestQueue | None = None


def get_rate_limiter() -> DeviceRateLimiter:
    global _limiter
    if _limiter is None:
        settings = get_settings()
        _limiter = DeviceRateLimiter(requests_per_minute=settings.effective_ai_rate_limit)
    return _limiter


def get_request_queue() -> FreeTierRequestQueue:
    global _queue
    if _queue is None:
        settings = get_settings()
        _queue = FreeTierRequestQueue(concurrency_limit=settings.CONCURRENCY_LIMIT)
    return _queue


def reset_rate_limiters() -> None:
    """Resets in-memory SlowAPI and device rate limiter storage (for testing)."""
    global _limiter, _queue
    _limiter = None
    _queue = None
    limiter.reset()
