"""Client ⇄ salon messaging.

Security: every endpoint resolves the conversation and checks that the caller
is the client, the salon owner (or admin) or a professional of that salon;
anything else is answered with a 404 so existence is not leaked.
"""

from __future__ import annotations

from datetime import datetime, timezone
from typing import Optional

from sqlalchemy import func, or_, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..errors import bad_request, forbidden, not_found
from ..ids import cuid
from ..models import (
    Booking,
    Conversation,
    Message,
    Professional,
    Role,
    Salon,
    User,
)
from ..timeutil import now_utc
from ..utils import iso
from . import notifications as notifications_service
from .realtime import chat_hub
from .visibility import salon_is_public


def _message_status(message: Message) -> str:
    return "read" if message.readAt is not None else "sent"


def _message_event(message: Message) -> dict:
    """Viewer-neutral payload pushed over the WebSocket."""
    return {
        "id": message.id,
        "conversationId": message.conversationId,
        "senderId": message.senderId,
        "body": message.body,
        "createdAt": iso(message.createdAt),
        "readAt": iso(message.readAt),
        "status": _message_status(message),
    }


def _message_dto(message: Message, user_id: str) -> dict:
    return {
        **_message_event(message),
        "mine": message.senderId == user_id,
    }


async def _load_conversation(db: AsyncSession, conversation_id: str) -> Conversation:
    conversation = await db.scalar(
        select(Conversation)
        .options(
            selectinload(Conversation.salon).selectinload(Salon.city),
            selectinload(Conversation.client),
            selectinload(Conversation.professional),
            selectinload(Conversation.messages),
        )
        .where(Conversation.id == conversation_id)
    )
    if conversation is None:
        raise not_found("Conversation introuvable.")
    return conversation


async def _professional_for(
    db: AsyncSession, user: User
) -> Optional[Professional]:
    return await db.scalar(
        select(Professional).where(Professional.userId == user.id)
    )


def _can_access(
    conversation: Conversation,
    user: User,
    professional: Optional[Professional],
) -> bool:
    if user.role == Role.ADMIN:
        return True
    if conversation.clientId == user.id:
        return True
    if conversation.salon.ownerId == user.id:
        return True
    if professional is not None and professional.salonId == conversation.salonId:
        return conversation.professionalId in (None, professional.id)
    return False


async def _require_access(
    db: AsyncSession, conversation_id: str, user: User
) -> Conversation:
    conversation = await _load_conversation(db, conversation_id)
    professional = await _professional_for(db, user)
    if not _can_access(conversation, user, professional):
        raise not_found("Conversation introuvable.")
    return conversation


async def _participant_ids(
    db: AsyncSession, conversation: Conversation
) -> set[str]:
    """Everyone who may receive realtime events for this thread.

    When no professional is assigned, every active professional of the salon is
    included so the first available one can answer.
    """
    ids = {conversation.clientId, conversation.salon.ownerId}
    if conversation.professional is not None:
        if conversation.professional.userId:
            ids.add(conversation.professional.userId)
    else:
        rows = await db.scalars(
            select(Professional.userId).where(
                Professional.salonId == conversation.salonId,
                Professional.isActive.is_(True),
            )
        )
        ids.update(user_id for user_id in rows if user_id)
    return ids


async def _broadcast(
    db: AsyncSession, conversation: Conversation, payload: dict
) -> None:
    await chat_hub.send_to_users(
        await _participant_ids(db, conversation), payload
    )


async def _add_message_notifications(
    db: AsyncSession,
    conversation: Conversation,
    sender: User,
    message: Message,
) -> list:
    """Alert every other participant; one unread alert per thread."""
    recipients = await _participant_ids(db, conversation)
    recipients.discard(sender.id)
    preview = message.body.strip()
    if len(preview) > 120:
        preview = preview[:117] + "…"
    rows = []
    for user_id in recipients:
        rows.append(
            await notifications_service.add(
                db,
                user_id,
                type=notifications_service.MESSAGE,
                title=f"Nouveau message de {sender.fullName}",
                body=preview,
                reference_id=conversation.id,
                data={
                    "conversationId": conversation.id,
                    "senderId": sender.id,
                    "senderName": sender.fullName,
                },
                collapse=True,
            )
        )
    return rows


