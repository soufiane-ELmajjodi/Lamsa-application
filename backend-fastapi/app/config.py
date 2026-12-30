from __future__ import annotations

from functools import lru_cache
from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Environment-compatible with the Express backend's `.env`."""

    model_config = SettingsConfigDict(env_file=".env", extra="ignore", case_sensitive=True)

    NODE_ENV: str = "development"
    PORT: int = 4001
    API_BASE_URL: str = "http://localhost:4001"
    CORS_ORIGINS: str = "http://localhost:3000,http://localhost:5173"

    DATABASE_URL: str = "postgresql://lhla9:lhla9@localhost:5433/lhla9_dev"

    JWT_ACCESS_SECRET: str = "change-me"
    JWT_ACCESS_TTL: str = "15m"
    JWT_REFRESH_TTL_DAYS: int = 30
    TOKEN_PEPPER: str = "change-me"

    DEFAULT_TIMEZONE: str = "Africa/Casablanca"
    SLOT_GRANULARITY_MINUTES: int = 15
    MIN_LEAD_TIME_MINUTES: int = 30
    MAX_ADVANCE_DAYS: int = 90

    RATE_LIMIT_WINDOW_MINUTES: int = 15
    RATE_LIMIT_MAX: int = 300
    AUTH_RATE_LIMIT_MAX: int = 20

    LOG_LEVEL: str = "info"

    EMAIL_PROVIDER_API_KEY: str = ""
    EMAIL_FROM: str = "Lamsa <onboarding@resend.dev>"
    # Resend is the transactional e-mail provider for OTP codes.
    RESEND_API_KEY: str = ""
    RESEND_API_BASE_URL: str = "https://api.resend.com"
    SMS_PROVIDER_API_KEY: str = ""
    # WhatsApp OTP delivery — official Meta WhatsApp Cloud API (preferred when
    # configured). Business-initiated messages must use a Meta-approved
    # template ({{1}} = code): set WHATSAPP_CLOUD_TEMPLATE_NAME. Without it a
    # plain text message is sent (only valid in an open 24-hour window).
    WHATSAPP_CLOUD_ACCESS_TOKEN: str = ""
    WHATSAPP_CLOUD_PHONE_NUMBER_ID: str = ""
    WHATSAPP_CLOUD_TEMPLATE_NAME: str = ""
    WHATSAPP_CLOUD_TEMPLATE_LANGUAGE: str = "fr"
    WHATSAPP_CLOUD_API_VERSION: str = "v23.0"
    WHATSAPP_CLOUD_API_BASE_URL: str = "https://graph.facebook.com"

    # Legacy Twilio WhatsApp fallback (used only when Cloud API is not set).
    TWILIO_ACCOUNT_SID: str = ""
    TWILIO_AUTH_TOKEN: str = ""
    TWILIO_WHATSAPP_FROM: str = ""
    TWILIO_WHATSAPP_CONTENT_SID: str = ""
    TWILIO_API_BASE_URL: str = "https://api.twilio.com"
    SEED_ADMIN_EMAIL: str = ""
    SEED_ADMIN_PASSWORD: str = ""

    # Email / WhatsApp verification and password-reset one-time codes.
    AUTH_REQUIRE_EMAIL_VERIFICATION: bool = True
    AUTH_OTP_TTL_MINUTES: int = 5
    AUTH_OTP_MAX_ATTEMPTS: int = 5
    AUTH_OTP_RESEND_SECONDS: int = 60
    # Development only: log OTP codes when e-mail/WhatsApp providers are absent.
    AUTH_OTP_DEV_LOG_CODES: bool = False

    # Google / Apple sign-in ("Continuer avec Google / Apple"). Comma-separated
    # OAuth client IDs accepted as the token audience. Leave empty to disable
    # the matching endpoint with a clear NOT_CONFIGURED error.
    GOOGLE_OAUTH_CLIENT_IDS: str = ""
    APPLE_OAUTH_CLIENT_IDS: str = ""

    # Seed/demo accounts are kept in the database (never deleted) but must not
    # surface in public listings. This reserved domain identifies them.
    DEMO_ACCOUNT_EMAIL_DOMAIN: str = "demo.lhla9.ma"

    # A professional who completes the sign-up form is published immediately
    # (salon APPROVED). Set to false to restore manual admin approval.
    AUTO_APPROVE_NEW_SALONS: bool = True

    # Real image storage: uploaded salon photos are written under this
    # directory and served at /uploads/….
    UPLOAD_DIR: str = "uploads"
    MAX_UPLOAD_MB: int = 8
    # Feed videos are allowed to be larger than salon photos.
    MAX_VIDEO_UPLOAD_MB: int = 60
    # Files shared in chat (PDF, documents, archives…).
    MAX_FILE_UPLOAD_MB: int = 25

    # Google Maps Platform — Places API (New) and Geocoding API. Leave empty to
    # disable Google discovery; the rest of the app keeps working.
    GOOGLE_MAPS_API_KEY: str = ""
    GOOGLE_MAPS_LANGUAGE: str = "fr"
    GOOGLE_MAPS_REGION: str = "MA"

    # Google-imported listings are owned by this system account so that the
    # public visibility rules (active salon-owner owner) keep applying.
    DISCOVERY_OWNER_EMAIL: str = "decouverte@lhla9.ma"
    DISCOVERY_OWNER_NAME: str = "Lamsa Découverte"
    # Imported places stay PENDING (admin review) unless this is explicitly on.
    AUTO_APPROVE_GOOGLE_IMPORTS: bool = False

    @property
    def upload_path(self) -> Path:
        return Path(self.UPLOAD_DIR).resolve()

    @property
    def is_production(self) -> bool:
        return self.NODE_ENV == "production"

    @property
    def demo_email_domain(self) -> str:
        return self.DEMO_ACCOUNT_EMAIL_DOMAIN.strip().lstrip("@").lower()

    @property
    def cors_origins(self) -> list[str]:
        return [origin.strip() for origin in self.CORS_ORIGINS.split(",") if origin.strip()]

    @property
    def google_oauth_client_ids(self) -> list[str]:
        return [
            item.strip()
            for item in self.GOOGLE_OAUTH_CLIENT_IDS.split(",")
            if item.strip()
        ]

    @property
    def apple_oauth_client_ids(self) -> list[str]:
        return [
            item.strip()
            for item in self.APPLE_OAUTH_CLIENT_IDS.split(",")
            if item.strip()
        ]

    @property
    def async_database_url(self) -> str:
        url = self.DATABASE_URL
        # Drop only the Prisma-specific `schema` parameter; keep TLS/timeout
        # options such as sslmode or connect_timeout for asyncpg.
        if "?" in url:
            from urllib.parse import parse_qsl, urlencode

            base, query = url.split("?", 1)
            kept = [
                (key, value)
                for key, value in parse_qsl(query, keep_blank_values=True)
                if key.lower() != "schema"
            ]
            url = f"{base}?{urlencode(kept)}" if kept else base
        if url.startswith("postgresql://"):
            url = "postgresql+asyncpg://" + url[len("postgresql://") :]
        elif url.startswith("postgres://"):
            url = "postgresql+asyncpg://" + url[len("postgres://") :]
        return url


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
