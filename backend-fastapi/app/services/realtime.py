"""In-process realtime chat hub and short-lived WebSocket tickets.

The API runs as a single Uvicorn worker, so an in-memory registry is enough.
For a multi-worker deployment, swap ``ChatHub`` for a Redis pub/sub bridge; the
public surface (register / unregister / send_to_users) stays the same.
"""

from __future__ import annotations

import asyncio
import logging
import secrets
from collections import defaultdict
from datetime import datetime, timedelta, timezone
from typing import Iterable, Optional

from fastapi import WebSocket

logger = logging.getLogger(__name__)


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


class ChatHub:
    """Tracks one WebSocket (or several devices) per signed-in user."""

    def __init__(self) -> None:
        self._connections: dict[str, set[WebSocket]] = defaultdict(set)
        self._lock = asyncio.Lock()

    async def register(self, user_id: str, socket: WebSocket) -> None:
        async with self._lock:
            self._connections[user_id].add(socket)

    async def unregister(self, user_id: str, socket: WebSocket) -> None:
        async with self._lock:
            sockets = self._connections.get(user_id)
            if sockets is None:
                return
            sockets.discard(socket)
            if not sockets:
                self._connections.pop(user_id, None)

    async def send_to_users(
        self, user_ids: Iterable[str], payload: dict
    ) -> None:
        """Best-effort fan-out; a dead socket never breaks the others."""
        targets: list[tuple[str, WebSocket]] = []
        async with self._lock:
            for user_id in set(user_ids):
                for socket in self._connections.get(user_id, ()):
                    targets.append((user_id, socket))
        if not targets:
            return

        results = await asyncio.gather(
            *(socket.send_json(payload) for _, socket in targets),
            return_exceptions=True,
        )
        for (user_id, socket), result in zip(targets, results):
            if isinstance(result, Exception):
                logger.debug("Dropping unreachable chat socket for %s", user_id)
                await self.unregister(user_id, socket)


class TicketStore:
    """One-time, short-lived tickets so JWTs never appear in WebSocket URLs."""

    def __init__(self, ttl_seconds: int = 60) -> None:
        self._ttl = timedelta(seconds=ttl_seconds)
        self._tickets: dict[str, tuple[str, datetime]] = {}

    def issue(self, user_id: str) -> str:
        self._prune()
        ticket = secrets.token_urlsafe(32)
        self._tickets[ticket] = (user_id, _utcnow() + self._ttl)
        return ticket

    def consume(self, ticket: Optional[str]) -> Optional[str]:
        if not ticket:
            return None
        stored = self._tickets.pop(ticket, None)
        if stored is None:
            return None
        user_id, expires_at = stored
        if expires_at <= _utcnow():
            return None
        return user_id

    def _prune(self) -> None:
        now = _utcnow()
        expired = [key for key, (_, expires) in self._tickets.items() if expires <= now]
        for key in expired:
            self._tickets.pop(key, None)


chat_hub = ChatHub()
ws_tickets = TicketStore()
