from __future__ import annotations

from typing import Annotated, Optional

from fastapi import APIRouter, Depends, Path, Query
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..db import get_db
from ..deps import require_roles
from ..models import (
    Role,
    SubscriptionFeature,
    SubscriptionPayment,
    SubscriptionPlan,
    User,
)
from ..schemas.subscriptions import (
    AdminRenewIn,
    AdminSubscriptionUpdateIn,
    FeatureToggleIn,
    PlanRequestIn,
    PlanUpdateIn,
)
from ..services import subscriptions as service
from ..utils import data_response, iso, money

router = APIRouter(prefix="/subscriptions", tags=["Subscriptions"])
public_router = APIRouter(prefix="/subscription-plans", tags=["Subscriptions"])
admin_router = APIRouter(prefix="/admin", tags=["Admin subscriptions"])

pro_guard = require_roles(Role.SALON_OWNER, Role.ADMIN)
admin_guard = require_roles(Role.ADMIN)


def _feature_catalog() -> list[dict]:
    return [
        {
            "key": feature.key,
            "label": feature.label,
            "description": feature.description,
            "plan": feature.plan,
            "comingSoon": feature.coming_soon,
        }
        for feature in service.FEATURES
    ]


async def _plans_payload(db: AsyncSession, *, active_only: bool = True) -> list[dict]:
    return [service.plan_json(plan) for plan in await service.get_plans(db, active_only=active_only)]


@public_router.get("")
async def public_plans(db: AsyncSession = Depends(get_db)) -> dict:
    """Plan catalog for the pre-login professional sign-up screen."""
    return data_response(
        {
            "subscription": None,
            "plans": await _plans_payload(db),
            "featureCatalog": _feature_catalog(),
        }
    )


