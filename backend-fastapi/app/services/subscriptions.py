"""Plan-based professional subscriptions, trials and feature permissions."""

from __future__ import annotations

from datetime import datetime, timedelta, timezone
from decimal import Decimal
from typing import Any, Optional

from sqlalchemy import and_, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..errors import AppError, bad_request, conflict, forbidden, not_found
from ..ids import cuid
from ..models import (
    Role,
    Subscription,
    SubscriptionFeature,
    SubscriptionHistory,
    SubscriptionPayment,
    SubscriptionPlan,
    User,
)
from ..utils import iso, money
from . import notifications as notifications_service

PENDING = "PENDING"
TRIAL = "TRIAL"
ACTIVE = "ACTIVE"
EXPIRED = "EXPIRED"
CANCELLED = "CANCELLED"
PENDING = "PENDING"
PAID = "PAID"
FAILED = "FAILED"
REFUNDED = "REFUNDED"

PLAN_CODES = ("BASIC", "PRO", "BUSINESS")


class FeatureDef:
    def __init__(
        self,
        key: str,
        label: str,
        description: str,
        plan: str,
        *,
        coming_soon: bool = False,
    ) -> None:
        self.key = key
        self.label = label
        self.description = description
        self.plan = plan
        self.coming_soon = coming_soon

    def json(self, enabled: bool) -> dict:
        return {
            "key": self.key,
            "label": self.label,
            "description": self.description,
            "plan": self.plan,
            "enabled": enabled,
            "comingSoon": self.coming_soon,
        }


FEATURES: tuple[FeatureDef, ...] = (
    FeatureDef("profile_management", "Profil professionnel", "Créez et gérez votre profil.", "BASIC"),
    FeatureDef("services_management", "Prestations & prix", "Ajoutez et gérez vos services et tarifs.", "BASIC"),
    FeatureDef("portfolio_photos", "Photos du portfolio", "Publiez vos photos dans le portfolio.", "BASIC"),
    FeatureDef("reservations", "Réservations illimitées", "Recevez et gérez les demandes.", "BASIC"),
    FeatureDef("calendar", "Calendrier", "Gérez vos horaires et disponibilités.", "BASIC"),
    FeatureDef("reviews", "Avis & notes", "Recevez les avis de vos clients.", "BASIC"),
    FeatureDef("standard_visibility", "Visibilité standard", "Votre salon apparaît dans les résultats.", "BASIC"),
    FeatureDef("video_portfolio", "Portfolio vidéo", "Publiez des vidéos dans le feed.", "PRO"),
    FeatureDef("promotions", "Promotions & réductions", "Créez des offres et réductions.", "PRO"),
    FeatureDef("advanced_stats", "Statistiques avancées", "Réservations, nouveaux clients et services populaires.", "PRO"),
    FeatureDef("premium_visibility", "Visibilité premium", "Mettez votre salon en avant dans les résultats.", "PRO"),
    FeatureDef("monthly_reports", "Rapports mensuels", "Recevez un rapport de performance chaque mois.", "PRO"),
    FeatureDef("staff_management", "Gestion de l’équipe", "Ajoutez et gérez plusieurs professionnels.", "BUSINESS"),
    FeatureDef("employee_accounts", "Comptes employés", "Créez des comptes individuels pour vos employés.", "BUSINESS"),
    FeatureDef("employee_schedules", "Plannings employés", "Gérez les horaires individuels.", "BUSINESS"),
    FeatureDef("employee_stats", "Statistiques employés", "Suivez la performance de chaque employé.", "BUSINESS"),
    FeatureDef("business_reports", "Rapports business", "Rapports avancés de votre établissement.", "BUSINESS"),
    FeatureDef("multi_branch", "Multi-branche", "Gérez plusieurs établissements.", "BUSINESS"),
    FeatureDef("departments", "Départements", "Organisez vos prestations par département.", "BUSINESS"),
    FeatureDef("priority_support", "Support prioritaire", "Une assistance dédiée en priorité.", "BUSINESS", coming_soon=True),
)

FEATURE_BY_KEY = {feature.key: feature for feature in FEATURES}
PLAN_RANK = {"BASIC": 1, "PRO": 2, "BUSINESS": 3}


