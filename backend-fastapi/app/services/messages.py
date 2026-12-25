"""Client ⇄ salon messaging.

Security: every endpoint resolves the conversation and checks that the caller
is the client, the salon owner (or admin) or a professional of that salon;
anything else is answered with a 404 so existence is not leaked.
"""

from __future__ import annotations

import re
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import Optional

from sqlalchemy import func, or_, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..config import settings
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


def _attachment_json(message: Message) -> Optional[dict]:
    if not message.attachmentUrl:
        return None
    return {
        "url": message.attachmentUrl,
        "name": message.attachmentName or "fichier",
        "contentType": message.attachmentType or "application/octet-stream",
        "kind": message.attachmentKind or "FILE",
        "size": message.attachmentSize or 0,
    }


def _message_event(message: Message) -> dict:
    """Viewer-neutral payload pushed over the WebSocket."""
    return {
        "id": message.id,
        "conversationId": message.conversationId,
        "senderId": message.senderId,
        "body": message.body,
        "attachment": _attachment_json(message),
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
    # Deactivated staff profiles lose messaging access immediately.
    return await db.scalar(
        select(Professional).where(
            Professional.userId == user.id,
            Professional.isActive.is_(True),
        )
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


async def unread_total(db: AsyncSession, user: User) -> int:
    """Total unread incoming messages across every conversation of the user."""
    statement = select(Conversation.id)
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
            return 0
        statement = statement.where(
            Conversation.salonId == professional.salonId,
            or_(
                Conversation.professionalId.is_(None),
                Conversation.professionalId == professional.id,
            ),
        )
    else:
        return 0
    conversation_ids = statement.subquery()
    count = await db.scalar(
        select(func.count())
        .select_from(Message)
        .where(
            Message.conversationId.in_(select(conversation_ids.c.id)),
            Message.senderId != user.id,
            Message.readAt.is_(None),
        )
    )
    return int(count or 0)


async def unread_total_for_user_id(db: AsyncSession, user_id: str) -> int:
    user = await db.scalar(select(User).where(User.id == user_id))
    if user is None or not user.isActive:
        return 0
    return await unread_total(db, user)


async def _broadcast_unread(
    db: AsyncSession, user_ids: set[str], conversation_id: str
) -> None:
    """Push each user's fresh total unread-message count on their sockets."""
    for user_id in user_ids:
        count = await unread_total_for_user_id(db, user_id)
        await chat_hub.send_to_users(
            [user_id],
            {
                "type": "messages.unread",
                "conversationId": conversation_id,
                "unreadCount": count,
            },
        )


async def _broadcast_recipients_unread(
    db: AsyncSession, conversation: Conversation, sender_id: str
) -> None:
    recipients = await _participant_ids(db, conversation)
    recipients.discard(sender_id)
    await _broadcast_unread(db, recipients, conversation.id)


async def _broadcast_reader_read(
    db: AsyncSession,
    reader_id: str,
    conversation_id: str,
    notifications_cleared: bool,
) -> None:
    """Tell the reader's devices that a thread was read (badges drop to 0)."""
    if notifications_cleared:
        count = await notifications_service.unread_count(db, reader_id)
        await notifications_service.broadcast_read(reader_id, count)
    remaining = await unread_total_for_user_id(db, reader_id)
    await chat_hub.send_to_users(
        [reader_id],
        {
            "type": "messages.unread",
            "conversationId": conversation_id,
            "unreadCount": remaining,
        },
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
    if not preview and message.attachmentUrl:
        preview = _attachment_preview(
            message.attachmentKind, message.attachmentName
        )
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
            await _broadcast_reader_read(
                db, reader_id, conversation.id, notifications_cleared
            )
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
    # Notify the other participants only: echoing this to the reader made the
    # reader's client mark its own outgoing messages as read.
    recipients = await _participant_ids(db, conversation)
    recipients.discard(reader_id)
    await chat_hub.send_to_users(
        recipients,
        {
            "type": "message.read",
            "conversationId": conversation.id,
            "readerId": reader_id,
            "readAt": iso(read_at),
        },
    )
    await _broadcast_reader_read(
        db, reader_id, conversation.id, notifications_cleared
    )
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
                "attachment": _attachment_json(last),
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
        professional: Optional[Professional] = None
        booking_filters = [
            Booking.clientId == client_id,
            Booking.salonId == salon_id,
        ]
        if user.role == Role.PROFESSIONAL:
            professional = await _professional_for(db, user)
            if professional is None:
                raise forbidden("Compte professionnel désactivé ou sans salon.")
            # A professional may only message clients booked with *them*.
            booking_filters.append(Booking.professionalId == professional.id)
        has_booking = await db.scalar(
            select(Booking.id).where(*booking_filters).limit(1)
        )
        if has_booking is None:
            raise forbidden(
                "Vous pouvez contacter uniquement les clients ayant réservé "
                "dans votre salon."
            )
        target_client_id = client_id
        if professional is not None:
            target_professional_id = professional.id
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

    # Reusing an existing thread must respect its professional assignment: a
    # colleague's thread cannot be injected into by another professional.
    if user.role == Role.PROFESSIONAL and conversation.professionalId not in (
        None,
        target_professional_id,
    ):
        raise not_found("Conversation introuvable.")
    if user.role == Role.CLIENT and conversation.professionalId is None:
        if target_professional_id is not None:
            conversation.professionalId = target_professional_id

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
        await _broadcast_recipients_unread(db, conversation, user.id)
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


_IMAGE_ATTACHMENTS = {
    "image/jpeg": (".jpg", "IMAGE"),
    "image/png": (".png", "IMAGE"),
    "image/webp": (".webp", "IMAGE"),
    "image/gif": (".gif", "IMAGE"),
}
_VIDEO_ATTACHMENTS = {
    "video/mp4": (".mp4", "VIDEO"),
    "video/webm": (".webm", "VIDEO"),
    "video/quicktime": (".mov", "VIDEO"),
}
_DOCUMENT_MIME_TYPES = {
    "application/pdf",
    "application/msword",
    "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    "application/vnd.ms-excel",
    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    "application/vnd.ms-powerpoint",
    "application/vnd.openxmlformats-officedocument.presentationml.presentation",
    "text/plain",
    "text/csv",
    "application/zip",
    "application/x-zip-compressed",
    "application/x-rar-compressed",
    "application/vnd.rar",
    "application/x-7z-compressed",
    "application/rtf",
    "text/rtf",
}
# Never serve active content from the uploads origin.
_BLOCKED_EXTENSIONS = {
    ".html",
    ".htm",
    ".xhtml",
    ".svg",
    ".svgz",
    ".js",
    ".mjs",
    ".cjs",
    ".css",
    ".xml",
    ".php",
    ".phtml",
    ".exe",
    ".bat",
    ".cmd",
    ".com",
    ".msi",
    ".scr",
    ".ps1",
    ".vbs",
    ".jar",
    ".sh",
    ".app",
    ".dmg",
    ".apk",
}
_BLOCKED_MIME_TYPES = {
    "text/html",
    "application/xhtml+xml",
    "image/svg+xml",
    "text/javascript",
    "application/javascript",
    "text/css",
    "application/xml",
    "text/xml",
}
_SAFE_SUFFIX = re.compile(r"^\.[a-z0-9]{1,8}$")


def _attachment_meta(
    content_type: Optional[str], filename: str
) -> tuple[str, str, str]:
    """Return (stored extension, kind, served content type)."""
    mime = (content_type or "").split(";")[0].strip().lower()
    suffix = Path(filename or "").suffix.lower()
    if not _SAFE_SUFFIX.match(suffix or ""):
        suffix = ""
    if mime in _IMAGE_ATTACHMENTS:
        ext, kind = _IMAGE_ATTACHMENTS[mime]
        return ext, kind, mime
    if mime in _VIDEO_ATTACHMENTS:
        ext, kind = _VIDEO_ATTACHMENTS[mime]
        return ext, kind, mime
    if mime in _BLOCKED_MIME_TYPES or suffix in _BLOCKED_EXTENSIONS:
        raise bad_request("Ce type de fichier n’est pas autorisé.")
    if mime == "application/pdf" or suffix == ".pdf":
        return ".pdf", "PDF", "application/pdf"
    # Fall back to the extension for images/videos when the MIME is generic.
    for ext, kind in _IMAGE_ATTACHMENTS.values():
        if suffix == ext and mime in ("", "application/octet-stream"):
            safe_mime = next(
                key for key, value in _IMAGE_ATTACHMENTS.items() if value[0] == ext
            )
            return ext, kind, safe_mime
    for ext, kind in _VIDEO_ATTACHMENTS.values():
        if suffix == ext and mime in ("", "application/octet-stream"):
            safe_mime = next(
                key for key, value in _VIDEO_ATTACHMENTS.items() if value[0] == ext
            )
            return ext, kind, safe_mime
    stored_type = mime if mime in _DOCUMENT_MIME_TYPES else "application/octet-stream"
    return suffix or ".bin", "FILE", stored_type


def _attachment_preview(kind: Optional[str], name: Optional[str]) -> str:
    label = {
        "IMAGE": "Photo",
        "VIDEO": "Vidéo",
        "PDF": "PDF",
    }.get((kind or "").upper(), "Fichier")
    clean = (name or "").strip()
    return f"[{label}] {clean}".strip()


def _attachment_max_mb(kind: str) -> int:
    if kind == "VIDEO":
        return settings.MAX_VIDEO_UPLOAD_MB
    if kind == "IMAGE":
        return settings.MAX_UPLOAD_MB
    return settings.MAX_FILE_UPLOAD_MB


async def send_attachment(
    db: AsyncSession,
    user: User,
    conversation_id: str,
    data: bytes,
    content_type: Optional[str],
    filename: str,
    caption: Optional[str] = None,
) -> dict:
    conversation = await _require_access(db, conversation_id, user)
    text = (caption or "").strip()
    if len(text) > 2000:
        raise bad_request("Message trop long (2000 caractères max).")
    if not data:
        raise bad_request("Le fichier est vide.")
    extension, kind, stored_type = _attachment_meta(content_type, filename)
    max_mb = _attachment_max_mb(kind)
    if len(data) > max_mb * 1024 * 1024:
        raise bad_request(f"Le fichier dépasse {max_mb} Mo.")
    display_name = (Path(filename or "fichier").name.strip() or "fichier")[:255]

    folder = settings.upload_path / "messages" / conversation.id
    folder.mkdir(parents=True, exist_ok=True)
    stored_name = f"{uuid.uuid4().hex}{extension}"
    (folder / stored_name).write_bytes(data)

    message = Message(
        id=cuid(),
        conversationId=conversation.id,
        senderId=user.id,
        body=text,
        attachmentUrl=f"/uploads/messages/{conversation.id}/{stored_name}",
        attachmentName=display_name,
        attachmentType=stored_type,
        attachmentKind=kind,
        attachmentSize=len(data),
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
    await _broadcast_recipients_unread(db, conversation, user.id)
    return _message_dto(message, user.id)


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
    await _broadcast_recipients_unread(db, conversation, user.id)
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
