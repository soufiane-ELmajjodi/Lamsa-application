"""Transactional e-mail delivery through Resend.

Production requires ``RESEND_API_KEY`` and a sender verified in Resend
(``EMAIL_FROM``). The base URL is configurable so the end-to-end tests can
point at a local capture server without changing the auth logic.
"""

from __future__ import annotations

import logging
from typing import Optional

import httpx

from ..config import settings
from ..errors import not_configured, upstream_error

logger = logging.getLogger("lhla9.email")

_TIMEOUT = httpx.Timeout(15.0, connect=5.0)


def _otp_purpose_label(purpose: str) -> tuple[str, str]:
    if purpose == "PASSWORD_RESET":
        return (
            "Réinitialisez votre mot de passe Lamsa",
            "réinitialisation de votre mot de passe",
        )
    return (
        "Vérifiez votre adresse e-mail Lamsa",
        "vérification de votre adresse e-mail",
    )


def otp_email_html(code: str, purpose: str, expires_minutes: int) -> str:
    subject, action = _otp_purpose_label(purpose)
    return f"""<!doctype html>
<html lang="fr">
  <body style="margin:0;background:#FAF9F6;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Arial,sans-serif;color:#151515;">
    <div style="max-width:560px;margin:0 auto;padding:36px 22px;">
      <div style="font-family:Georgia,'Times New Roman',serif;font-size:30px;font-weight:600;letter-spacing:-0.6px;">
        Lamsa
      </div>
      <div style="height:2px;width:46px;background:#B8934A;margin:14px 0 28px;"></div>
      <p style="font-size:15px;line-height:1.6;margin:0 0 14px;">
        Voici votre code pour la {action} :
      </p>
      <div style="font-size:38px;font-weight:800;letter-spacing:10px;color:#151515;
                  background:#FFFFFF;border:1px solid #E8E2D8;border-radius:16px;
                  padding:22px 18px;text-align:center;margin:22px 0;">
        {code}
      </div>
      <p style="font-size:14px;line-height:1.6;color:#6F6A61;margin:0 0 14px;">
        Ce code expire dans <strong>{expires_minutes} minutes</strong>.
        Il est à usage unique et ne doit jamais être partagé.
      </p>
      <p style="font-size:13px;line-height:1.6;color:#6F6A61;margin:0;">
        Si vous n’êtes pas à l’origine de cette demande, ignorez cet e-mail :
        votre compte reste protégé.
      </p>
      <p style="font-size:12px;color:#6F6A61;margin:32px 0 0;">
        Lamsa — l’excellence beauté au Maroc.
      </p>
    </div>
  </body>
</html>"""


def otp_email_text(code: str, purpose: str, expires_minutes: int) -> str:
    subject, action = _otp_purpose_label(purpose)
    return (
        f"{subject}\n\n"
        f"Votre code pour la {action} : {code}\n"
        f"Ce code expire dans {expires_minutes} minutes.\n"
        "Il est à usage unique et ne doit jamais être partagé.\n"
        "Si vous n’êtes pas à l’origine de cette demande, ignorez cet e-mail.\n\n"
        "Lamsa — l’excellence beauté au Maroc."
    )


async def _post_email(
    url: str,
    payload: dict,
    headers: dict,
    transport: Optional[httpx.AsyncBaseTransport] = None,
) -> httpx.Response:
    async with httpx.AsyncClient(timeout=_TIMEOUT, transport=transport) as client:
        return await client.post(url, json=payload, headers=headers)


async def send_email(
    to_email: str,
    subject: str,
    html: str,
    text: str,
) -> None:
    key = settings.RESEND_API_KEY.strip()
    if not key:
        raise not_configured(
            "L’envoi d’e-mails n’est pas configuré. Ajoutez RESEND_API_KEY "
            "dans backend-fastapi/.env."
        )

    payload = {
        "from": settings.EMAIL_FROM,
        "to": [to_email],
        "subject": subject,
        "html": html,
        "text": text,
    }
    headers = {
        "Authorization": f"Bearer {key}",
        "Content-Type": "application/json",
    }
    url = settings.RESEND_API_BASE_URL.rstrip("/") + "/emails"
    try:
        response = await _post_email(url, payload, headers)
    except httpx.HTTPError as exc:
        logger.warning("Resend unreachable: %s", exc)
        raise upstream_error("Le service d’e-mails est injoignable.") from exc

    if response.status_code >= 400:
        message = "envoi refusé"
        try:
            body = response.json()
            message = body.get("message") or body.get("error") or message
        except ValueError:
            message = response.text[:200] or message
        logger.warning("Resend refused email (%s): %s", response.status_code, message)
        raise upstream_error(f"L’envoi de l’e-mail a échoué : {message}")


async def send_otp_email(
    to_email: str,
    code: str,
    purpose: str,
    expires_minutes: int,
) -> None:
    if (
        not settings.RESEND_API_KEY.strip()
        and settings.AUTH_OTP_DEV_LOG_CODES
        and not settings.is_production
    ):
        logger.warning("DEV OTP e-mail for %s: %s", to_email, code)
        return
    subject, _ = _otp_purpose_label(purpose)
    await send_email(
        to_email,
        subject,
        otp_email_html(code, purpose, expires_minutes),
        otp_email_text(code, purpose, expires_minutes),
    )