def _now() -> datetime:
    return datetime.now(timezone.utc)


async def _notify_admins(
    db: AsyncSession,
    *,
    title: str,
    body: str,
    reference_id: str,
    data: dict,
):
    admin_ids = (
        await db.scalars(select(User.id).where(User.role == Role.ADMIN))
    ).all()
    rows = []
    for admin_id in admin_ids:
        rows.append(
            await notifications_service.add(
                db,
                admin_id,
                type=notifications_service.SUBSCRIPTION,
                title=title,
                body=body,
                reference_id=reference_id,
                data=data,
            )
        )
    return rows


def effective_status(subscription: Subscription) -> str:
    now = _now()
    period_end = subscription.currentPeriodEnd
    if subscription.status == PENDING:
        return PENDING
    if subscription.status == CANCELLED:
        return CANCELLED
    if subscription.status == TRIAL:
        return TRIAL if period_end > now else EXPIRED
    if subscription.status == ACTIVE:
        return ACTIVE if period_end > now else EXPIRED
    if subscription.status == EXPIRED:
        return EXPIRED
    return subscription.status


def is_active(subscription: Optional[Subscription]) -> bool:
    return subscription is not None and effective_status(subscription) in (TRIAL, ACTIVE)


def plan_json(plan: SubscriptionPlan) -> dict:
    return {
        "id": plan.id,
        "code": plan.code,
        "name": plan.name,
        "description": plan.description,
        "price": money(plan.price) or 0,
        "currency": plan.currency,
        "interval": plan.interval,
        "trialDays": plan.trialDays,
        "rank": plan.rank,
        "isActive": plan.isActive,
        "features": [
            feature.featureKey
            for feature in getattr(plan, "features", [])
            if feature.enabled
        ],
    }


def subscription_json(subscription: Subscription) -> dict:
    status = effective_status(subscription)
    plan = subscription.plan
    enabled = {
        feature.featureKey
        for feature in getattr(plan, "features", [])
        if feature.enabled
    }
    available = [FEATURE_BY_KEY[key] for key in enabled if key in FEATURE_BY_KEY]
    locked = [feature for feature in FEATURES if feature.key not in enabled]
    active = status in (TRIAL, ACTIVE)
    now = _now()
    days_left = max(0, (subscription.currentPeriodEnd - now).days)
    return {
        "id": subscription.id,
        "status": status,
        "storedStatus": subscription.status,
        "active": active,
        "plan": plan_json(plan),
        "startedAt": iso(subscription.startedAt),
        "trialEndsAt": iso(subscription.trialEndsAt),
        "currentPeriodEnd": iso(subscription.currentPeriodEnd),
        "cancelledAt": iso(subscription.cancelledAt),
        "daysLeft": days_left,
        "availableFeatures": [f.json(True) for f in available],
        "lockedFeatures": [f.json(False) for f in locked],
    }


def _plan_for_feature(plans: list[SubscriptionPlan], feature_key: str) -> Optional[SubscriptionPlan]:
    for plan in sorted(plans, key=lambda item: item.rank):
        if any(
            feature.featureKey == feature_key and feature.enabled
            for feature in getattr(plan, "features", [])
        ):
            return plan
    return None


async def get_plans(db: AsyncSession, *, active_only: bool = True) -> list[SubscriptionPlan]:
    query = select(SubscriptionPlan).options(selectinload(SubscriptionPlan.features))
    if active_only:
        query = query.where(SubscriptionPlan.isActive.is_(True))
    return list((await db.scalars(query.order_by(SubscriptionPlan.rank))).all())


async def get_subscription(db: AsyncSession, user_id: str) -> Optional[Subscription]:
    return await db.scalar(
        select(Subscription)
        .options(
            selectinload(Subscription.plan).selectinload(
                SubscriptionPlan.features
            )
        )
        .where(Subscription.userId == user_id)
    )