async def _mark_read(
    db: AsyncSession, conversation: Conversation, reader_id: str
) -> Optional[datetime]:
    """Mark every incoming message read and tell the sender instantly."""
    notifications_cleared = await notifications_service.mark_message_notifications_read(
        db, reader_id, conversation.id
    )
    senders = (
        await db.scalars(
            select(Message.senderId)
            .where(
                Message.conversationId == conversation.id,
                Message.senderId != reader_id,
                Message.readAt.is_(None),
            )
            .distinct()
        )
    ).all()
    if not senders:
        if notifications_cleared:
            await db.commit()
            count = await notifications_service.unread_count(db, reader_id)
            await notifications_service.broadcast_read(reader_id, count)
        return None

    read_at = now_utc()
    await db.execute(
        update(Message)
        .where(
            Message.conversationId == conversation.id,
            Message.senderId != reader_id,
            Message.readAt.is_(None),
        )
        .values(readAt=read_at)
    )
    await db.commit()
    await _broadcast(
        db,
        conversation,
        {
            "type": "message.read",
            "conversationId": conversation.id,
            "readerId": reader_id,
            "readAt": iso(read_at),
        },
    )
    if notifications_cleared:
        count = await notifications_service.unread_count(db, reader_id)
        await notifications_service.broadcast_read(reader_id, count)
    return read_at


async def _unread_counts(
    db: AsyncSession, conversation_ids: list[str], user_id: str
) -> dict[str, int]:
    if not conversation_ids:
        return {}
    rows = (
        await db.execute(
            select(Message.conversationId, func.count())
            .where(
                Message.conversationId.in_(conversation_ids),
                Message.senderId != user_id,
                Message.readAt.is_(None),
            )
            .group_by(Message.conversationId)
        )
    ).all()
    return {conversation_id: int(count) for conversation_id, count in rows}


def _conversation_dto(
    conversation: Conversation, unread: int
) -> dict:
    last = conversation.messages[-1] if conversation.messages else None
    professional = conversation.professional
    return {
        "id": conversation.id,
        "salon": {
            "id": conversation.salon.id,
            "name": conversation.salon.name,
            "coverImage": conversation.salon.coverImage,
            "city": conversation.salon.city.name,
        },
        "client": {
            "id": conversation.client.id,
            "fullName": conversation.client.fullName,
        },
        "professional": (
            {
                "id": professional.id,
                "displayName": professional.displayName,
            }
            if professional is not None
            else None
        ),
        "lastMessage": (
            {
                "id": last.id,
                "body": last.body,
                "createdAt": iso(last.createdAt),
                "senderId": last.senderId,
                "readAt": iso(last.readAt),
                "status": _message_status(last),
            }
            if last is not None
            else None
        ),
        "unreadCount": unread,
        "updatedAt": iso(conversation.lastMessageAt or conversation.updatedAt),
    }


async def list_conversations(db: AsyncSession, user: User) -> list[dict]:
    statement = (
        select(Conversation)
        .options(
            selectinload(Conversation.salon).selectinload(Salon.city),
            selectinload(Conversation.client),
            selectinload(Conversation.professional),
            selectinload(Conversation.messages),
        )
    )
    if user.role == Role.CLIENT:
        statement = statement.where(Conversation.clientId == user.id)
    elif user.role == Role.ADMIN:
        pass
    elif user.role == Role.SALON_OWNER:
        owned = select(Salon.id).where(Salon.ownerId == user.id)
        statement = statement.where(Conversation.salonId.in_(owned))
    elif user.role == Role.PROFESSIONAL:
        professional = await _professional_for(db, user)
        if professional is None:
            return []
        statement = statement.where(
            Conversation.salonId == professional.salonId,
            or_(
                Conversation.professionalId.is_(None),
                Conversation.professionalId == professional.id,
            ),
        )
    else:
        return []

    rows = (
        await db.scalars(
            statement.order_by(
                Conversation.lastMessageAt.desc().nullslast(),
                Conversation.updatedAt.desc(),
            )
        )
    ).all()
    counts = await _unread_counts(db, [row.id for row in rows], user.id)
    return [_conversation_dto(row, counts.get(row.id, 0)) for row in rows]


