"""Demo seed for the FastAPI backend — same data as backend/prisma/seed.ts.

Usage (from backend-fastapi/):
    .venv/bin/python scripts/seed.py

Refuses to run when NODE_ENV=production. Demo password: SEED_DEMO_PASSWORD or
"Demo1234!". The optional admin is created only when SEED_ADMIN_EMAIL and
SEED_ADMIN_PASSWORD (>= 12 chars) are set.
"""

from __future__ import annotations

import asyncio
import os
import pathlib
import sys
import unicodedata
from datetime import datetime, timedelta, timezone
from decimal import Decimal

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))

from sqlalchemy import delete, func, select  # noqa: E402

from app.config import settings  # noqa: E402
from app.db import SessionLocal  # noqa: E402
from app.ids import cuid  # noqa: E402
from app.models import (  # noqa: E402
    Audience,
    Booking,
    BookingStatus,
    Category,
    City,
    OpeningHour,
    Professional,
    Review,
    Role,
    Salon,
    SalonImage,
    SalonStatus,
    Service,
    User,
)
from app.security import hash_password  # noqa: E402
from app.services.professional_ratings import recalculate_professional_rating  # noqa: E402
from app.services.reviews import recalculate_salon_rating  # noqa: E402


def slugify(value: str) -> str:
    normalized = unicodedata.normalize("NFD", value)
    stripped = "".join(ch for ch in normalized if unicodedata.category(ch) != "Mn")
    return (
        "".join(ch if ch.isalnum() else "-" for ch in stripped.lower())
        .replace("-", "-")
        .strip("-")
    )


def demo_image(seed: str) -> str:
    return f"https://picsum.photos/seed/{seed}/1200/800"


CITIES = [
    ("Casablanca", "Casablanca-Settat", 33.5731, -7.5898),
    ("Rabat", "Rabat-Salé-Kénitra", 34.0209, -6.8416),
    ("Marrakech", "Marrakech-Safi", 31.6295, -7.9811),
    ("Agadir", "Souss-Massa", 30.4278, -9.5981),
    ("Tanger", "Tanger-Tétouan-Al Hoceïma", 35.7595, -5.834),
    ("Fès", "Fès-Meknès", 34.0331, -5.0003),
    ("Meknès", "Fès-Meknès", 33.8935, -5.5473),
    ("Oujda", "Oriental", 34.6814, -1.9086),
    ("Kénitra", "Rabat-Salé-Kénitra", 34.261, -6.5802),
    ("Tétouan", "Tanger-Tétouan-Al Hoceïma", 35.5785, -5.3684),
]

CATEGORIES = [
    ("Coupe", "content_cut", Audience.ALL, 1),
    ("Barbe", "face_retouching_natural", Audience.MEN, 2),
    ("Coiffure femme", "face_3", Audience.WOMEN, 3),
    ("Coloration", "palette", Audience.ALL, 4),
    ("Soins visage", "spa", Audience.ALL, 5),
    ("Massage", "self_improvement", Audience.ALL, 6),
    ("Onglerie", "brush", Audience.WOMEN, 7),
    ("Épilation", "auto_fix_high", Audience.WOMEN, 8),
]

USERS = [
    ("salma@demo.lhla9.ma", "Salma Bennani (démo)", Role.SALON_OWNER, "+212600000001"),
    ("amine@demo.lhla9.ma", "Amine El Kabbaj (démo)", Role.SALON_OWNER, "+212600000002"),
    ("hicham@demo.lhla9.ma", "Hicham Tazi (démo)", Role.SALON_OWNER, "+212600000003"),
    ("yasmine@demo.lhla9.ma", "Yasmine Ait Baha (démo)", Role.CLIENT, "+212600000004"),
    ("omar@demo.lhla9.ma", "Omar Idrissi (démo)", Role.CLIENT, "+212600000005"),
    ("lina@demo.lhla9.ma", "Lina Cherkaoui (démo)", Role.CLIENT, "+212600000006"),
]

