"""Unified notification center: bookings, messages, reviews and subscriptions."""

from __future__ import annotations

from typing import Optional

from sqlalchemy import func, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from ..errors import not_found
from ..ids import cuid
from ..models import Notification
from ..timeutil import now_utc
from ..utils import iso, pagination_from
from .realtime import chat_hub

MESSAGE = "message"
BOOKING_CREATED = "booking_created"
BOOKING_CONFIRMED = "booking_confirmed"
BOOKING_REFUSED = "booking_refused"
BOOKING_MODIFIED = "booking_modified"
REVIEW = "review"
SUBSCRIPTION = "subscription"
SUBSCRIPTION_ACTIVE = "subscription_active"


def notification_json(row: Notification) -> dict:
    return {
        "id": row.id,
        "type": row.type,
        "title": row.title,
        "body": row.body,
        "referenceId": row.referenceId,
        "data": row.data or {},
        "isRead": row.isRead,
        "createdAt": iso(row.createdAt),
        "readAt": iso(row.readAt),
    }


async def unread_count(db: AsyncSession, user_id: str) -> int:
    return int(
        await db.scalar(
            select(func.count())
            .select_from(Notification)
            .where(
                Notification.userId == user_id,
                Notification.isRead.is_(False),
            )
        )
        or 0
    )


async def add(
    db: AsyncSession,
    user_id: str,
    *,
    type: str,
    title: str,
    body: str,
    reference_id: Optional[str] = None,
    data: Optional[dict] = None,
    collapse: bool = False,
) -> Notification:
    """Queue a notification in the current transaction.

    ``collapse`` keeps at most one unread message notification per thread and
    refreshes its content instead of flooding the center.
    """
    if collapse and reference_id:
        existing = await db.scalar(
            select(Notification)
            .where(
                Notification.userId == user_id,
                Notification.type == type,
                Notification.referenceId == reference_id,
                Notification.isRead.is_(False),
            )
            .order_by(Notification.createdAt.desc())
            .limit(1)
        )
        if existing is not None:
            existing.title = title
            existing.body = body
            existing.data = data
            existing.createdAt = now_utc()
            return existing

    row = Notification(
        id=cuid(),
        userId=user_id,
        type=type,
        title=title,
        body=body,
        referenceId=reference_id,
        data=data,
    )
    db.add(row)
    return row


async def broadcast(db: AsyncSession, rows: list[Notification]) -> None:
    """Push freshly committed notifications with the recipient's unread count."""
    if not rows:
        return
    by_user: dict[str, list[Notification]] = {}
    for row in rows:
        if row.userId not in by_user:
            by_user[row.userId] = []
        by_user[row.userId].append(row)
    for user_id, items in by_user.items():
        count = await unread_count(db, user_id)
        for row in items:
            await chat_hub.send_to_users(
                [user_id],
                {
                    "type": "notification.new",
                    "notification": notification_json(row),
                    "unreadCount": count,
                },
            )


async def broadcast_read(
    user_id: str,
    unread_count_value: int,
    notification_id: Optional[str] = None,
) -> None:
    await chat_hub.send_to_users(
        [user_id],
        {
            "type": "notification.read",
            "unreadCount": unread_count_value,
            "notificationId": notification_id,
        },
    )


async def list_notifications(
    db: AsyncSession, user_id: str, page: int, limit: int
) -> dict:
    page, limit, skip = pagination_from(page, limit)
    total = (
        await db.scalar(
            select(func.count())
            .select_from(Notification)
            .where(Notification.userId == user_id)
        )
        or 0
    )
    rows = (
        await db.scalars(
            select(Notification)
            .where(Notification.userId == user_id)
            .order_by(Notification.createdAt.desc())
            .offset(skip)
            .limit(limit)
        )
    ).all()
    return {
        "items": [notification_json(row) for row in rows],
        "page": page,
        "limit": limit,
        "total": int(total),
        "unread": await unread_count(db, user_id),
    }


async def mark_read(
    db: AsyncSession, user_id: str, notification_id: str
) -> dict:
    row = await db.scalar(
        select(Notification).where(
            Notification.id == notification_id,
            Notification.userId == user_id,
        )
    )
    if row is None:
        raise not_found("Notification introuvable.")
    if not row.isRead:
        row.isRead = True
        row.readAt = now_utc()
        await db.commit()
    count = await unread_count(db, user_id)
    await broadcast_read(user_id, count, row.id)
    return {"notification": notification_json(row), "unreadCount": count}


async def mark_all_read(db: AsyncSession, user_id: str) -> dict:
    result = await db.execute(
        update(Notification)
        .where(
            Notification.userId == user_id,
            Notification.isRead.is_(False),
        )
        .values(isRead=True, readAt=now_utc())
    )
    await db.commit()
    await broadcast_read(user_id, 0)
    return {"read": int(result.rowcount or 0), "unreadCount": 0}


async def mark_many_read(
    db: AsyncSession, user_id: str, ids: list[str]
) -> dict:
    """Mark the consulted notifications read; history rows are kept."""
    clean_ids = [item for item in dict.fromkeys(ids) if item]
    if not clean_ids:
        return {"read": 0, "unreadCount": await unread_count(db, user_id)}
    result = await db.execute(
        update(Notification)
        .where(
            Notification.userId == user_id,
            Notification.id.in_(clean_ids),
            Notification.isRead.is_(False),
        )
        .values(isRead=True, readAt=now_utc())
    )
    await db.commit()
    count = await unread_count(db, user_id)
    if result.rowcount:
        await broadcast_read(user_id, count)
    return {"read": int(result.rowcount or 0), "unreadCount": count}


async def mark_message_notifications_read(
    db: AsyncSession, user_id: str, conversation_id: str
) -> bool:
    """Called when a conversation is opened; clears its message alerts.

    The caller owns the transaction and commits.
    """
    result = await db.execute(
        update(Notification)
        .where(
            Notification.userId == user_id,
            Notification.type == MESSAGE,
            Notification.referenceId == conversation_id,
            Notification.isRead.is_(False),
        )
        .values(isRead=True, readAt=now_utc())
    )
    return bool(result.rowcount)
