from __future__ import annotations

import logging
from typing import Annotated, Optional

from fastapi import (
    APIRouter,
    Depends,
    File,
    Form,
    Path,
    Query,
    UploadFile,
    WebSocket,
    WebSocketDisconnect,
)
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from ..config import settings
from ..db import SessionLocal, get_db
from ..deps import get_current_user
from ..errors import AppError, bad_request
from ..verification import is_user_verified
from ..models import User
from ..schemas.messages import SendMessageIn, StartConversationIn
from ..services import messages as messages_service
from ..services.realtime import chat_hub, ws_tickets
from ..utils import data_response

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/conversations", tags=["Messages"])
ws_router = APIRouter(tags=["Messages"])


@router.get("")
async def my_conversations(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await messages_service.list_conversations(db, user))


@router.post("", status_code=201)
async def start_conversation(
    payload: StartConversationIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await messages_service.start_conversation(
            db,
            user,
            payload.salonId,
            payload.professionalId,
            payload.message,
            payload.clientId,
        )
    )


@router.post("/ws-ticket")
async def websocket_ticket(
    user: User = Depends(get_current_user),
) -> dict:
    """Short-lived, single-use ticket for /api/v1/ws/chat."""
    return data_response({"ticket": ws_tickets.issue(user.id), "expiresIn": 60})


@router.get("/unread-count")
async def unread_messages_count(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        {"unreadCount": await messages_service.unread_total(db, user)}
    )


@router.post("/{conversation_id}/read")
async def mark_read(
    conversation_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await messages_service.mark_read(db, user, conversation_id)
    )


@router.get("/{conversation_id}/messages")
async def conversation_messages(
    conversation_id: Annotated[str, Path(min_length=1)],
    after: Optional[str] = Query(default=None),
    limit: int = Query(default=100, ge=1, le=200),
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await messages_service.list_messages(
            db, user, conversation_id, after, limit
        )
    )


@router.post("/{conversation_id}/messages", status_code=201)
async def send_message(
    conversation_id: Annotated[str, Path(min_length=1)],
    payload: SendMessageIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await messages_service.send_message(
            db, user, conversation_id, payload.body
        )
    )


@router.post("/{conversation_id}/attachments", status_code=201)
async def send_attachment(
    conversation_id: Annotated[str, Path(min_length=1)],
    file: Annotated[UploadFile, File()],
    body: Annotated[Optional[str], Form()] = None,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    # Bounded read: never buffer more than the largest allowed file (+1 byte
    # to detect an oversized upload) before validation.
    limit = max(
        settings.MAX_VIDEO_UPLOAD_MB,
        settings.MAX_FILE_UPLOAD_MB,
        settings.MAX_UPLOAD_MB,
    ) * 1024 * 1024
    chunks: list[bytes] = []
    total = 0
    while True:
        chunk = await file.read(1024 * 1024)
        if not chunk:
            break
        total += len(chunk)
        if total > limit:
            raise bad_request("Le fichier est trop volumineux.")
        chunks.append(chunk)
    data = b"".join(chunks)
    return data_response(
        await messages_service.send_attachment(
            db,
            user,
            conversation_id,
            data,
            file.content_type,
            file.filename or "fichier",
            body,
        )
    )


@ws_router.websocket("/ws/chat")
async def chat_websocket(websocket: WebSocket) -> None:
    """Realtime inbox: message pushes and read receipts.

    Auth uses a one-time ticket (never the JWT) so tokens do not end up in
    proxy/access logs. Every event re-checks conversation membership.
    """
    user_id = ws_tickets.consume(websocket.query_params.get("ticket"))
    if not user_id:
        await websocket.close(code=4401)
        return

    async with SessionLocal() as db:
        user = await db.scalar(select(User).where(User.id == user_id))
        if (
            user is None
            or not user.isActive
            or (
                settings.AUTH_REQUIRE_EMAIL_VERIFICATION
                and not is_user_verified(user)
            )
        ):
            await websocket.close(code=4403)
            return

    await websocket.accept()
    await chat_hub.register(user_id, websocket)
    try:
        while True:
            try:
                payload = await websocket.receive_json()
            except ValueError:
                await websocket.send_json(
                    {
                        "type": "error",
                        "code": "VALIDATION_ERROR",
                        "message": "Événement invalide.",
                    }
                )
                continue
            if not isinstance(payload, dict):
                continue

            event = payload.get("type")
            if event == "ping":
                await websocket.send_json({"type": "pong"})
                continue

            async with SessionLocal() as db:
                user = await db.scalar(
                    select(User).where(User.id == user_id)
                )
                if user is None or not user.isActive:
                    await websocket.close(code=4403)
                    break
                try:
                    if event == "read":
                        conversation_id = payload.get("conversationId")
                        if not isinstance(conversation_id, str) or not conversation_id:
                            await websocket.send_json(
                                {
                                    "type": "error",
                                    "code": "VALIDATION_ERROR",
                                    "message": "Conversation invalide.",
                                }
                            )
                            continue
                        await messages_service.mark_read(
                            db, user, conversation_id
                        )
                    elif event == "message.send":
                        conversation_id = payload.get("conversationId")
                        body = payload.get("body")
                        if (
                            not isinstance(conversation_id, str)
                            or not conversation_id
                            or not isinstance(body, str)
                        ):
                            await websocket.send_json(
                                {
                                    "type": "error",
                                    "code": "VALIDATION_ERROR",
                                    "message": "Message invalide.",
                                }
                            )
                            continue
                        message = await messages_service.send_message(
                            db, user, conversation_id, body
                        )
                        await websocket.send_json(
                            {
                                "type": "message.ack",
                                "clientId": payload.get("clientId"),
                                "message": message,
                            }
                        )
                    else:
                        await websocket.send_json(
                            {
                                "type": "error",
                                "code": "UNKNOWN_EVENT",
                                "message": "Événement inconnu.",
                            }
                        )
                except AppError as error:
                    await websocket.send_json(
                        {
                            "type": "error",
                            "code": error.code,
                            "message": error.message,
                        }
                    )
                except Exception:
                    logger.exception("Chat socket event failed")
                    await websocket.send_json(
                        {
                            "type": "error",
                            "code": "INTERNAL_ERROR",
                            "message": "Une erreur est survenue.",
                        }
                    )
    except WebSocketDisconnect:
        pass
    except Exception:
        logger.debug("Chat socket closed unexpectedly", exc_info=True)
    finally:
        await chat_hub.unregister(user_id, websocket)
