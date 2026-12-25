from __future__ import annotations

import logging
from typing import Any, Optional

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from sqlalchemy.exc import IntegrityError

logger = logging.getLogger("lhla9.errors")


class AppError(Exception):
    """Public API error: status + machine-readable code + French message."""

    def __init__(
        self,
        status: int,
        code: str,
        message: str,
        details: Optional[Any] = None,
    ) -> None:
        super().__init__(message)
        self.status = status
        self.code = code
        self.message = message
        self.details = details


def bad_request(message: str, details: Optional[Any] = None) -> AppError:
    return AppError(400, "VALIDATION_ERROR", message, details)


def unauthorized(message: str = "Authentification requise.") -> AppError:
    return AppError(401, "UNAUTHORIZED", message)


def forbidden(message: str = "Accès refusé.") -> AppError:
    return AppError(403, "FORBIDDEN", message)


def not_found(message: str = "Ressource introuvable.") -> AppError:
    return AppError(404, "NOT_FOUND", message)


def conflict(message: str, details: Optional[Any] = None) -> AppError:
    return AppError(409, "CONFLICT", message, details)


def slot_unavailable(message: str = "Ce créneau n’est plus disponible.") -> AppError:
    return AppError(409, "SLOT_UNAVAILABLE", message)


def invalid_transition(message: str) -> AppError:
    return AppError(409, "INVALID_STATUS_TRANSITION", message)


def rate_limited(message: str = "Trop de requêtes. Réessayez plus tard.") -> AppError:
    return AppError(429, "RATE_LIMITED", message)


def not_implemented(message: str) -> AppError:
    return AppError(501, "NOT_IMPLEMENTED", message)


def not_configured(message: str) -> AppError:
    return AppError(503, "NOT_CONFIGURED", message)


def email_not_verified(message: str, details: Optional[Any] = None) -> AppError:
    return AppError(403, "EMAIL_NOT_VERIFIED", message, details)


def otp_cooldown(message: str, details: Optional[Any] = None) -> AppError:
    return AppError(429, "OTP_COOLDOWN", message, details)


def upstream_error(message: str) -> AppError:
    return AppError(502, "UPSTREAM_ERROR", message)


def error_response(error: AppError) -> JSONResponse:
    body: dict[str, Any] = {"code": error.code, "message": error.message}
    if error.details is not None:
        body["details"] = error.details
    return JSONResponse(status_code=error.status, content={"error": body})


def install_error_handlers(app: FastAPI) -> None:
    @app.exception_handler(AppError)
    async def _handle_app_error(_request: Request, error: AppError) -> JSONResponse:
        if error.status >= 500:
            logger.error("%s", error.message, exc_info=error)
        return error_response(error)

    @app.exception_handler(RequestValidationError)
    async def _handle_validation(_request: Request, error: RequestValidationError) -> JSONResponse:
        details = []
        for issue in error.errors():
            location = [part for part in issue.get("loc", ()) if part not in ("body", "query", "path")]
            details.append(
                {
                    "field": ".".join(str(part) for part in location) or "(body)",
                    "message": issue.get("msg", "Valeur invalide."),
                }
            )
        return JSONResponse(
            status_code=400,
            content={
                "error": {
                    "code": "VALIDATION_ERROR",
                    "message": "Données invalides.",
                    "details": details,
                }
            },
        )

    @app.exception_handler(IntegrityError)
    async def _handle_integrity(_request: Request, error: IntegrityError) -> JSONResponse:
        sqlstate = getattr(getattr(error, "orig", None), "sqlstate", None)
        if sqlstate is None:
            sqlstate = getattr(getattr(getattr(error, "orig", None), "__cause__", None), "sqlstate", None)
        if sqlstate == "23505":  # unique_violation
            return error_response(conflict("Cette valeur est déjà utilisée."))
        if sqlstate == "23503":  # foreign_key_violation
            return error_response(bad_request("Référence invalide."))
        if sqlstate == "23502":  # not_null_violation
            return error_response(bad_request("Un champ obligatoire est manquant."))
        return error_response(
            AppError(500, "INTERNAL_ERROR", "Une erreur interne est survenue.")
        )

    @app.exception_handler(Exception)
    async def _handle_unexpected(_request: Request, error: Exception) -> JSONResponse:
        from .config import settings

        logger.exception("Unhandled error")
        message = (
            "Une erreur interne est survenue."
            if settings.is_production
            else str(error) or error.__class__.__name__
        )
        return JSONResponse(
            status_code=500,
            content={"error": {"code": "INTERNAL_ERROR", "message": message}},
        )
