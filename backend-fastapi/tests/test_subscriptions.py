import asyncio
from datetime import datetime, timedelta, timezone
from decimal import Decimal
from types import SimpleNamespace

import pytest

from app.errors import AppError
from app.models import Role, Subscription, SubscriptionFeature, SubscriptionPlan
from app.services import subscriptions as svc


def _now() -> datetime:
    return datetime.now(timezone.utc)


def _plan(code: str = "PRO", rank: int = 2, features: tuple[str, ...] = ("video_portfolio",)):
    plan = SubscriptionPlan(
        id=f"plan_{code.lower()}",
        code=code,
        name=code.title(),
        description=None,
        price=Decimal("99.00"),
        currency="MAD",
        interval="MONTH",
        trialDays=7,
        rank=rank,
        isActive=True,
    )
    for key in features:
        plan.features.append(
            SubscriptionFeature(id=f"feat_{code}_{key}", featureKey=key, enabled=True)
        )
    return plan


def _subscription(status: str = "TRIAL", ends_in_days: int = 5, plan=None):
    plan = plan or _plan()
    now = _now()
    subscription = Subscription(
        id="sub_1",
        userId="user_1",
        planId=plan.id,
        status=status,
        startedAt=now,
        trialEndsAt=now + timedelta(days=ends_in_days),
        currentPeriodEnd=now + timedelta(days=ends_in_days),
    )
    subscription.plan = plan
    return subscription


def _user(role=Role.SALON_OWNER):
    return SimpleNamespace(id="user_1", role=role)


def test_effective_status_tracks_trial_and_period_end():
    assert svc.effective_status(_subscription()) == "TRIAL"
    assert svc.effective_status(_subscription(ends_in_days=-1)) == "EXPIRED"
    assert svc.effective_status(_subscription(status="ACTIVE")) == "ACTIVE"
    assert svc.effective_status(_subscription(status="CANCELLED")) == "CANCELLED"


def test_plan_json_only_lists_enabled_features():
    plan = _plan(features=("video_portfolio", "portfolio_photos"))
    plan.features.append(
        SubscriptionFeature(id="off", featureKey="promotions", enabled=False)
    )
    payload = svc.plan_json(plan)
    assert payload["code"] == "PRO"
    assert payload["price"] == 99.0
    assert set(payload["features"]) == {"video_portfolio", "portfolio_photos"}


def test_subscription_json_split_available_and_locked_features():
    payload = svc.subscription_json(_subscription())
    assert payload["status"] == "TRIAL"
    assert payload["active"] is True
    assert "video_portfolio" in payload["plan"]["features"]
    assert any(f["key"] == "video_portfolio" for f in payload["availableFeatures"])
    assert any(f["key"] == "staff_management" for f in payload["lockedFeatures"])


def test_require_feature_bypasses_for_admins():
    asyncio.run(svc.require_feature(None, _user(Role.ADMIN), "staff_management"))


def test_require_feature_rejects_non_professionals():
    async def attempt():
        with pytest.raises(AppError) as error:
            await svc.require_feature(None, _user(Role.CLIENT), "video_portfolio")
        assert error.value.status == 403

    asyncio.run(attempt())


def test_require_feature_requires_a_subscription(monkeypatch):
    async def missing(_db, _user_id):
        return None

    monkeypatch.setattr(svc, "get_subscription", missing)

    async def attempt():
        with pytest.raises(AppError) as error:
            await svc.require_feature(None, _user(), "video_portfolio")
        assert error.value.code == "SUBSCRIPTION_REQUIRED"

    asyncio.run(attempt())


def test_require_feature_blocks_expired_subscriptions(monkeypatch):
    subscription = _subscription(ends_in_days=-2)

    async def expired(_db, _user_id):
        return subscription

    monkeypatch.setattr(svc, "get_subscription", expired)

    async def attempt():
        with pytest.raises(AppError) as error:
            await svc.require_feature(None, _user(), "video_portfolio")
        assert error.value.code == "SUBSCRIPTION_INACTIVE"
        assert error.value.details["status"] == "EXPIRED"

    asyncio.run(attempt())