async def ensure_trial(
    db: AsyncSession, user: User, *, plan_code: Optional[str] = None
) -> Optional[Subscription]:
    """Create the 7-day free trial on the chosen plan if missing.

    ``plan_code`` is selected on the public plan screen before professional
    sign-up. Existing accounts and older clients fall back to the PRO trial.
    """
    if user.role != Role.SALON_OWNER:
        return None
    existing = await db.scalar(
        select(Subscription).where(Subscription.userId == user.id)
    )
    if existing is not None:
        return existing
    # Only BASIC offers the 7-day free trial (trialDays = 7). PRO and
    # BUSINESS start with a pending manual payment.
    code = (plan_code or "BASIC").upper()
    plan = await db.scalar(
        select(SubscriptionPlan)
        .options(selectinload(SubscriptionPlan.features))
        .where(
            SubscriptionPlan.code == code,
            SubscriptionPlan.isActive.is_(True),
        )
    )
    if plan is None and code != "BASIC":
        plan = await db.scalar(
            select(SubscriptionPlan)
            .options(selectinload(SubscriptionPlan.features))
            .where(
                SubscriptionPlan.code == "BASIC",
                SubscriptionPlan.isActive.is_(True),
            )
        )
    if plan is None:
        return None
    now = _now()
    trial_days = max(0, plan.trialDays or 0)
    if trial_days > 0:
        ends = now + timedelta(days=trial_days)
        subscription = Subscription(
            id=cuid(),
            userId=user.id,
            planId=plan.id,
            status=TRIAL,
            startedAt=now,
            trialEndsAt=ends,
            currentPeriodEnd=ends,
        )
        db.add(subscription)
        await db.flush()
        db.add(
            SubscriptionHistory(
                id=cuid(),
                subscriptionId=subscription.id,
                userId=user.id,
                eventType="TRIAL_STARTED",
                toPlanId=plan.id,
                details={
                    "days": trial_days,
                    "source": "registration",
                    "planCode": plan.code,
                },
            )
        )
        return subscription

    subscription = Subscription(
        id=cuid(),
        userId=user.id,
        planId=plan.id,
        status=PENDING,
        startedAt=now,
        currentPeriodEnd=now,
    )
    db.add(subscription)
    await db.flush()
    db.add(
        SubscriptionHistory(
            id=cuid(),
            subscriptionId=subscription.id,
            userId=user.id,
            eventType="PAYMENT_REQUIRED",
            toPlanId=plan.id,
            details={
                "amount": money(plan.price),
                "source": "registration",
                "planCode": plan.code,
            },
        )
    )
    payment = SubscriptionPayment(
        id=cuid(),
        userId=user.id,
        subscriptionId=subscription.id,
        planId=plan.id,
        amount=plan.price,
        currency=plan.currency,
        status=PENDING,
        provider="MANUAL",
    )
    db.add(payment)
    await _notify_admins(
        db,
        title="Nouvelle demande d’abonnement",
        body=(
            f"{user.fullName} a choisi la formule {plan.name} "
            f"({money(plan.price)} DH). Vérifiez le paiement pour l’activer."
        ),
        reference_id=payment.id,
        data={
            "paymentId": payment.id,
            "professionalId": user.id,
            "planCode": plan.code,
        },
    )
    return subscription


def _feature_upgrade_error(plan: Optional[SubscriptionPlan], feature_key: str) -> AppError:
    feature = FEATURE_BY_KEY.get(feature_key)
    label = feature.label if feature else feature_key
    details: dict[str, Any] = {
        "feature": feature_key,
        "featureLabel": label,
        "requiredPlan": plan_json(plan) if plan else None,
    }
    return AppError(
        403,
        "PLAN_UPGRADE_REQUIRED",
        f"La fonction « {label} » nécessite un plan supérieur.",
        details,
    )


async def require_feature(
    db: AsyncSession, user: User, feature_key: str
) -> None:
    """Every professional feature is now free: no plan gate for pros."""
    if user.role in (Role.ADMIN, Role.SALON_OWNER, Role.PROFESSIONAL):
        return
    raise forbidden("Cette fonction est réservée aux comptes professionnels.")


async def require_active_subscription(db: AsyncSession, user: User) -> None:
    """Kept for compatibility: professional accounts need no subscription."""
    if user.role in (Role.ADMIN, Role.SALON_OWNER, Role.PROFESSIONAL):
        return
    raise forbidden("Cette fonction est réservée aux comptes professionnels.")


