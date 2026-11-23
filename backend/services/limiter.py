import asyncio
import time
from collections import defaultdict
from typing import Dict, List
from fastapi import HTTPException, status
from backend.config import get_settings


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
            # Clean timestamps older than 60 seconds
            timestamps = self._history[device_id]
            valid_timestamps = [t for t in timestamps if t > window_start]

            if len(valid_timestamps) >= self.requests_per_minute:
                # Calculate required sleep until oldest request expires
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


# Global singletons
_limiter: DeviceRateLimiter = None
_queue: FreeTierRequestQueue = None


def get_rate_limiter() -> DeviceRateLimiter:
    global _limiter
    if _limiter is None:
        settings = get_settings()
        _limiter = DeviceRateLimiter(requests_per_minute=settings.RATE_LIMIT_PER_MINUTE)
    return _limiter


def get_request_queue() -> FreeTierRequestQueue:
    global _queue
    if _queue is None:
        settings = get_settings()
        _queue = FreeTierRequestQueue(concurrency_limit=settings.CONCURRENCY_LIMIT)
    return _queue
