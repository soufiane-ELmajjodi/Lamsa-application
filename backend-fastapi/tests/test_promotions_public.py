from datetime import datetime, timedelta, timezone
from decimal import Decimal

from app.models import Promotion
from app.services.promotions import public_promotion_json


def test_public_promotion_json_exposes_client_fields():
    now = datetime.now(timezone.utc)
    row = Promotion(
        id="p1",
        salonId="s1",
        serviceId=None,
        title="ch3er",
        description="12% sur tout",
        kind="PROMOTION",
        discountType="PERCENT",
        value=Decimal("12"),
        startsAt=now,
        endsAt=now + timedelta(days=7),
        isActive=True,
    )
    payload = public_promotion_json(row)
    assert payload["id"] == "p1"
    assert payload["title"] == "ch3er"
    assert payload["serviceId"] is None
    assert payload["discountType"] == "PERCENT"
    assert payload["value"] == 12
    assert set(payload) == {
        "id",
        "serviceId",
        "title",
        "description",
        "kind",
        "discountType",
        "value",
        "startsAt",
        "endsAt",
    }
