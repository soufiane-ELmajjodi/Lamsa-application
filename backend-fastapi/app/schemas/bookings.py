from __future__ import annotations

from typing import Literal, Optional

from pydantic import AwareDatetime, BaseModel, Field

BookingStatusLiteral = Literal[
    "PENDING", "CONFIRMED", "COMPLETED", "CANCELLED", "REJECTED", "NO_SHOW"
]
ISO_DATE_PATTERN = r"^\d{4}-\d{2}-\d{2}$"


class CreateBookingIn(BaseModel):
    salonId: str = Field(min_length=1)
    serviceId: str = Field(min_length=1)
    professionalId: Optional[str] = Field(default=None, min_length=1)
    startAt: AwareDatetime
    notes: Optional[str] = Field(default=None, max_length=500)


class MyBookingsQuery(BaseModel):
    scope: Literal["upcoming", "past", "all"] = "all"
    status: Optional[BookingStatusLiteral] = None
    page: int = Field(default=1, ge=1)
    limit: int = Field(default=20, ge=1, le=50)


class OwnerBookingsQuery(BaseModel):
    salonId: Optional[str] = None
    status: Optional[BookingStatusLiteral] = None
    from_: Optional[str] = Field(default=None, alias="from", pattern=ISO_DATE_PATTERN)
    to: Optional[str] = Field(default=None, pattern=ISO_DATE_PATTERN)
    page: int = Field(default=1, ge=1)
    limit: int = Field(default=20, ge=1, le=100)


class UpdateBookingStatusIn(BaseModel):
    status: Literal["CONFIRMED", "REJECTED", "COMPLETED", "CANCELLED", "NO_SHOW"]
    reason: Optional[str] = Field(default=None, max_length=300)
