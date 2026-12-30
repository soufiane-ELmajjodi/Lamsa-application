"""WhatsApp OTP delivery.

Preferred provider: the official Meta WhatsApp Cloud API (Graph API). When
``WHATSAPP_CLOUD_TEMPLATE_NAME`` is set the code is sent through an approved
template (``{{1}}`` = code), as Meta requires for business-initiated messages;
otherwise a plain text message is sent (usable inside an open 24-hour service
window / for tests).

Legacy fallback: Twilio WhatsApp when the ``TWILIO_*`` variables are set.
Without any provider, codes are only logged outside production when
``AUTH_OTP_DEV_LOG_CODES`` is enabled (local test mode without real messages).
All credentials stay in the backend environment, never in Flutter.
"""

from __future__ import annotations

import json
import logging
from typing import Optional

import httpx

from ..config import settings
from ..errors import not_configured, upstream_error

logger = logging.getLogger("lhla9.whatsapp")

_TIMEOUT = httpx.Timeout(15.0, connect=5.0)


def _purpose_label(purpose: str) -> str:
    if purpose == "PASSWORD_RESET":
        return "réinitialisation de votre mot de passe"
    return "vérification de votre compte"


def cloud_configured() -> bool:
    return bool(
        settings.WHATSAPP_CLOUD_ACCESS_TOKEN.strip()
        and settings.WHATSAPP_CLOUD_PHONE_NUMBER_ID.strip()
    )


def twilio_configured() -> bool:
    return bool(
        settings.TWILIO_ACCOUNT_SID.strip()
        and settings.TWILIO_AUTH_TOKEN.strip()
        and settings.TWILIO_WHATSAPP_FROM.strip()
    )


def whatsapp_configured() -> bool:
    return cloud_configured() or twilio_configured()


def _otp_body(
    code: str, purpose: str, expires_minutes: int
) -> str:
    return (
        f"Lamsa : votre code pour la {_purpose_label(purpose)} est {code}. "
        f"Il expire dans {expires_minutes} minutes. Ne le partagez jamais."
    )


async def _post(
    url: str,
    *,
    json_body: Optional[dict] = None,
    data: Optional[dict] = None,
    headers: Optional[dict] = None,
    auth: Optional[tuple[str, str]] = None,
    transport: Optional[httpx.AsyncBaseTransport] = None,
) -> httpx.Response:
    async with httpx.AsyncClient(timeout=_TIMEOUT, transport=transport) as client:
        return await client.post(
            url, json=json_body, data=data, headers=headers, auth=auth
        )


async def _send_cloud_api(
    phone: str,
    code: str,
    purpose: str,
    expires_minutes: int,
) -> None:
    token = settings.WHATSAPP_CLOUD_ACCESS_TOKEN.strip()
    phone_number_id = settings.WHATSAPP_CLOUD_PHONE_NUMBER_ID.strip()
    version = settings.WHATSAPP_CLOUD_API_VERSION.strip() or "v23.0"
    base_url = settings.WHATSAPP_CLOUD_API_BASE_URL.rstrip("/")
    url = f"{base_url}/{version}/{phone_number_id}/messages"
    # Cloud API expects international digits without the leading "+".
    to = "".join(char for char in phone if char.isdigit())

    template = settings.WHATSAPP_CLOUD_TEMPLATE_NAME.strip()
    if template:
        payload: dict = {
            "messaging_product": "whatsapp",
            "recipient_type": "individual",
            "to": to,
            "type": "template",
            "template": {
                "name": template,
                "language": {
                    "code": settings.WHATSAPP_CLOUD_TEMPLATE_LANGUAGE.strip()
                    or "fr"
                },
                "components": [
                    {
                        "type": "body",
                        "parameters": [{"type": "text", "text": code}],
                    }
                ],
            },
        }
    else:
        payload = {
            "messaging_product": "whatsapp",
            "recipient_type": "individual",
            "to": to,
            "type": "text",
            "text": {
                "preview_url": False,
                "body": _otp_body(code, purpose, expires_minutes),
            },
        }
    headers = {
        "Authorization": f"Bearer {token}",
        "Content-Type": "application/json",
    }
    try:
        response = await _post(url, json_body=payload, headers=headers)
    except httpx.HTTPError as exc:
        logger.warning("WhatsApp Cloud API unreachable: %s", exc)
        raise upstream_error("Le service WhatsApp est injoignable.") from exc

    if response.status_code >= 400:
        message = "envoi refusé"
        try:
            body = response.json()
            error = body.get("error") if isinstance(body, dict) else None
            if isinstance(error, dict):
                message = error.get("message") or message
            elif isinstance(body, dict):
                message = body.get("message") or message
        except ValueError:
            message = response.text[:200] or message
        logger.warning(
            "WhatsApp Cloud API refused message (%s): %s",
            response.status_code,
            message,
        )
        raise upstream_error(f"L’envoi WhatsApp a échoué : {message}")


async def _send_twilio(
    phone: str,
    code: str,
    purpose: str,
    expires_minutes: int,
) -> None:
    account_sid = settings.TWILIO_ACCOUNT_SID.strip()
    auth_token = settings.TWILIO_AUTH_TOKEN.strip()
    sender = settings.TWILIO_WHATSAPP_FROM.strip()
    to = phone if phone.startswith("whatsapp:") else f"whatsapp:{phone}"
    from_ = sender if sender.startswith("whatsapp:") else f"whatsapp:{sender}"
    data = {"From": from_, "To": to}
    template = settings.TWILIO_WHATSAPP_CONTENT_SID.strip()
    if template:
        data["ContentSid"] = template
        data["ContentVariables"] = json.dumps({"1": code})
    else:
        data["Body"] = _otp_body(code, purpose, expires_minutes)

    url = (
        settings.TWILIO_API_BASE_URL.rstrip("/")
        + f"/2010-04-01/Accounts/{account_sid}/Messages.json"
    )
    try:
        response = await _post(url, data=data, auth=(account_sid, auth_token))
    except httpx.HTTPError as exc:
        logger.warning("Twilio WhatsApp unreachable: %s", exc)
        raise upstream_error("Le service WhatsApp est injoignable.") from exc

    if response.status_code >= 400:
        message = "envoi refusé"
        try:
            payload = response.json()
            message = payload.get("message") or payload.get("error") or message
        except ValueError:
            message = response.text[:200] or message
        logger.warning("Twilio refused WhatsApp (%s): %s", response.status_code, message)
        raise upstream_error(f"L’envoi WhatsApp a échoué : {message}")


async def send_otp_whatsapp(
    phone: str,
    code: str,
    purpose: str,
    expires_minutes: int,
) -> None:
    if cloud_configured():
        await _send_cloud_api(phone, code, purpose, expires_minutes)
        return
    if twilio_configured():
        await _send_twilio(phone, code, purpose, expires_minutes)
        return
    if settings.AUTH_OTP_DEV_LOG_CODES and not settings.is_production:
        logger.warning("DEV OTP WhatsApp for %s: %s", phone, code)
        return
    raise not_configured(
        "L’envoi WhatsApp n’est pas configuré. Ajoutez WHATSAPP_CLOUD_ACCESS_TOKEN "
        "et WHATSAPP_CLOUD_PHONE_NUMBER_ID (WhatsApp Cloud API) dans "
        "backend-fastapi/.env."
    )
