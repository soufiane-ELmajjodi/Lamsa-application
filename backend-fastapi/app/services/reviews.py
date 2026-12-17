from __future__ import annotations

from decimal import Decimal, ROUND_HALF_UP

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..errors import conflict, not_found
from ..ids import cuid
from ..models import Booking, BookingStatus, Professional, Review, Salon, User
from ..utils import iso, page_meta, pagination_from
from . import notifications as notifications_service
from .professional_ratings import recalculate_professional_rating


async def recalculate_salon_rating(db: AsyncSession, salon_id: str) -> None:
    row = (
        await db.execute(
            select(func.avg(Review.rating), func.count())
            .select_from(Review)
            .where(Review.salonId == salon_id, Review.isPublished.is_(True))
        )
    ).first()
    average, total = row if row is not None else (None, 0)

    salon = await db.scalar(select(Salon).where(Salon.id == salon_id))
    if salon is None:
        return
    if average is None:
        salon.ratingAvg = None
        salon.ratingCount = 0
    else:
        salon.ratingAvg = Decimal(str(average)).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
        salon.ratingCount = int(total)


async def create_review(
    db: AsyncSession, client_id: str, salon_id_or_slug: str, booking_id: str, rating: int, comment
) -> dict:  # noqa: ANN001
    salon_id = await db.scalar(
        select(Salon.id).where(
            (Salon.id == salon_id_or_slug) | (Salon.slug == salon_id_or_slug)
        )
    )
    if salon_id is None:
        raise not_found("Salon introuvable.")

    booking = await db.scalar(
        select(Booking).where(
            Booking.id == booking_id,
            Booking.clientId == client_id,
            Booking.salonId == salon_id,
        )
    )
    if booking is None:
        raise not_found("Réservation introuvable pour ce salon.")
    if booking.status != BookingStatus.COMPLETED:
        raise conflict("Vous pourrez laisser un avis après la prestation.")
    existing = await db.scalar(select(Review.id).where(Review.bookingId == booking.id))
    if existing is not None:
        raise conflict("Vous avez déjà laissé un avis pour cette réservation.")

    review = Review(
        id=cuid(),
        salonId=salon_id,
        clientId=client_id,
        bookingId=booking.id,
        professionalId=booking.professionalId,
        rating=rating,
        comment=comment,
    )
    db.add(review)
    await db.flush()
    await recalculate_salon_rating(db, salon_id)
    if review.professionalId:
        await recalculate_professional_rating(db, review.professionalId)

    # Notify the salon owner and the reviewed professional (never the author).
    salon = (
        await db.execute(
            select(Salon.name, Salon.ownerId).where(Salon.id == salon_id)
        )
    ).first()
    client_name = (
        await db.scalar(select(User.fullName).where(User.id == client_id))
        or "Un client"
    )
    professional_user_id = None
    professional_name = None
    if booking.professionalId:
        professional = (
            await db.execute(
                select(Professional.userId, Professional.displayName).where(
                    Professional.id == booking.professionalId
                )
            )
        ).first()
        if professional is not None:
            professional_user_id = professional.userId
            professional_name = professional.displayName

    salon_name = salon.name if salon is not None else "le salon"
    owner_id = salon.ownerId if salon is not None else None
    recipients = {owner_id, professional_user_id} - {None, client_id}
    rows = []
    for user_id in recipients:
        if professional_user_id == user_id and user_id != owner_id:
            title = "Nouvel avis sur votre prestation"
            body = f"{client_name} vous a attribué {rating}★."
        else:
            target = professional_name or salon_name
            title = "Nouvel avis client"
            body = f"{client_name} a laissé {rating}★ à {target}."
        rows.append(
            await notifications_service.add(
                db,
                user_id,
                type=notifications_service.REVIEW,
                title=title,
                body=body,
                reference_id=review.id,
                data={
                    "reviewId": review.id,
                    "salonId": salon_id,
                    "professionalId": booking.professionalId,
                    "rating": rating,
                },
            )
        )

    await db.commit()
    await db.refresh(review)
    await notifications_service.broadcast(db, rows)
    return {
        "id": review.id,
        "rating": review.rating,
        "comment": review.comment,
        "createdAt": iso(review.createdAt),
        "professionalId": review.professionalId,
    }


async def list_client_reviews(
    db: AsyncSession, client_id: str, page: int, limit: int
) -> dict:
    page, limit, skip = pagination_from(page, limit)
    total = (
        await db.scalar(
            select(func.count()).select_from(Review).where(Review.clientId == client_id)
        )
        or 0
    )
    rows = (
        await db.scalars(
            select(Review)
            .options(selectinload(Review.salon))
            .where(Review.clientId == client_id)
            .order_by(Review.createdAt.desc())
            .offset(skip)
            .limit(limit)
        )
    ).all()
    items = [
        {
            "id": row.id,
            "rating": row.rating,
            "comment": row.comment,
            "isPublished": row.isPublished,
            "createdAt": iso(row.createdAt),
            "salon": {
                "id": row.salon.id,
                "name": row.salon.name,
                "slug": row.salon.slug,
                "coverImage": row.salon.coverImage,
            },
        }
        for row in rows
    ]
    return {"items": items, "meta": page_meta(page, limit, int(total))}
