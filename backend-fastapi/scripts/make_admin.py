"""Promote an existing Lamsa account to administrator.

Usage (from backend-fastapi/):
    .venv/bin/python scripts/make_admin.py you@example.ma

Register normally in the app first, then promote that account. The app's
Profile menu shows the administration console after the next sign-in.
"""

from __future__ import annotations

import asyncio
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))

from sqlalchemy import select  # noqa: E402

from app.db import SessionLocal  # noqa: E402
from app.models import Role, User  # noqa: E402


async def main(email: str) -> int:
    normalized = email.strip().lower()
    if not normalized:
        print("Adresse e-mail requise.")
        return 2
    async with SessionLocal() as db:
        user = await db.scalar(select(User).where(User.email == normalized))
        if user is None:
            print("Aucun compte ne correspond à cette adresse.")
            return 1
        if user.role == Role.ADMIN:
            print("Ce compte est déjà administrateur.")
            return 0
        user.role = Role.ADMIN
        await db.commit()
        print("Compte promu administrateur. Reconnectez-vous dans l’application.")
        return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(__doc__)
        raise SystemExit(2)
    raise SystemExit(asyncio.run(main(sys.argv[1])))