@router.get("/me")
async def my_subscription(
    user: User = Depends(pro_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    subscription = await service.get_subscription(db, user.id)
    if subscription is None and user.role == Role.SALON_OWNER:
        subscription = await service.ensure_trial(db, user)
        await db.commit()
        subscription = await service.get_subscription(db, user.id)
    return data_response(
        {
            "subscription": service.subscription_json(subscription) if subscription else None,
            "plans": await _plans_payload(db),
            "featureCatalog": _feature_catalog(),
        }
    )


@router.get("/plans")
async def plan_list(
    _user: User = Depends(pro_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        {
            "plans": await _plans_payload(db),
            "featureCatalog": _feature_catalog(),
        }
    )


@router.post("/request")
async def request_plan(
    payload: PlanRequestIn,
    user: User = Depends(pro_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    payment = await service.request_plan(db, user, payload.planId)
    return data_response(service.payment_json(payment))


@router.get("/payments")
async def my_payments(
    user: User = Depends(pro_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        [service.payment_json(payment) for payment in await service.payment_history(db, user.id)]
    )


@router.get("/history")
async def my_history(
    user: User = Depends(pro_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        [
            {
                "id": event.id,
                "type": event.eventType,
                "fromPlanId": event.fromPlanId,
                "toPlanId": event.toPlanId,
                "details": event.details,
                "createdAt": iso(event.createdAt),
            }
            for event in await service.subscription_history(db, user.id)
        ]
    )


# ------------------------------------------------------------------- admin
@admin_router.get("/subscriptions")
async def admin_subscriptions(
    q: Optional[str] = Query(default=None),
    status: Optional[str] = Query(default=None),
    plan: Optional[str] = Query(default=None),
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await service.admin_subscriptions(
            db, query=q, status=status, plan_code=plan
        )
    )


@admin_router.get("/subscriptions/metrics")
async def admin_subscription_metrics(
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await service.admin_metrics(db))


@admin_router.patch("/subscriptions/{user_id}")
async def admin_update_subscription(
    user_id: Annotated[str, Path(min_length=1)],
    payload: AdminSubscriptionUpdateIn,
    admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    updated = await service.admin_set_status(
        db,
        user_id,
        status=payload.status,
        extend_days=payload.extendDays,
        plan_id=payload.planId,
        admin_id=admin.id,
    )
    refreshed = await service.get_subscription(db, user_id)
    return data_response(
        service.subscription_json(refreshed or updated)
    )


@admin_router.post("/subscriptions/{user_id}/renew")
async def admin_renew_subscription(
    user_id: Annotated[str, Path(min_length=1)],
    payload: AdminRenewIn,
    admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    current = await service.get_subscription(db, user_id)
    plan_id = payload.planId or (current.planId if current else None)
    if not plan_id:
        from ..errors import not_found

        raise not_found("Plan introuvable.")
    await service.activate_plan(
        db,
        user_id,
        plan_id,
        days=payload.days,
        admin_id=admin.id,
        source="ADMIN_RENEWAL",
    )
    refreshed = await service.get_subscription(db, user_id)
    return data_response(service.subscription_json(refreshed))


@admin_router.get("/subscription-plans")
async def admin_plan_list(
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await _plans_payload(db, active_only=True))


@admin_router.patch("/subscription-plans/{plan_id}")
async def admin_update_plan(
    plan_id: Annotated[str, Path(min_length=1)],
    payload: PlanUpdateIn,
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    plan = await db.scalar(
        select(SubscriptionPlan).where(SubscriptionPlan.id == plan_id)
    )
    if plan is None:
        from ..errors import not_found

        raise not_found("Plan introuvable.")
    if payload.name is not None:
        plan.name = payload.name
    if payload.description is not None:
        plan.description = payload.description
    if payload.price is not None:
        plan.price = payload.price
    if payload.trialDays is not None:
        plan.trialDays = payload.trialDays
    if payload.isActive is not None:
        plan.isActive = payload.isActive
    await db.commit()
    plan = await db.scalar(
        select(SubscriptionPlan)
        .options(selectinload(SubscriptionPlan.features))
        .where(SubscriptionPlan.id == plan_id)
    )
    return data_response(service.plan_json(plan))


@admin_router.put("/subscription-plans/{plan_id}/features/{feature_key}")
async def admin_toggle_feature(
    plan_id: Annotated[str, Path(min_length=1)],
    feature_key: Annotated[str, Path(min_length=1)],
    payload: FeatureToggleIn,
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    plan = await db.scalar(
        select(SubscriptionPlan).where(SubscriptionPlan.id == plan_id)
    )
    if plan is None:
        from ..errors import not_found

        raise not_found("Plan introuvable.")
    row = await db.scalar(
        select(SubscriptionFeature).where(
            SubscriptionFeature.planId == plan_id,
            SubscriptionFeature.featureKey == feature_key,
        )
    )
    if row is None:
        from ..ids import cuid

        row = SubscriptionFeature(
            id=cuid(), planId=plan_id, featureKey=feature_key, enabled=payload.enabled
        )
        db.add(row)
    else:
        row.enabled = payload.enabled
    await db.commit()
    return data_response(
        {"planId": plan_id, "featureKey": feature_key, "enabled": payload.enabled}
    )


@admin_router.get("/subscription-payments")
async def admin_payments(
    _admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    rows = (
        await db.execute(
            select(SubscriptionPayment, User)
            .join(User, User.id == SubscriptionPayment.userId)
            .order_by(SubscriptionPayment.createdAt.desc())
            .limit(200)
        )
    ).all()
    items = []
    for payment, user in rows:
        item = service.payment_json(payment)
        item["professional"] = {
            "id": user.id,
            "fullName": user.fullName,
            "email": user.email,
            "phone": user.phone,
        }
        items.append(item)
    return data_response(items)


@admin_router.post("/subscription-payments/{payment_id}/verify")
async def admin_verify_payment(
    payment_id: Annotated[str, Path(min_length=1)],
    admin: User = Depends(admin_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    await service.verify_payment(db, payment_id, admin.id)
    payment = await db.scalar(
        select(SubscriptionPayment).where(SubscriptionPayment.id == payment_id)
    )
    return data_response(service.payment_json(payment))