async def has_feature(db: AsyncSession, user: User, feature_key: str) -> bool:
    """All pro features are available for free to professional accounts."""
    return user.role in (Role.ADMIN, Role.SALON_OWNER, Role.PROFESSIONAL)


async def owner_is_accepting_bookings(db: AsyncSession, owner: User) -> bool:
    """Professionals are no longer blocked from receiving bookings."""
    return True


async def request_plan(
    db: AsyncSession, user: User, plan_id: str
) -> SubscriptionPayment:
    if user.role != Role.SALON_OWNER:
        raise forbidden("Les abonnements sont réservés aux professionnels.")
    plan = await db.scalar(
        select(SubscriptionPlan).where(
            SubscriptionPlan.id == plan_id, SubscriptionPlan.isActive.is_(True)
        )
    )
    if plan is None:
        raise not_found("Plan introuvable.")
    pending = await db.scalar(
        select(SubscriptionPayment).where(
            SubscriptionPayment.userId == user.id,
            SubscriptionPayment.planId == plan.id,
            SubscriptionPayment.status == PENDING,
        )
    )
    if pending is not None:
        return pending
    subscription = await get_subscription(db, user.id)
    payment = SubscriptionPayment(
        id=cuid(),
        userId=user.id,
        subscriptionId=subscription.id if subscription else None,
        planId=plan.id,
        amount=plan.price,
        currency=plan.currency,
        status=PENDING,
        provider="MANUAL",
    )
    db.add(payment)
    if subscription is not None:
        db.add(
            SubscriptionHistory(
                id=cuid(),
                subscriptionId=subscription.id,
                userId=user.id,
                eventType="PAYMENT_REQUESTED",
                fromPlanId=subscription.planId,
                toPlanId=plan.id,
                details={"amount": money(plan.price)},
            )
        )
    admin_rows = await _notify_admins(
        db,
        title="Nouvelle demande d’abonnement",
        body=(
            f"{user.fullName} demande la formule {plan.name} "
            f"({money(plan.price)} DH). Vérifiez le paiement pour l’activer."
        ),
        reference_id=payment.id,
        data={
            "paymentId": payment.id,
            "professionalId": user.id,
            "planCode": plan.code,
        },
    )
    await db.commit()
    await notifications_service.broadcast(db, admin_rows)
    await db.refresh(payment)
    return payment


def payment_json(payment: SubscriptionPayment) -> dict:
    return {
        "id": payment.id,
        "userId": payment.userId,
        "subscriptionId": payment.subscriptionId,
        "planId": payment.planId,
        "amount": money(payment.amount) or 0,
        "currency": payment.currency,
        "status": payment.status,
        "provider": payment.provider,
        "providerReference": payment.providerReference,
        "notes": payment.notes,
        "createdAt": iso(payment.createdAt),
        "verifiedAt": iso(payment.verifiedAt),
    }


async def activate_plan(
    db: AsyncSession,
    user_id: str,
    plan_id: str,
    *,
    days: int = 30,
    admin_id: Optional[str] = None,
    source: str = "ADMIN",
    payment_id: Optional[str] = None,
    commit: bool = True,
) -> Subscription:
    plan = await db.scalar(
        select(SubscriptionPlan)
        .options(selectinload(SubscriptionPlan.features))
        .where(SubscriptionPlan.id == plan_id)
    )
    if plan is None:
        raise not_found("Plan introuvable.")
    subscription = await get_subscription(db, user_id)
    now = _now()
    previous_plan_id = subscription.planId if subscription else None
    if subscription is None:
        subscription = Subscription(
            id=cuid(),
            userId=user_id,
            planId=plan.id,
            status=ACTIVE,
            startedAt=now,
            currentPeriodEnd=now + timedelta(days=days),
        )
        db.add(subscription)
        await db.flush()
    else:
        subscription.planId = plan.id
        subscription.status = ACTIVE
        subscription.cancelledAt = None
        subscription.trialEndsAt = None
        subscription.startedAt = subscription.startedAt or now
        # Renewals add to any remaining paid time instead of discarding it.
        base = subscription.currentPeriodEnd
        if base is None or base < now:
            base = now
        subscription.currentPeriodEnd = base + timedelta(days=days)
    db.add(
        SubscriptionHistory(
            id=cuid(),
            subscriptionId=subscription.id,
            userId=user_id,
            eventType="PLAN_ACTIVATED",
            fromPlanId=previous_plan_id,
            toPlanId=plan.id,
            details={
                "days": days,
                "source": source,
                "adminId": admin_id,
                "paymentId": payment_id,
            },
        )
    )
    if commit:
        await db.commit()
        await db.refresh(subscription)
    else:
        await db.flush()
    return subscription