def test_require_feature_points_to_the_required_plan(monkeypatch):
    subscription = _subscription()
    business = _plan("BUSINESS", rank=3, features=("staff_management",))

    async def fake_get_subscription(_db, _user_id):
        return subscription

    async def fake_get_plans(_db, **_kwargs):
        return [subscription.plan, business]

    monkeypatch.setattr(svc, "get_subscription", fake_get_subscription)
    monkeypatch.setattr(svc, "get_plans", fake_get_plans)

    async def attempt():
        with pytest.raises(AppError) as error:
            await svc.require_feature(None, _user(), "staff_management")
        assert error.value.code == "PLAN_UPGRADE_REQUIRED"
        assert error.value.details["requiredPlan"]["code"] == "BUSINESS"

    asyncio.run(attempt())


def test_require_feature_accepts_enabled_feature(monkeypatch):
    async def fake_get_subscription(_db, _user_id):
        return _subscription()

    monkeypatch.setattr(svc, "get_subscription", fake_get_subscription)
    asyncio.run(svc.require_feature(None, _user(), "video_portfolio"))


def test_owner_is_accepting_bookings_follows_subscription(monkeypatch):
    async def expired(_db, _user_id):
        return _subscription(ends_in_days=-1)

    monkeypatch.setattr(svc, "get_subscription", expired)
    assert asyncio.run(svc.owner_is_accepting_bookings(None, _user())) is False
    assert asyncio.run(svc.owner_is_accepting_bookings(None, _user(Role.CLIENT))) is True


def test_subscription_model_exposes_plan_relationship():
    # The async eager-loading queries rely on this relationship; losing it
    # fails every subscription endpoint at runtime.
    assert "plan" in Subscription.__mapper__.relationships


def test_require_feature_blocks_pro_feature_on_basic(monkeypatch):
    basic = _plan("BASIC", rank=1, features=("portfolio_photos",))
    pro = _plan("PRO", rank=2, features=("video_portfolio", "promotions"))
    subscription = _subscription(plan=basic)

    async def fake_get_subscription(_db, _user_id):
        return subscription

    async def fake_get_plans(_db, **_kwargs):
        return [basic, pro]

    monkeypatch.setattr(svc, "get_subscription", fake_get_subscription)
    monkeypatch.setattr(svc, "get_plans", fake_get_plans)

    async def attempt():
        with pytest.raises(AppError) as error:
            await svc.require_feature(None, _user(), "promotions")
        assert error.value.code == "PLAN_UPGRADE_REQUIRED"
        assert error.value.details["requiredPlan"]["code"] == "PRO"

    asyncio.run(attempt())


def test_business_features_are_only_in_business_plan():
    from app.services.subscriptions import FEATURE_BY_KEY

    for key in (
        "employee_accounts",
        "employee_schedules",
        "employee_stats",
        "business_reports",
        "departments",
        "multi_branch",
    ):
        assert FEATURE_BY_KEY[key].plan == "BUSINESS"
    assert FEATURE_BY_KEY["promotions"].plan == "PRO"
    assert not FEATURE_BY_KEY["promotions"].coming_soon
    assert not FEATURE_BY_KEY["departments"].coming_soon


def test_promotion_discount_amounts():
    from decimal import Decimal

    from app.models import Promotion
    from app.services.promotions import _discount_amount

    percent = Promotion(id="p1", salonId="s1", title="T", value=Decimal("20"), discountType="PERCENT", startsAt=_now(), endsAt=_now())
    fixed = Promotion(id="p2", salonId="s1", title="T", value=Decimal("30"), discountType="FIXED", startsAt=_now(), endsAt=_now())
    assert _discount_amount(percent, Decimal("100")) == Decimal("20.00")
    assert _discount_amount(fixed, Decimal("100")) == Decimal("30.00")
    assert _discount_amount(fixed, Decimal("20")) == Decimal("20.00")


def test_stats_period_rejects_reversed_dates():
    from app.errors import AppError
    from app.services.stats import parse_period

    with pytest.raises(AppError):
        parse_period("2026-12-10", "2026-12-01")
    start, end = parse_period("2026-12-01", "2026-12-01")
    assert (end - start).days == 1