SALONS = [
    {
        "slug": "fauteuil-or-casablanca",
        "owner": "salma@demo.lhla9.ma",
        "name": "Le Fauteuil d’Or (démo)",
        "description": "Barbershop de démonstration à Gauthier : dégradés nets, barbe soignée, ambiance fauteuil vintage. Établissement fictif créé pour l’application.",
        "address": "12 rue Jean Jaurès",
        "district": "Gauthier",
        "city": "Casablanca",
        "latitude": 33.5899,
        "longitude": -7.6323,
        "phone": "+212600000001",
        "audience": Audience.MEN,
        "status": SalonStatus.APPROVED,
        "cover": demo_image("lhla9-barbershop-1"),
        "services": [
            ("Dégradé classique", 80, 30, "Coupe", Audience.MEN),
            ("Coupe + barbe", 130, 45, "Barbe", Audience.MEN),
            ("Coupe enfant", 60, 25, "Coupe", Audience.ALL),
        ],
        "reviews": [
            ("yasmine@demo.lhla9.ma", 5, "Dégradé impeccable, accueil très sympa. (avis de démonstration)"),
            ("omar@demo.lhla9.ma", 4, "Bon service, un peu d’attente le samedi. (avis de démonstration)"),
        ],
    },
    {
        "slug": "studio-lhla9-casablanca",
        "owner": "salma@demo.lhla9.ma",
        "name": "Studio Lhla9 (démo)",
        "description": "Studio mixte de démonstration : coupe, brushing et coloration. Salon fictif utilisé pour illustrer la fiche établissement.",
        "address": "45 boulevard Anfa",
        "district": "Anfa",
        "city": "Casablanca",
        "latitude": 33.5921,
        "longitude": -7.6688,
        "phone": "+212600000002",
        "audience": Audience.ALL,
        "status": SalonStatus.APPROVED,
        "cover": demo_image("lhla9-studio-2"),
        "services": [
            ("Coupe & brushing", 150, 45, "Coupe", Audience.ALL),
            ("Coloration", 420, 90, "Coloration", Audience.ALL),
            ("Soin visage express", 180, 40, "Soins visage", Audience.ALL),
        ],
        "reviews": [
            ("lina@demo.lhla9.ma", 5, "Coloration réussie, très bon conseil. (avis de démonstration)"),
        ],
    },
    {
        "slug": "maison-beaute-marrakech",
        "owner": "amine@demo.lhla9.ma",
        "name": "Maison Beauté Marrakech (démo)",
        "description": "Centre de beauté de démonstration à Guéliz : soins du visage, massage et onglerie dans un riad contemporain. Établissement fictif.",
        "address": "8 avenue Mohammed V",
        "district": "Guéliz",
        "city": "Marrakech",
        "latitude": 31.6345,
        "longitude": -8.0093,
        "phone": "+212600000003",
        "audience": Audience.WOMEN,
        "status": SalonStatus.APPROVED,
        "cover": demo_image("lhla9-spa-3"),
        "services": [
            ("Massage relaxant", 300, 60, "Massage", Audience.WOMEN),
            ("Manucure complète", 120, 45, "Onglerie", Audience.WOMEN),
            ("Épilation sourcils", 50, 15, "Épilation", Audience.WOMEN),
        ],
        "reviews": [
            ("yasmine@demo.lhla9.ma", 5, "Cadre magnifique et massage parfait. (avis de démonstration)"),
            ("lina@demo.lhla9.ma", 4, "Très bon accueil. (avis de démonstration)"),
        ],
    },
    {
        "slug": "barber-rabat-agdal",
        "owner": "hicham@demo.lhla9.ma",
        "name": "Barber Agdal (démo)",
        "description": "Barbershop de démonstration à Agdal. Salon fictif pour tester la recherche par ville et par catégorie.",
        "address": "3 rue Oued Fès",
        "district": "Agdal",
        "city": "Rabat",
        "latitude": 33.9982,
        "longitude": -6.8498,
        "phone": "+212600000004",
        "audience": Audience.MEN,
        "status": SalonStatus.APPROVED,
        "cover": demo_image("lhla9-barber-4"),
        "services": [
            ("Coupe classique", 70, 30, "Coupe", Audience.MEN),
            ("Taille de barbe", 50, 20, "Barbe", Audience.MEN),
        ],
        "reviews": [
            ("omar@demo.lhla9.ma", 5, "Rapide et soigné. (avis de démonstration)"),
        ],
    },
    {
        "slug": "coiffure-agadir-sud",
        "owner": "hicham@demo.lhla9.ma",
        "name": "Coiffure Agadir Sud (démo)",
        "description": "Salon mixte de démonstration à Talborjt : coupe, brushing et coupe enfant. Établissement fictif.",
        "address": "27 rue de la Foire",
        "district": "Talborjt",
        "city": "Agadir",
        "latitude": 30.4202,
        "longitude": -9.5982,
        "phone": "+212600000005",
        "audience": Audience.ALL,
        "status": SalonStatus.APPROVED,
        "cover": demo_image("lhla9-salon-5"),
        "services": [
            ("Coupe homme", 60, 25, "Coupe", Audience.MEN),
            ("Brushing", 90, 30, "Coiffure femme", Audience.WOMEN),
        ],
        "reviews": [],
    },
    {
        "slug": "spa-tanger-marina",
        "owner": "amine@demo.lhla9.ma",
        "name": "Spa Tanger Marina (démo)",
        "description": "Spa de démonstration en attente de validation : sert à tester le circuit de modération admin. Établissement fictif.",
        "address": "5 place du Grand Socco",
        "district": "Centre",
        "city": "Tanger",
        "latitude": 35.7857,
        "longitude": -5.8136,
        "phone": "+212600000006",
        "audience": Audience.ALL,
        "status": SalonStatus.PENDING,
        "cover": demo_image("lhla9-spa-6"),
        "services": [
            ("Hammam + gommage", 250, 75, "Massage", Audience.ALL),
            ("Massage aux huiles", 350, 60, "Massage", Audience.ALL),
        ],
        "reviews": [],
    },
]


