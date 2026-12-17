from __future__ import annotations

from typing import Optional

from fastapi import APIRouter, Depends, Query
from sqlalchemy.ext.asyncio import AsyncSession

from ..db import get_db
from ..services.availability import get_availability
from ..utils import data_response

router = APIRouter(prefix="/availability", tags=["Availability"])

ISO_DATE_PATTERN = r"^\d{4}-\d{2}-\d{2}$"


@router.get("")
async def availability(
    salonId: str = Query(min_length=1),
    serviceId: str = Query(min_length=1),
    professionalId: Optional[str] = Query(default=None, min_length=1),
    date: str = Query(pattern=ISO_DATE_PATTERN),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await get_availability(db, salonId, serviceId, date, professionalId)
    )