async def _provider_salon(
    db: AsyncSession, user: User, salon_id: Optional[str]
) -> Salon:
    if user.role == Role.SALON_OWNER:
        statement = select(Salon).where(Salon.ownerId == user.id)
        if salon_id:
            statement = statement.where(Salon.id == salon_id)
        salon = await db.scalar(statement.order_by(Salon.createdAt.asc()))
        if salon is None:
            raise not_found("Salon introuvable.")
        return salon
    if user.role == Role.PROFESSIONAL:
        professional = await _professional_for(db, user)
        if professional is None:
            raise forbidden("Compte professionnel sans salon.")
        if salon_id and professional.salonId != salon_id:
            raise not_found("Salon introuvable.")
        salon = await db.scalar(
            select(Salon).where(Salon.id == professional.salonId)
        )
        if salon is None:
            raise not_found("Salon introuvable.")
        return salon
    raise forbidden("Votre compte ne peut pas démarrer une conversation.")


async def _validate_salon_professional(
    db: AsyncSession, salon_id: str, professional_id: Optional[str]
) -> None:
    if not professional_id:
        return
    professional = await db.scalar(
        select(Professional).where(
            Professional.id == professional_id,
            Professional.salonId == salon_id,
            Professional.isActive.is_(True),
        )
    )
    if professional is None:
        raise not_found("Professionnel introuvable pour ce salon.")


async def start_conversation(
    db: AsyncSession,
    user: User,
    salon_id: Optional[str],
    professional_id: Optional[str],
    first_message: Optional[str],
    client_id: Optional[str] = None,
) -> dict:
    """Open (or resume) the client ⇄ salon thread.

    Clients start from a salon; professionals start from one of their own
    bookings, which prevents unsolicited messages to arbitrary clients.
    """
    if user.role == Role.CLIENT:
        if not salon_id:
            raise bad_request("Salon requis pour démarrer une conversation.")
        if not await salon_is_public(db, salon_id):
            raise not_found("Salon introuvable.")
        target_client_id = user.id
        target_professional_id = professional_id
        await _validate_salon_professional(db, salon_id, professional_id)
    elif user.role in (Role.SALON_OWNER, Role.PROFESSIONAL):
        if not client_id:
            raise bad_request("Client requis pour démarrer une conversation.")
        salon = await _provider_salon(db, user, salon_id)
        salon_id = salon.id
        client = await db.scalar(
            select(User).where(
                User.id == client_id,
                User.role == Role.CLIENT,
                User.isActive.is_(True),
            )
        )
        if client is None:
            raise not_found("Client introuvable.")
        has_booking = await db.scalar(
            select(Booking.id)
            .where(
                Booking.clientId == client_id,
                Booking.salonId == salon_id,
            )
            .limit(1)
        )
        if has_booking is None:
            raise forbidden(
                "Vous pouvez contacter uniquement les clients ayant réservé "
                "dans votre salon."
            )
        target_client_id = client_id
        if user.role == Role.PROFESSIONAL:
            professional = await _professional_for(db, user)
            target_professional_id = professional.id if professional else None
        else:
            target_professional_id = professional_id
            await _validate_salon_professional(db, salon_id, professional_id)
    else:
        raise forbidden("Votre compte ne peut pas démarrer une conversation.")

    conversation = await db.scalar(
        select(Conversation).where(
            Conversation.clientId == target_client_id,
            Conversation.salonId == salon_id,
        )
    )
    created = conversation is None
    if conversation is None:
        conversation = Conversation(
            id=cuid(),
            clientId=target_client_id,
            salonId=salon_id,
            professionalId=target_professional_id,
        )
        db.add(conversation)
        try:
            await db.flush()
        except IntegrityError:
            await db.rollback()
            conversation = await db.scalar(
                select(Conversation).where(
                    Conversation.clientId == target_client_id,
                    Conversation.salonId == salon_id,
                )
            )
            if conversation is None:
                raise
            created = False

    message: Optional[Message] = None
    if first_message and first_message.strip():
        message = Message(
            id=cuid(),
            conversationId=conversation.id,
            senderId=user.id,
            body=first_message.strip(),
        )
        db.add(message)
        conversation.lastMessageAt = now_utc()

    await db.commit()
    conversation = await _load_conversation(db, conversation.id)
    counts = await _unread_counts(db, [conversation.id], user.id)
    dto = _conversation_dto(conversation, counts.get(conversation.id, 0))
    dto["created"] = created

    if message is not None:
        rows = await _add_message_notifications(db, conversation, user, message)
        await db.commit()
        await db.refresh(message)
        await _broadcast(
            db,
            conversation,
            {
                "type": "message.new",
                "conversationId": conversation.id,
                "message": _message_event(message),
            },
        )
        await notifications_service.broadcast(db, rows)
    return dto