async def verify_payment(
    db: AsyncSession, payment_id: str, admin_id: str
) -> Subscription:
    payment = await db.scalar(
        select(SubscriptionPayment)
        .where(SubscriptionPayment.id == payment_id)
        # Serialize concurrent verifications of the same payment.
        .with_for_update()
    )
    if payment is None:
        raise not_found("Paiement introuvable.")
    if payment.status != PENDING:
        raise conflict("Ce paiement a déjà été traité.")
    payment.status = PAID
    payment.verifiedAt = _now()
    payment.verifiedById = admin_id
    await db.flush()
    subscription = await activate_plan(
        db,
        payment.userId,
        payment.planId,
        days=30,
        admin_id=admin_id,
        source="PAYMENT",
        payment_id=payment.id,
        # One transaction: payment status, subscription, link and notification
        # commit together.
        commit=False,
    )
    payment.subscriptionId = subscription.id
    activated = await notifications_service.add(
        db,
        payment.userId,
        type=notifications_service.SUBSCRIPTION_ACTIVE,
        title="Abonnement activé",
        body=(
            "Votre paiement a été validé. Votre formule est active pour 30 jours."
        ),
        reference_id=subscription.id,
        data={"planCode": None, "subscriptionId": subscription.id},
    )
    await db.commit()
    await db.refresh(subscription)
    await notifications_service.broadcast(db, [activated])
    return subscription


async def admin_set_status(
    db: AsyncSession,
    user_id: str,
    *,
    status: Optional[str] = None,
    extend_days: Optional[int] = None,
    plan_id: Optional[str] = None,
    admin_id: str,
) -> Subscription:
    subscription = await get_subscription(db, user_id)
    if subscription is None:
        raise not_found("Abonnement introuvable.")
    now = _now()
    previous_plan = subscription.planId
    if plan_id:
        plan = await db.scalar(select(SubscriptionPlan).where(SubscriptionPlan.id == plan_id))
        if plan is None:
            raise not_found("Plan introuvable.")
        subscription.planId = plan.id
    if extend_days is not None:
        extension = timedelta(days=max(1, extend_days))
        period_end = subscription.currentPeriodEnd
        if period_end is None or period_end < now:
            period_end = now
        subscription.currentPeriodEnd = period_end + extension
        if subscription.status in (EXPIRED, CANCELLED):
            subscription.status = ACTIVE
        if subscription.cancelledAt is not None:
            subscription.cancelledAt = None
    if status:
        if status not in (PENDING, TRIAL, ACTIVE, EXPIRED, CANCELLED):
            raise bad_request("Statut d’abonnement invalide.")
        subscription.status = status
        if status == CANCELLED:
            subscription.cancelledAt = now
        if status in (ACTIVE, TRIAL):
            subscription.cancelledAt = None
        if status == ACTIVE:
            subscription.trialEndsAt = None
            if subscription.currentPeriodEnd is None or subscription.currentPeriodEnd <= now:
                subscription.currentPeriodEnd = now + timedelta(days=30)
        if status == TRIAL:
            trial_plan = await db.scalar(
                select(SubscriptionPlan).where(
                    SubscriptionPlan.id == subscription.planId
                )
            )
            trial_days = (
                trial_plan.trialDays
                if trial_plan is not None and trial_plan.trialDays > 0
                else 7
            )
            subscription.trialEndsAt = now + timedelta(days=trial_days)
            subscription.currentPeriodEnd = subscription.trialEndsAt
    db.add(
        SubscriptionHistory(
            id=cuid(),
            subscriptionId=subscription.id,
            userId=user_id,
            eventType="ADMIN_UPDATED",
            fromPlanId=previous_plan,
            toPlanId=subscription.planId,
            details={
                "adminId": admin_id,
                "status": subscription.status,
                "extendDays": extend_days,
            },
        )
    )
    await db.commit()
    await db.refresh(subscription)
    return subscription


