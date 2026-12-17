import asyncio
from datetime import datetime, timezone
from types import SimpleNamespace

import pytest

from app.errors import AppError
from app.models import Message, Role
from app.services.messages import _can_access, _message_dto, start_conversation
from app.services.realtime import TicketStore


def _message(read_at=None) -> Message:
    return Message(
        id="message-1",
        conversationId="conversation-1",
        senderId="client-1",
        body="Bonjour",
        createdAt=datetime(2026, 12, 3, 10, 0, tzinfo=timezone.utc),
        readAt=read_at,
    )


def test_message_dto_exposes_sent_status():
    dto = _message_dto(_message(), "client-1")
    assert dto["mine"] is True
    assert dto["status"] == "sent"
    assert dto["readAt"] is None


def test_message_dto_exposes_read_status_for_recipient():
    read_at = datetime(2026, 12, 3, 10, 5, tzinfo=timezone.utc)
    dto = _message_dto(_message(read_at), "professional-user-1")
    assert dto["mine"] is False
    assert dto["status"] == "read"
    assert dto["readAt"] is not None


def _conversation(professional_id="professional-1"):
    return SimpleNamespace(
        clientId="client-1",
        salonId="salon-1",
        professionalId=professional_id,
        salon=SimpleNamespace(ownerId="owner-1"),
    )


def _user(user_id: str, role=Role.PROFESSIONAL):
    return SimpleNamespace(id=user_id, role=role)


def test_conversation_access_is_limited_to_participants():
    conversation = _conversation()
    assigned = SimpleNamespace(id="professional-1", salonId="salon-1")
    colleague = SimpleNamespace(id="professional-2", salonId="salon-1")

    assert _can_access(conversation, _user("client-1", Role.CLIENT), None)
    assert _can_access(conversation, _user("owner-1", Role.SALON_OWNER), None)
    assert _can_access(
        conversation, _user("professional-user-1"), assigned
    )
    assert not _can_access(
        conversation, _user("professional-user-2"), colleague
    )
    assert not _can_access(conversation, _user("stranger-1", Role.CLIENT), None)


def test_unassigned_thread_is_open_to_salon_professionals():
    conversation = _conversation(professional_id=None)
    colleague = SimpleNamespace(id="professional-2", salonId="salon-1")
    outsider = SimpleNamespace(id="professional-3", salonId="salon-2")

    assert _can_access(conversation, _user("professional-user-2"), colleague)
    assert not _can_access(conversation, _user("professional-user-3"), outsider)


def test_websocket_tickets_are_single_use_and_expire():
    store = TicketStore(ttl_seconds=60)
    ticket = store.issue("user-1")
    assert store.consume(ticket) == "user-1"
    assert store.consume(ticket) is None
    assert store.consume(None) is None

    expired = TicketStore(ttl_seconds=-1)
    expired_ticket = expired.issue("user-1")
    assert expired.consume(expired_ticket) is None


def test_client_must_provide_a_salon():
    async def attempt() -> None:
        with pytest.raises(AppError) as error:
            await start_conversation(
                None, _user("client-1", Role.CLIENT), None, None, None
            )
        assert error.value.status == 400

    asyncio.run(attempt())


def test_professional_must_provide_a_client():
    async def attempt() -> None:
        with pytest.raises(AppError) as error:
            await start_conversation(
                None, _user("professional-user-1"), "salon-1", None, None
            )
        assert error.value.status == 400

    asyncio.run(attempt())


def test_admin_cannot_start_a_conversation():
    async def attempt() -> None:
        with pytest.raises(AppError) as error:
            await start_conversation(
                None, _user("admin-1", Role.ADMIN), "salon-1", None, None
            )
        assert error.value.status == 403

    asyncio.run(attempt())
