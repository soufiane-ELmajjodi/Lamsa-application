from __future__ import annotations

from typing import Annotated, Optional

from fastapi import APIRouter, Depends, Path, Query, Response
from sqlalchemy.ext.asyncio import AsyncSession

from ..db import get_db
from ..models import Role, User
from ..schemas.business import (
    AssignBookingIn,
    DepartmentIn,
    DepartmentUpdateIn,
    EmployeeAccountIn,
    EmployeeCreateIn,
    PromotionIn,
    PromotionUpdateIn,
    ReplaceScheduleIn,
)
from ..subscription_deps import require_plan_feature
from ..services import departments as departments_service
from ..services import promotions as promotions_service
from ..services import stats as stats_service
from ..services import team as team_service
from ..utils import data_response

router = APIRouter(prefix="/owner", tags=["Owner business tools"])

ISO_DATE_PATTERN = r"^\d{4}-\d{2}-\d{2}$"


# ---------------------------------------------------------------- promotions
@router.get("/salons/{salon_id}/promotions")
async def list_promotions(
    salon_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(require_plan_feature("promotions")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await promotions_service.list_promotions(db, user, salon_id)
    )


@router.post("/salons/{salon_id}/promotions", status_code=201)
async def create_promotion(
    salon_id: Annotated[str, Path(min_length=1)],
    payload: PromotionIn,
    user: User = Depends(require_plan_feature("promotions")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await promotions_service.create_promotion(db, user, salon_id, payload)
    )


@router.patch("/promotions/{promotion_id}")
async def update_promotion(
    promotion_id: Annotated[str, Path(min_length=1)],
    payload: PromotionUpdateIn,
    user: User = Depends(require_plan_feature("promotions")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await promotions_service.update_promotion(db, user, promotion_id, payload)
    )


@router.delete("/promotions/{promotion_id}", status_code=204)
async def delete_promotion(
    promotion_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(require_plan_feature("promotions")),
    db: AsyncSession = Depends(get_db),
) -> Response:
    await promotions_service.delete_promotion(db, user, promotion_id)
    return Response(status_code=204)


# --------------------------------------------------------------- departments
@router.get("/salons/{salon_id}/departments")
async def list_departments(
    salon_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(require_plan_feature("departments")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await departments_service.list_departments(db, user, salon_id)
    )


@router.post("/salons/{salon_id}/departments", status_code=201)
async def create_department(
    salon_id: Annotated[str, Path(min_length=1)],
    payload: DepartmentIn,
    user: User = Depends(require_plan_feature("departments")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await departments_service.create_department(db, user, salon_id, payload)
    )


@router.patch("/departments/{department_id}")
async def update_department(
    department_id: Annotated[str, Path(min_length=1)],
    payload: DepartmentUpdateIn,
    user: User = Depends(require_plan_feature("departments")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await departments_service.update_department(db, user, department_id, payload)
    )


@router.delete("/departments/{department_id}", status_code=204)
async def delete_department(
    department_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(require_plan_feature("departments")),
    db: AsyncSession = Depends(get_db),
) -> Response:
    await departments_service.delete_department(db, user, department_id)
    return Response(status_code=204)


# -------------------------------------------------------------------- team
@router.get("/salons/{salon_id}/employees")
async def list_employees(
    salon_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(require_plan_feature("employee_accounts")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await team_service.list_employees(db, user, salon_id))


@router.post("/salons/{salon_id}/employees", status_code=201)
async def create_employee(
    salon_id: Annotated[str, Path(min_length=1)],
    payload: EmployeeCreateIn,
    user: User = Depends(require_plan_feature("employee_accounts")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await team_service.create_employee(db, user, salon_id, payload)
    )


@router.patch("/employees/{professional_id}")
async def update_employee(
    professional_id: Annotated[str, Path(min_length=1)],
    payload: EmployeeAccountIn,
    user: User = Depends(require_plan_feature("employee_accounts")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await team_service.update_employee(db, user, professional_id, payload)
    )


@router.get("/salons/{salon_id}/employees/schedules")
async def list_schedules(
    salon_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(require_plan_feature("employee_schedules")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await team_service.list_schedules(db, user, salon_id))


@router.put("/employees/{professional_id}/schedule")
async def replace_schedule(
    professional_id: Annotated[str, Path(min_length=1)],
    payload: ReplaceScheduleIn,
    user: User = Depends(require_plan_feature("employee_schedules")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await team_service.replace_schedule(
            db, user, professional_id, payload.hours
        )
    )


@router.patch("/bookings/{booking_id}/professional")
async def assign_booking(
    booking_id: Annotated[str, Path(min_length=1)],
    payload: AssignBookingIn,
    user: User = Depends(require_plan_feature("employee_accounts")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await team_service.assign_booking(
            db, user, booking_id, payload.professionalId
        )
    )


# ------------------------------------------------------------------- stats
@router.get("/salons/{salon_id}/stats")
async def salon_stats(
    salon_id: Annotated[str, Path(min_length=1)],
    from_: Optional[str] = Query(default=None, alias="from", pattern=ISO_DATE_PATTERN),
    to: Optional[str] = Query(default=None, pattern=ISO_DATE_PATTERN),
    user: User = Depends(require_plan_feature("advanced_stats")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await stats_service.owner_stats(db, user, salon_id, from_, to)
    )


@router.get("/salons/{salon_id}/reports/monthly")
async def monthly_reports(
    salon_id: Annotated[str, Path(min_length=1)],
    months: int = Query(default=6, ge=1, le=12),
    user: User = Depends(require_plan_feature("monthly_reports")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await stats_service.monthly_reports(db, user, salon_id, months)
    )


@router.get("/salons/{salon_id}/reports/business")
async def business_reports(
    salon_id: Annotated[str, Path(min_length=1)],
    from_: Optional[str] = Query(default=None, alias="from", pattern=ISO_DATE_PATTERN),
    to: Optional[str] = Query(default=None, pattern=ISO_DATE_PATTERN),
    user: User = Depends(require_plan_feature("business_reports")),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await stats_service.business_reports(db, user, salon_id, from_, to)
    )
