import asyncio
from datetime import datetime, timezone
import time
from typing import Callable, Dict


class AsyncTokenBucket:
    """Async-safe token bucket respecting per-provider rate caps."""

    def __init__(
        self,
        *,
        name: str,
        capacity: int,
        refill_period_seconds: float,
        time_fn: Callable[[], float] = time.monotonic,
    ) -> None:
        self.name = name
        self.capacity = max(1, int(capacity))
        self.refill_period_seconds = max(0.1, float(refill_period_seconds))
        self._time_fn = time_fn
        self._tokens = float(self.capacity)
        self._last_refill = self._time_fn()
        self._lock = asyncio.Lock()

    def _refill(self) -> None:
        now = self._time_fn()
        elapsed = max(0.0, now - self._last_refill)
        if elapsed > 0:
            rate = self.capacity / self.refill_period_seconds
            self._tokens = min(float(self.capacity), self._tokens + elapsed * rate)
            self._last_refill = now

    async def try_acquire(self, tokens: float = 1.0) -> bool:
        async with self._lock:
            self._refill()
            if self._tokens >= tokens:
                self._tokens -= tokens
                return True
            return False

    async def acquire(self, tokens: float = 1.0, max_wait_seconds: float = 2.0) -> bool:
        deadline = self._time_fn() + max(0.0, max_wait_seconds)
        while True:
            async with self._lock:
                self._refill()
                if self._tokens >= tokens:
                    self._tokens -= tokens
                    return True
                rate = self.capacity / self.refill_period_seconds
                needed = tokens - self._tokens
                wait_for = needed / rate if rate > 0 else 1.0

            remaining = deadline - self._time_fn()
            if remaining <= 0 or wait_for > remaining:
                return False
            await asyncio.sleep(min(wait_for, remaining, 0.25))

    def reset(self) -> None:
        self._tokens = float(self.capacity)
        self._last_refill = self._time_fn()


class MonthlyQuotaTracker:
    """Tracks monthly upstream calls (e.g., CoinGecko 10,000 calls/month)."""

    def __init__(self, *, name: str, monthly_limit: int = 10000) -> None:
        self.name = name
        self.monthly_limit = max(1, int(monthly_limit))
        self._month = ""
        self._count = 0

    def _roll_if_needed(self) -> None:
        current_month = datetime.now(timezone.utc).strftime("%Y-%m")
        if self._month != current_month:
            self._month = current_month
            self._count = 0

    def remaining(self) -> int:
        self._roll_if_needed()
        return max(0, self.monthly_limit - self._count)

    def can_consume(self, amount: int = 1) -> bool:
        self._roll_if_needed()
        return (self._count + amount) <= self.monthly_limit

    def consume(self, amount: int = 1) -> bool:
        self._roll_if_needed()
        if (self._count + amount) > self.monthly_limit:
            return False
        self._count += amount
        return True

    def usage(self) -> Dict[str, object]:
        self._roll_if_needed()
        return {
            "provider": self.name,
            "month": self._month,
            "used": self._count,
            "limit": self.monthly_limit,
            "remaining": max(0, self.monthly_limit - self._count),
        }

    def reset(self, *, count: int = 0) -> None:
        self._month = datetime.now(timezone.utc).strftime("%Y-%m")
        self._count = max(0, int(count))


PROVIDER_BUCKETS: Dict[str, AsyncTokenBucket] = {
    "binance": AsyncTokenBucket(name="binance", capacity=20, refill_period_seconds=5.0),
    "binance_data": AsyncTokenBucket(name="binance_data", capacity=20, refill_period_seconds=5.0),
    "coingecko": AsyncTokenBucket(name="coingecko", capacity=15, refill_period_seconds=60.0),
    "yahoo": AsyncTokenBucket(name="yahoo", capacity=40, refill_period_seconds=10.0),
    "twelvedata": AsyncTokenBucket(name="twelvedata", capacity=8, refill_period_seconds=60.0),
    "finnhub": AsyncTokenBucket(name="finnhub", capacity=60, refill_period_seconds=60.0),
}

COINGECKO_MONTHLY_QUOTA = MonthlyQuotaTracker(name="coingecko", monthly_limit=10000)


def reset_rate_limiters_and_quotas() -> None:
    for bucket in PROVIDER_BUCKETS.values():
        bucket.reset()
    COINGECKO_MONTHLY_QUOTA.reset()
