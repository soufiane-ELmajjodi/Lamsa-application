"""Import Google Maps barbers / hairdressers / massage places into Lamsa.

Usage (from backend-fastapi/):
    .venv/bin/python scripts/import_google_places.py --city Casablanca
    .venv/bin/python scripts/import_google_places.py --city Rabat --approve
    .venv/bin/python scripts/import_google_places.py --city Fès \\
        --categories barber-men,massage --limit 5

Without --approve, fiches are created PENDING and wait for admin review
(AUTO_APPROVE_GOOGLE_IMPORTS in .env changes the default).
"""

from __future__ import annotations

import argparse
import asyncio
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))

from app.db import SessionLocal  # noqa: E402
from app.errors import AppError  # noqa: E402
from app.services import discovery  # noqa: E402


def _parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--city", required=True, help="Nom exact de la ville Lamsa")
    parser.add_argument(
        "--categories",
        default="",
        help=(
            "Liste séparée par des virgules parmi : "
            + ", ".join(discovery.DISCOVERY_CATEGORIES)
            + " (défaut : toutes)"
        ),
    )
    parser.add_argument("--limit", type=int, default=10, help="Par catégorie (1-20)")
    parser.add_argument(
        "--approve",
        action="store_true",
        help="Publier immédiatement les fiches importées (sinon PENDING).",
    )
    return parser.parse_args()


async def main() -> int:
    args = _parse_args()
    categories = [
        item.strip() for item in args.categories.split(",") if item.strip()
    ] or None
    async with SessionLocal() as db:
        try:
            result = await discovery.import_google_places(
                db,
                city_name=args.city,
                categories=categories,
                limit_per_category=max(1, min(args.limit, 20)),
                auto_approve=True if args.approve else None,
            )
        except AppError as error:
            print(f"✘ {error.message}")
            return 1

    print(f"\n✔ Import Google Maps — {result['city']['name']}")
    print(f"  publication immédiate : {'oui' if result['autoApproved'] else 'non (PENDING)'}")
    for item in result["created"]:
        print(f"  + {item['name']}  [{item['category']}]  {item['status']}")
    for item in result["refreshed"]:
        print(f"  ~ {item['name']}  [mise à jour]  {item['status']}")
    for item in result["skipped"]:
        print(f"  · {item['name']}  (ignoré : {item['reason']})")
    print(
        f"\n  créés : {result['counts']['created']} · "
        f"mis à jour : {result['counts']['refreshed']} · "
        f"ignorés : {result['counts']['skipped']}"
    )
    if not result["autoApproved"] and result["created"]:
        print(
            "\n  Les fiches sont en attente : validez-les via "
            "PATCH /api/v1/admin/salons/{id}/status  {\"status\":\"APPROVED\"}."
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(asyncio.run(main()))
