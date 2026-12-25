from __future__ import annotations

import time
from typing import Callable

from fastapi import Request, Response
from starlette.middleware.base import BaseHTTPMiddleware
from starlette.responses import JSONResponse

from .config import settings

# Only real credential checks skip counting successful attempts.
AUTH_CREDENTIAL_PATHS = {
    "/api/v1/auth/login",
    "/api/v1/auth/refresh",
}

# Every sensitive auth endpoint (including OTP verify/resend, registration and
# forgot/reset password) shares the strict auth bucket. Their 2xx responses do
# NOT reset the counter: forgot-password always answers 2xx and would
# otherwise never be throttled.
AUTH_PATHS = AUTH_CREDENTIAL_PATHS | {
    "/api/v1/auth/register",
    "/api/v1/auth/forgot-password",
    "/api/v1/auth/reset-password",
    "/api/v1/auth/verify-email",
    "/api/v1/auth/verify-otp",
    "/api/v1/auth/resend-otp",
    "/api/v1/auth/resend-verification",
}


class RateLimitMiddleware(BaseHTTPMiddleware):
    """In-memory fixed-window limiter mirroring the Express rate-limit setup.

    - every /api/v1 request: RATE_LIMIT_MAX per window;
    - credential endpoints: AUTH_RATE_LIMIT_MAX per window, and successful
      requests do not count (skipSuccessfulRequests).
    """

    def __init__(self, app) -> None:  # noqa: ANN001
        super().__init__(app)
        self._buckets: dict[tuple[str, str], tuple[int, int]] = {}
        self._window = settings.RATE_LIMIT_WINDOW_MINUTES * 60

    def _hit(self, bucket: str, key: str, limit: int) -> tuple[bool, int, int]:
        now = int(time.monotonic())
        bucket_key = (bucket, key)
        count, reset_at = self._buckets.get(bucket_key, (0, now + self._window))
        if reset_at <= now:
            count, reset_at = 0, now + self._window
        count += 1
        self._buckets[bucket_key] = (count, reset_at)
        return count <= limit, max(0, limit - count), reset_at - now

    def _decrement(self, bucket: str, key: str) -> None:
        bucket_key = (bucket, key)
        count, reset_at = self._buckets.get(bucket_key, (0, 0))
        if count > 0:
            self._buckets[bucket_key] = (count - 1, reset_at)

    async def dispatch(self, request: Request, call_next: Callable) -> Response:
        path = request.url.path
        if settings.NODE_ENV == "test" or not path.startswith("/api/"):
            return await call_next(request)

        client = request.client.host if request.client else "unknown"
        is_auth = request.method == "POST" and path in AUTH_PATHS
        bucket = "auth" if is_auth else "api"
        limit = settings.AUTH_RATE_LIMIT_MAX if is_auth else settings.RATE_LIMIT_MAX

        allowed, remaining, reset = self._hit(bucket, client, limit)
        headers = {
            "RateLimit-Policy": f"{limit};w={self._window}",
            "RateLimit": f"limit={limit}, remaining={remaining}, reset={reset}",
        }
        if not allowed:
            message = (
                "Trop de tentatives. Merci de réessayer plus tard."
                if is_auth
                else "Trop de requêtes. Merci de réessayer plus tard."
            )
            return JSONResponse(
                status_code=429,
                content={"error": {"code": "RATE_LIMITED", "message": message}},
                headers=headers,
            )

        response = await call_next(request)
        if (
            is_auth
            and path in AUTH_CREDENTIAL_PATHS
            and response.status_code < 400
        ):
            self._decrement(bucket, client)
        for key, value in headers.items():
            response.headers[key] = value
        return response


class SecurityHeadersMiddleware(BaseHTTPMiddleware):
    """Lightweight equivalent of the Helmet defaults used by the Express API."""

    async def dispatch(self, request: Request, call_next: Callable) -> Response:
        response = await call_next(request)
        response.headers.setdefault("X-Content-Type-Options", "nosniff")
        response.headers.setdefault("X-Frame-Options", "SAMEORIGIN")
        response.headers.setdefault("Referrer-Policy", "no-referrer")
        response.headers.setdefault("X-XSS-Protection", "0")
        response.headers.setdefault("X-DNS-Prefetch-Control", "off")
        response.headers.setdefault("X-Download-Options", "noopen")
        response.headers.setdefault("X-Permitted-Cross-Domain-Policies", "none")
        response.headers.setdefault("Cross-Origin-Opener-Policy", "same-origin")
        response.headers.setdefault("Cross-Origin-Resource-Policy", "cross-origin")
        response.headers.setdefault("Origin-Agent-Cluster", "?1")
        response.headers.setdefault(
            "Strict-Transport-Security", "max-age=31536000; includeSubDomains"
        )
        return response
