import asyncio
from types import SimpleNamespace

from app.services import hours as hours_service


class _FakeScalars:
    def all(self):
        return []


class _FakeDb:
    async def scalars(self, _query):
        return _FakeScalars()


def test_owner_hours_are_empty_until_the_professional_saves_them(monkeypatch):
    async def fake_access(db, salon_id, user):
        return SimpleNamespace(id=salon_id, timezone="Africa/Casablanca")

    monkeypatch.setattr(hours_service, "assert_salon_access", fake_access)
    result = asyncio.run(
        hours_service.owner_opening_hours(_FakeDb(), SimpleNamespace(), "salon-1")
    )
    # The 24/7 default is only a public booking fallback; the owner must not
    # see it as already configured opening hours.
    assert result == {"timezone": "Africa/Casablanca", "hours": []}
