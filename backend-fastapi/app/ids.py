"""CUID-compatible identifier generation.

Prisma's schema uses `cuid()` string ids. This generator produces the same
25-character shape so rows created by FastAPI look like rows created by Prisma.
"""

from __future__ import annotations

import os
import secrets
import threading
import time

_ALPHABET = "0123456789abcdefghijklmnopqrstuvwxyz"
_BASE = len(_ALPHABET)
_lock = threading.Lock()
_counter = int.from_bytes(os.urandom(2), "big")
_fingerprint = "".join(secrets.choice(_ALPHABET) for _ in range(4))


def _base36(number: int, width: int) -> str:
    chars = []
    while number:
        number, remainder = divmod(number, _BASE)
        chars.append(_ALPHABET[remainder])
    return "".join(reversed(chars)).rjust(width, "0")[-width:]


def cuid() -> str:
    global _counter
    with _lock:
        _counter = (_counter + 1) & 0xFFFFFF
        counter = _counter
    timestamp = _base36(int(time.time() * 1000), 8)
    random_block = "".join(secrets.choice(_ALPHABET) for _ in range(8))
    return f"c{timestamp}{_base36(counter, 4)}{_fingerprint}{random_block}"


def token_urlsafe(nbytes: int = 32) -> str:
    return secrets.token_urlsafe(nbytes)