async def list_messages(
    db: AsyncSession,
    user: User,
    conversation_id: str,
    after: Optional[str],
    limit: int,
) -> dict:
    conversation = await _require_access(db, conversation_id, user)

    # Opening the thread (or polling it) acknowledges incoming messages.
    read_at = await _mark_read(db, conversation, user.id)
    if read_at is not None:
        for item in conversation.messages:
            if item.senderId != user.id and item.readAt is None:
                item.readAt = read_at

    statement = select(Message).where(
        Message.conversationId == conversation.id
    )
    if after:
        try:
            instant = datetime.fromisoformat(after.replace("Z", "+00:00"))
            if instant.tzinfo is None:
                instant = instant.replace(tzinfo=timezone.utc)
            statement = statement.where(Message.createdAt > instant)
        except ValueError:
            raise bad_request("Paramètre `after` invalide.")
    statement = statement.order_by(Message.createdAt.asc()).limit(
        max(1, min(limit, 200))
    )
    rows = (await db.scalars(statement)).all()
    return {
        "conversation": _conversation_dto(conversation, 0),
        "messages": [_message_dto(row, user.id) for row in rows],
    }


async def send_message(
    db: AsyncSession, user: User, conversation_id: str, body: str
) -> dict:
    conversation = await _require_access(db, conversation_id, user)
    body = body.strip()
    if not body:
        raise bad_request("Le message est vide.")
    if len(body) > 2000:
        raise bad_request("Message trop long (2000 caractères max).")
    message = Message(
        id=cuid(),
        conversationId=conversation.id,
        senderId=user.id,
        body=body,
    )
    db.add(message)
    conversation.lastMessageAt = now_utc()
    rows = await _add_message_notifications(db, conversation, user, message)
    await db.commit()
    await db.refresh(message)
    await _broadcast(
        db,
        conversation,
        {
            "type": "message.new",
            "conversationId": conversation.id,
            "message": _message_event(message),
        },
    )
    await notifications_service.broadcast(db, rows)
    return _message_dto(message, user.id)


async def mark_read(
    db: AsyncSession, user: User, conversation_id: str
) -> dict:
    conversation = await _require_access(db, conversation_id, user)
    read_at = await _mark_read(db, conversation, user.id)
    return {
        "conversationId": conversation.id,
        "readAt": iso(read_at),
    }
