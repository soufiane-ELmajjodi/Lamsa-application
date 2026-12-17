"""WhatsApp OTP delivery through Twilio.

Business-initiated WhatsApp messages must use a Meta-approved authentication
template: set ``TWILIO_WHATSAPP_CONTENT_SID`` and the code is passed as the
first template variable. Without a template, a plain Body is used (Twilio
sandbox / open 24-hour conversation window).
"""

from __future__ import annotations

import json
import logging

import httpx

from ..config import settings
from ..errors import not_configured, upstream_error

logger = logging.getLogger("lhla9.whatsapp")

_TIMEOUT = httpx.Timeout(15.0, connect=5.0)


def _purpose_label(purpose: str) -> str:
    if purpose == "PASSWORD_RESET":
        return "réinitialisation de votre mot de passe"
    return "vérification de votre compte"


async def send_otp_whatsapp(
    phone: str,
    code: str,
    purpose: str,
    expires_minutes: int,
) -> None:
    account_sid = settings.TWILIO_ACCOUNT_SID.strip()
    auth_token = settings.TWILIO_AUTH_TOKEN.strip()
    sender = settings.TWILIO_WHATSAPP_FROM.strip()
    if not account_sid or not auth_token or not sender:
        if settings.AUTH_OTP_DEV_LOG_CODES and not settings.is_production:
            logger.warning("DEV OTP WhatsApp for %s: %s", phone, code)
            return
        raise not_configured(
            "L’envoi WhatsApp n’est pas configuré. Ajoutez TWILIO_ACCOUNT_SID, "
            "TWILIO_AUTH_TOKEN et TWILIO_WHATSAPP_FROM dans backend-fastapi/.env."
        )

    to = phone if phone.startswith("whatsapp:") else f"whatsapp:{phone}"
    from_ = sender if sender.startswith("whatsapp:") else f"whatsapp:{sender}"
    body = (
        f"Lamsa : votre code pour la {_purpose_label(purpose)} est {code}. "
        f"Il expire dans {expires_minutes} minutes. Ne le partagez jamais."
    )
    data = {"From": from_, "To": to}
    template = settings.TWILIO_WHATSAPP_CONTENT_SID.strip()
    if template:
        data["ContentSid"] = template
        data["ContentVariables"] = json.dumps({"1": code})
    else:
        data["Body"] = body

    url = (
        settings.TWILIO_API_BASE_URL.rstrip("/")
        + f"/2010-04-01/Accounts/{account_sid}/Messages.json"
    )
    try:
        async with httpx.AsyncClient(timeout=_TIMEOUT) as client:
            response = await client.post(
                url,
                data=data,
                auth=(account_sid, auth_token),
            )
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