async def subscription_history(db: AsyncSession, user_id: str) -> list[SubscriptionHistory]:
    return list(
        (
            await db.scalars(
                select(SubscriptionHistory)
                .where(SubscriptionHistory.userId == user_id)
                .order_by(SubscriptionHistory.createdAt.desc())
                .limit(100)
            )
        ).all()
    )


async def payment_history(db: AsyncSession, user_id: str) -> list[SubscriptionPayment]:
    return list(
        (
            await db.scalars(
                select(SubscriptionPayment)
                .where(SubscriptionPayment.userId == user_id)
                .order_by(SubscriptionPayment.createdAt.desc())
                .limit(100)
            )
        ).all()
    )


async def admin_metrics(db: AsyncSession) -> dict:
    plans = await get_plans(db)
    rows = (
        await db.execute(
            select(Subscription, User.fullName, User.email)
            .join(User, User.id == Subscription.userId)
            .options(
                selectinload(Subscription.plan)
            )
        )
    ).all()
    counts = {plan.code: 0 for plan in plans}
    mrr = Decimal("0")
    active_count = 0
    for subscription, _name, _email in rows:
        status = effective_status(subscription)
        if status == ACTIVE:
            active_count += 1
            counts[subscription.plan.code] = counts.get(subscription.plan.code, 0) + 1
            mrr += subscription.plan.price
    return {
        "mrr": float(mrr),
        "currency": "MAD",
        "activeSubscriptions": active_count,
        "subscribersByPlan": counts,
        "totalSubscriptions": len(rows),
    }


async def admin_subscriptions(
    db: AsyncSession,
    *,
    query: Optional[str] = None,
    status: Optional[str] = None,
    plan_code: Optional[str] = None,
) -> list[dict]:
    stmt = (
        select(User, Subscription)
        .outerjoin(Subscription, Subscription.userId == User.id)
        .options(
            selectinload(Subscription.plan).selectinload(
                SubscriptionPlan.features
            )
        )
        .where(User.role == Role.SALON_OWNER)
        .order_by(User.createdAt.desc())
    )
    if query:
        pattern = f"%{query}%"
        stmt = stmt.where(or_(User.fullName.ilike(pattern), User.email.ilike(pattern)))
    if plan_code:
        plan = await db.scalar(
            select(SubscriptionPlan).where(SubscriptionPlan.code == plan_code)
        )
        if plan is None:
            return []
        stmt = stmt.where(Subscription.planId == plan.id)
    if status:
        # Apply the status filter in SQL (before any row cap) so matching
        # owners are never hidden by the result size.
        now = _now()
        if status == PENDING:
            stmt = stmt.where(Subscription.status == PENDING)
        elif status == CANCELLED:
            stmt = stmt.where(Subscription.status == CANCELLED)
        elif status == EXPIRED:
            stmt = stmt.where(
                or_(
                    Subscription.status == EXPIRED,
                    and_(
                        Subscription.status.in_((TRIAL, ACTIVE)),
                        Subscription.currentPeriodEnd <= now,
                    ),
                )
            )
        elif status in (TRIAL, ACTIVE):
            stmt = stmt.where(
                Subscription.status == status,
                Subscription.currentPeriodEnd > now,
            )
        else:
            return []
    rows = (await db.execute(stmt)).all()
    items = []
    for user, subscription in rows:
        current = effective_status(subscription) if subscription else None
        if status and current != status:
            continue
        if plan_code and (
            subscription is None or subscription.plan.code != plan_code
        ):
            continue
        items.append(
            {
                "userId": user.id,
                "fullName": user.fullName,
                "email": user.email,
                "phone": user.phone,
                "subscription": (
                    subscription_json(subscription) if subscription else None
                ),
            }
        )
    return items
