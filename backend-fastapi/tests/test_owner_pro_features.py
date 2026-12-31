"""Regression tests for professional photo and service management.

`subscription_deps` used to call `subscriptions_service` without importing it,
which made every route depending on `active_professional` fail with HTTP 500
("name 'subscriptions_service' is not defined"), including adding photos and
services. Professional features stay free: no subscription is required.
"""

import asyncio
from decimal import Decimal
from types import SimpleNamespace

import pytest
from fastapi.testclient import TestClient

from app.db import get_db
from app.deps import get_current_user
from app.errors import AppError
from app.main import app
from app.models import Role
from app.services import offerings as offerings_service
from app.services import salons as salons_service
from app.subscription_deps import active_professional, require_plan_feature


def _user(role=Role.SALON_OWNER):
    return SimpleNamespace(
        id="user-pro", role=role, email="pro@lamsa.test", isActive=True
    )


async def _fake_db():
    yield None


@pytest.fixture(autouse=True)
def _clear_overrides():
    yield
    app.dependency_overrides.clear()


def test_professional_dependencies_allow_free_pro_accounts():
    async def run():
        for role in (Role.SALON_OWNER, Role.PROFESSIONAL):
            user = _user(role)
            assert await active_professional(user=user, db=None) is user
            dependency = require_plan_feature("portfolio_photos")
            assert await dependency(user=user, db=None) is user

    asyncio.run(run())


def test_active_professional_rejects_clients():
    async def run():
        with pytest.raises(AppError) as error:
            await active_professional(user=_user(Role.CLIENT), db=None)
        assert error.value.status == 403

    asyncio.run(run())


def _client_for(user):
    app.dependency_overrides[get_current_user] = lambda: user
    app.dependency_overrides[get_db] = _fake_db
    return TestClient(app)


def test_owner_can_add_a_service_without_subscription(monkeypatch):
    captured = {}

    async def fake_create_service(db, current_user, salon_id, payload):
        captured["salon_id"] = salon_id
        captured["user_id"] = current_user.id
        captured["name"] = payload.name
        captured["price"] = payload.price
        captured["duration"] = payload.durationMinutes
        return {
            "id": "svc_test",
            "name": payload.name,
            "price": float(payload.price),
            "durationMinutes": payload.durationMinutes,
            "isActive": payload.isActive,
        }

    monkeypatch.setattr(offerings_service, "create_service", fake_create_service)
    client = _client_for(_user(Role.SALON_OWNER))
    response = client.post(
        "/api/v1/owner/salons/salon-demo/services",
        json={"name": "Soin test", "price": 80, "durationMinutes": 30},
    )
    assert response.status_code == 201, response.text
    assert response.json()["data"]["id"] == "svc_test"
    assert captured == {
        "salon_id": "salon-demo",
        "user_id": "user-pro",
        "name": "Soin test",
        "price": Decimal("80"),
        "duration": 30,
    }


def test_owner_can_upload_a_photo_without_subscription(monkeypatch):
    captured = {}
    payload = b"\xff\xd8\xff\xe0test-image"

    async def fake_save_image(
        db,
        owner_id,
        salon_id,
        data,
        content_type,
        filename,
        position=None,
        make_cover=False,
    ):
        captured.update(
            owner_id=owner_id,
            salon_id=salon_id,
            bytes=len(data),
            content_type=content_type,
            filename=filename,
            make_cover=make_cover,
        )
        return {
            "id": "img_test",
            "url": "/uploads/salons/salon-demo/photo.jpg",
            "position": 0,
        }

    monkeypatch.setattr(salons_service, "save_salon_image", fake_save_image)
    client = _client_for(_user(Role.SALON_OWNER))
    response = client.post(
        "/api/v1/owner/salons/salon-demo/images/upload",
        files={"file": ("photo.jpg", payload, "image/jpeg")},
    )
    assert response.status_code == 201, response.text
    assert response.json()["data"]["id"] == "img_test"
    assert captured == {
        "owner_id": "user-pro",
        "salon_id": "salon-demo",
        "bytes": len(payload),
        "content_type": "image/jpeg",
        "filename": "photo.jpg",
        "make_cover": False,
    }
