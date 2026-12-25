from __future__ import annotations

import asyncio
import logging
from contextlib import asynccontextmanager, suppress
from datetime import datetime, timezone

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
from starlette.exceptions import HTTPException as StarletteHTTPException

from .config import settings
from .db import SessionLocal, ping_database
from .errors import install_error_handlers
from .middleware import RateLimitMiddleware, SecurityHeadersMiddleware
from .routers import admin as admin_router
from .routers import business as business_router
from .routers import subscriptions as subscriptions_router
from .routers import auth as auth_router
from .routers import availability as availability_router
from .routers import bookings as bookings_router
from .routers import catalogue as catalogue_router
from .routers import favorites as favorites_router
from .routers import feed as feed_router
from .routers import geo as geo_router
from .routers import hours as hours_router
from .routers import messages as messages_router
from .routers import notifications as notifications_router
from .routers import owner_salons as owner_salons_router
from .routers import owner_services as owner_services_router
from .routers import professionals as professionals_router
from .routers import reviews as reviews_router
from .routers import salons as salons_router
from .routers import users as users_router
from .services import feed as feed_service

logging.basicConfig(
    level=getattr(logging, settings.LOG_LEVEL.upper(), logging.INFO),
    format="%(asctime)s %(levelname)s %(name)s %(message)s",
)

logger = logging.getLogger(__name__)
STORY_EXPIRY_SWEEP_SECONDS = 300


async def _story_expiry_loop() -> None:
    """Periodically expire stories past their 24h lifetime."""
    while True:
        try:
            async with SessionLocal() as db:
                expired = await feed_service.expire_stories(db)
            if expired:
                logger.info("Expired %d stories", expired)
        except asyncio.CancelledError:
            raise
        except Exception:
            logger.exception("Story expiry sweep failed")
        await asyncio.sleep(STORY_EXPIRY_SWEEP_SECONDS)


@asynccontextmanager
async def lifespan(_app: FastAPI):
    task = asyncio.create_task(_story_expiry_loop())
    try:
        yield
    finally:
        task.cancel()
        with suppress(asyncio.CancelledError):
            await task


app = FastAPI(
    title="Lamsa API",
    version="1.0.0",
    description=(
        "REST API for Lamsa — salon discovery and appointment booking in Morocco.\n\n"
        "**Roles**: CLIENT (books), SALON_OWNER (manages salons/services/bookings), "
        "PROFESSIONAL (own schedule), ADMIN (moderation).\n\n"
        "All timestamps are ISO 8601 UTC. Money is MAD. Opening hours are minutes from "
        "midnight in the salon timezone (default Africa/Casablanca)."
    ),
    docs_url="/api/docs",
    redoc_url=None,
    openapi_url="/api/openapi.json",
    lifespan=lifespan,
)

install_error_handlers(app)

# Uploaded salon photos (real files on disk; URLs stored in the database).
settings.upload_path.mkdir(parents=True, exist_ok=True)
app.mount(
    "/uploads",
    StaticFiles(directory=str(settings.upload_path)),
    name="uploads",
)

# Middleware runs outermost-first in reverse registration order: CORS last.
app.add_middleware(RateLimitMiddleware)
app.add_middleware(SecurityHeadersMiddleware)

_origins = settings.cors_origins
_origin_regex = None
_allow_all_origins = "*" in _origins
if _allow_all_origins:
    _origin_regex = ".*"
elif not settings.is_production:
    # Flutter web dev servers use a random localhost port on every run.
    # An empty CORS_ORIGINS in production fails closed (no browser origins).
    _origin_regex = r"https?://(localhost|127\.0\.0\.1|\[::1\])(:\d+)?"

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"] if _allow_all_origins else _origins,
    allow_origin_regex=_origin_regex,
    # Credentials cannot be combined with a wildcard origin.
    allow_credentials=_origins != ["*"],
    allow_methods=["GET", "POST", "PATCH", "PUT", "DELETE", "OPTIONS"],
    allow_headers=["Content-Type", "Authorization"],
    max_age=600,
)

app.include_router(auth_router.router, prefix="/api/v1")
app.include_router(catalogue_router.router, prefix="/api/v1")
app.include_router(geo_router.router, prefix="/api/v1")
app.include_router(salons_router.router, prefix="/api/v1")
app.include_router(hours_router.public_router, prefix="/api/v1")
app.include_router(professionals_router.public_router, prefix="/api/v1")
app.include_router(professionals_router.profile_router, prefix="/api/v1")
app.include_router(reviews_router.salon_reviews_router, prefix="/api/v1")
app.include_router(availability_router.router, prefix="/api/v1")
app.include_router(bookings_router.client_router, prefix="/api/v1")
app.include_router(users_router.router, prefix="/api/v1")
app.include_router(reviews_router.my_reviews_router, prefix="/api/v1")
app.include_router(favorites_router.router, prefix="/api/v1")
app.include_router(feed_router.router, prefix="/api/v1")
app.include_router(messages_router.router, prefix="/api/v1")
app.include_router(messages_router.ws_router, prefix="/api/v1")
app.include_router(notifications_router.router, prefix="/api/v1")
app.include_router(bookings_router.owner_router, prefix="/api/v1")
app.include_router(owner_salons_router.router, prefix="/api/v1")
app.include_router(feed_router.owner_router, prefix="/api/v1")
app.include_router(owner_services_router.router, prefix="/api/v1")
app.include_router(hours_router.owner_router, prefix="/api/v1")
app.include_router(professionals_router.owner_router, prefix="/api/v1")
app.include_router(bookings_router.professional_router, prefix="/api/v1")
app.include_router(professionals_router.self_router, prefix="/api/v1")
app.include_router(admin_router.router, prefix="/api/v1")
app.include_router(subscriptions_router.public_router, prefix="/api/v1")
app.include_router(subscriptions_router.router, prefix="/api/v1")
app.include_router(subscriptions_router.admin_router, prefix="/api/v1")
app.include_router(business_router.router, prefix="/api/v1")


@app.get("/api/docs.json", include_in_schema=False)
async def openapi_json() -> JSONResponse:
    """Express-compatible raw OpenAPI document path."""
    return JSONResponse(content=app.openapi())


@app.get("/health", tags=["Health"])
async def health() -> JSONResponse:
    try:
        database = "up" if await asyncio.wait_for(ping_database(), timeout=1.5) else "down"
    except Exception:
        database = "down"
    return JSONResponse(
        status_code=200 if database == "up" else 503,
        content={
            "data": {
                "status": "ok" if database == "up" else "degraded",
                "database": database,
                "env": settings.NODE_ENV,
                "time": datetime.now(timezone.utc)
                .isoformat(timespec="milliseconds")
                .replace("+00:00", "Z"),
            }
        },
    )


@app.exception_handler(StarletteHTTPException)
async def _http_exception(request: Request, error: StarletteHTTPException) -> JSONResponse:
    if error.status_code == 404:
        url = request.url.path
        if request.url.query:
            url = f"{url}?{request.url.query}"
        return JSONResponse(
            status_code=404,
            content={
                "error": {
                    "code": "NOT_FOUND",
                    "message": f"Route inconnue : {request.method} {url}",
                }
            },
        )
    return JSONResponse(
        status_code=error.status_code,
        content={"error": {"code": "ERROR", "message": str(error.detail)}},
    )
