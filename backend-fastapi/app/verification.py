from __future__ import annotations

from .models import User


def is_user_verified(user: User) -> bool:
    """Phone-only and e-mail accounts are both valid once their channel is verified."""
    return user.emailVerifiedAt is not None or user.phoneVerifiedAt is not None
