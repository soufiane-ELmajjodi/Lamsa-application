import asyncio
from datetime import datetime, timezone

import pytest

from app.errors import AppError
from app.models import Role
from app.services.bookings import create_booking


@pytest.mark.parametrize(
    "role", [Role.SALON_OWNER, Role.PROFESSIONAL, Role.ADMIN]
)
def test_only_clients_can_create_bookings(role: Role):
    async def attempt() -> None:
        with pytest.raises(AppError) as error:
            await create_booking(
                None,  # the role guard runs before any database access
                client_id="user-1",
                client_role=role,
                salon_id="salon-1",
                service_id="service-1",
                professional_id=None,
                start_at=datetime.now(timezone.utc),
                notes=None,
            )
        assert error.value.status == 403
        assert "clients" in error.value.message.lower()

    asyncio.run(attempt())