async def main() -> None:
    if settings.is_production:
        raise SystemExit("Seed refusé : NODE_ENV=production.")
    if not settings.DATABASE_URL:
        raise SystemExit("DATABASE_URL is required.")

    demo_password = os.environ.get("SEED_DEMO_PASSWORD", "Demo1234!")
    password_hash = hash_password(demo_password)  # bcrypt cost 12 in this port

    async with SessionLocal() as db:
        # cities
        city_by_slug: dict[str, str] = {}
        for name, region, latitude, longitude in CITIES:
            slug = slugify(name)
            city = await db.scalar(select(City).where(City.slug == slug))
            if city is None:
                city = City(
                    id=cuid(), name=name, slug=slug, region=region,
                    latitude=latitude, longitude=longitude,
                )
                db.add(city)
                await db.flush()
            else:
                city.name, city.region = name, region
                city.latitude, city.longitude = latitude, longitude
            city_by_slug[name] = city.id

        # categories
        category_by_name: dict[str, str] = {}
        for name, icon, audience, position in CATEGORIES:
            slug = slugify(name)
            category = await db.scalar(select(Category).where(Category.slug == slug))
            if category is None:
                category = Category(
                    id=cuid(), name=name, slug=slug, icon=icon,
                    audience=audience, position=position,
                )
                db.add(category)
                await db.flush()
            else:
                category.name, category.icon = name, icon
                category.audience, category.position = audience, position
            category_by_name[name] = category.id

        # users
        users: dict[str, User] = {}
        for email, full_name, role, phone in USERS:
            user = await db.scalar(select(User).where(User.email == email))
            if user is None:
                user = User(
                    id=cuid(), email=email, fullName=full_name, role=role,
                    phone=phone, passwordHash=password_hash,
                )
                db.add(user)
                await db.flush()
            else:
                user.fullName = full_name
            users[email] = user

        await db.commit()

        async with SessionLocal() as tx:
            for draft in SALONS:
                salon = await tx.scalar(select(Salon).where(Salon.slug == draft["slug"]))
                if salon is None:
                    salon = Salon(
                        id=cuid(), slug=draft["slug"], ownerId=users[draft["owner"]].id,
                        name=draft["name"], description=draft["description"],
                        address=draft["address"], district=draft["district"],
                        cityId=city_by_slug[draft["city"]], latitude=draft["latitude"],
                        longitude=draft["longitude"], phone=draft["phone"],
                        coverImage=draft["cover"], audience=draft["audience"],
                        status=draft["status"], timezone="Africa/Casablanca",
                    )
                    tx.add(salon)
                    await tx.flush()
                else:
                    salon.name = draft["name"]
                    salon.description = draft["description"]
                    salon.cityId = city_by_slug[draft["city"]]
                    salon.coverImage = draft["cover"]
                    salon.status = draft["status"]

                await tx.execute(delete(SalonImage).where(SalonImage.salonId == salon.id))
                for position in range(3):
                    tx.add(SalonImage(
                        id=cuid(), salonId=salon.id,
                        url=demo_image(f"{draft['slug']}-{position}"), position=position,
                    ))

                await tx.execute(delete(OpeningHour).where(OpeningHour.salonId == salon.id))
                for day in range(7):
                    tx.add(OpeningHour(
                        id=cuid(), salonId=salon.id, dayOfWeek=day,
                        isClosed=(day == 0), opensAtMinutes=540, closesAtMinutes=1200,
                    ))

                service_by_name: dict[str, Service] = {}
                for name, price, duration, category_name, audience in draft["services"]:
                    service = await tx.scalar(
                        select(Service).where(Service.salonId == salon.id, Service.name == name)
                    )
                    if service is None:
                        service = Service(
                            id=cuid(), salonId=salon.id, name=name,
                            price=Decimal(str(price)), durationMinutes=duration,
                            categoryId=category_by_name.get(category_name),
                            audience=audience,
                        )
                        tx.add(service)
                    else:
                        service.price = Decimal(str(price))
                        service.durationMinutes = duration
                        service.categoryId = category_by_name.get(category_name)
                        service.audience = audience
                    service_by_name[name] = service

                await tx.flush()

                for display_name in ("Sara (démo)", "Karim (démo)"):
                    existing = await tx.scalar(
                        select(Professional.id).where(
                            Professional.salonId == salon.id,
                            Professional.displayName == display_name,
                        )
                    )
                    if existing is None:
                        tx.add(Professional(
                            id=cuid(), salonId=salon.id, displayName=display_name,
                            title="Coiffeur·se", isActive=True,
                        ))
                await tx.flush()
                demo_staff = (
                    await tx.scalars(
                        select(Professional)
                        .where(
                            Professional.salonId == salon.id,
                            Professional.isActive.is_(True),
                        )
                        .order_by(Professional.displayName.asc())
                    )
                ).all()

                # cheapest active service for demo bookings
                cheapest = (
                    await tx.scalars(
                        select(Service)
                        .where(Service.salonId == salon.id, Service.isActive.is_(True))
                        .order_by(Service.price.asc())
                        .limit(1)
                    )
                ).first()

                for index, (client_email, rating, comment) in enumerate(draft["reviews"]):
                    start_at = datetime.now(timezone.utc) - timedelta(days=7)
                    professional = (
                        demo_staff[index % len(demo_staff)] if demo_staff else None
                    )
                    booking = Booking(
                        id=cuid(), clientId=users[client_email].id, salonId=salon.id,
                        serviceId=cheapest.id, startAt=start_at,
                        endAt=start_at + timedelta(minutes=cheapest.durationMinutes),
                        status=BookingStatus.COMPLETED, totalPrice=cheapest.price,
                        professionalId=professional.id if professional else None,
                    )
                    tx.add(booking)
                    await tx.flush()
                    tx.add(Review(
                        id=cuid(), salonId=salon.id, clientId=users[client_email].id,
                        bookingId=booking.id, rating=rating, comment=comment,
                        professionalId=professional.id if professional else None,
                    ))

                if draft["status"] == SalonStatus.APPROVED and cheapest is not None:
                    start_at = datetime.now(timezone.utc) + timedelta(days=2)
                    start_at = start_at.replace(hour=9, minute=0, second=0, microsecond=0)
                    pending = await tx.scalar(
                        select(Booking.id).where(
                            Booking.salonId == salon.id,
                            Booking.status == BookingStatus.PENDING,
                        )
                    )
                    if pending is None:
                        tx.add(Booking(
                            id=cuid(), clientId=users["yasmine@demo.lhla9.ma"].id,
                            salonId=salon.id, serviceId=cheapest.id,
                            startAt=start_at,
                            endAt=start_at + timedelta(minutes=cheapest.durationMinutes),
                            status=BookingStatus.PENDING, totalPrice=cheapest.price,
                            notes="Réservation de démonstration.",
                        ))

                salon.minPrice = cheapest.price if cheapest is not None else None
                await tx.flush()
                await recalculate_salon_rating(tx, salon.id)
                for professional in demo_staff:
                    await recalculate_professional_rating(tx, professional.id)

            admin_email = settings.SEED_ADMIN_EMAIL
            admin_password = settings.SEED_ADMIN_PASSWORD
            admin_created = False
            if admin_email and admin_password:
                if len(admin_password) < 12:
                    raise SystemExit("SEED_ADMIN_PASSWORD doit contenir au moins 12 caractères.")
                admin = await tx.scalar(select(User).where(User.email == admin_email.lower()))
                if admin is None:
                    tx.add(User(
                        id=cuid(), email=admin_email.lower(), fullName="Administrateur Lhla9",
                        role=Role.ADMIN, passwordHash=hash_password(admin_password),
                    ))
                else:
                    admin.role = Role.ADMIN
                admin_created = True

            await tx.commit()

            salon_count = await tx.scalar(select(func.count()).select_from(Salon))
            service_count = await tx.scalar(select(func.count()).select_from(Service))
            booking_count = await tx.scalar(select(func.count()).select_from(Booking))

    print(
        "\n✔ Seed terminé — DONNÉES DE DÉMONSTRATION UNIQUEMENT\n"
        f"  salons      : {salon_count} (dont 1 en attente de validation admin)\n"
        f"  prestations : {service_count}\n"
        f"  réservations: {booking_count}\n\n"
        f"  Comptes de démonstration (mot de passe : {demo_password})\n"
        "    propriétaire : salma@demo.lhla9.ma\n"
        "    client       : yasmine@demo.lhla9.ma\n\n"
        f"  Admin : {'créé' if admin_created else 'non créé (SEED_ADMIN_EMAIL / SEED_ADMIN_PASSWORD)'}\n"
    )


if __name__ == "__main__":
    asyncio.run(main())
