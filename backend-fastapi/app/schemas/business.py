from __future__ import annotations

import re
from typing import Literal, Optional

from pydantic import BaseModel, EmailStr, Field, field_validator

PromotionKind = Literal["PROMOTION", "DISCOUNT"]
DiscountType = Literal["PERCENT", "FIXED"]


class _Base(BaseModel):
    model_config = {"str_strip_whitespace": True}


class PromotionIn(_Base):
    title: str
    description: Optional[str] = Field(default=None, max_length=1000)
    kind: PromotionKind = "PROMOTION"
    discountType: DiscountType = "PERCENT"
    value: float = Field(gt=0, le=100000)
    startsAt: str
    endsAt: str
    serviceId: Optional[str] = None
    isActive: bool = True

    @field_validator("title")
    @classmethod
    def _title(cls, value: str) -> str:
        if not 2 <= len(value) <= 120:
            raise ValueError("Titre invalide")
        return value


class PromotionUpdateIn(_Base):
    title: Optional[str] = None
    description: Optional[str] = Field(default=None, max_length=1000)
    kind: Optional[PromotionKind] = None
    discountType: Optional[DiscountType] = None
    value: Optional[float] = Field(default=None, gt=0, le=100000)
    startsAt: Optional[str] = None
    endsAt: Optional[str] = None
    serviceId: Optional[str] = None
    isActive: Optional[bool] = None

    @field_validator("title")
    @classmethod
    def _title(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        if not 2 <= len(value) <= 120:
            raise ValueError("Titre invalide")
        return value


class DepartmentIn(_Base):
    name: str
    description: Optional[str] = Field(default=None, max_length=1000)
    isActive: bool = True

    @field_validator("name")
    @classmethod
    def _name(cls, value: str) -> str:
        if not 2 <= len(value) <= 120:
            raise ValueError("Nom du département invalide")
        return value


class DepartmentUpdateIn(_Base):
    name: Optional[str] = None
    description: Optional[str] = Field(default=None, max_length=1000)
    isActive: Optional[bool] = None

    @field_validator("name")
    @classmethod
    def _name(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        if not 2 <= len(value) <= 120:
            raise ValueError("Nom du département invalide")
        return value


class EmployeeCreateIn(_Base):
    displayName: str
    email: EmailStr
    password: str
    phone: Optional[str] = None
    title: Optional[str] = Field(default=None, max_length=120)
    bio: Optional[str] = Field(default=None, max_length=1000)
    avatarUrl: Optional[str] = Field(default=None, max_length=500)
    serviceIds: list[str] = Field(default_factory=list, max_length=100)

    @field_validator("displayName")
    @classmethod
    def _name(cls, value: str) -> str:
        if not 2 <= len(value) <= 120:
            raise ValueError("Nom invalide")
        return value

    @field_validator("email")
    @classmethod
    def _email(cls, value: str) -> str:
        return value.strip().lower()

    @field_validator("password")
    @classmethod
    def _password(cls, value: str) -> str:
        if len(value) < 8:
            raise ValueError("Le mot de passe doit contenir au moins 8 caractères")
        if len(value) > 128:
            raise ValueError("Mot de passe trop long")
        if not re.search(r"[A-Za-z]", value):
            raise ValueError("Ajoutez au moins une lettre")
        if not re.search(r"\d", value):
            raise ValueError("Ajoutez au moins un chiffre")
        return value


class EmployeeAccountIn(_Base):
    isActive: bool
    displayName: Optional[str] = None
    title: Optional[str] = Field(default=None, max_length=120)


class ScheduleEntryIn(_Base):
    dayOfWeek: int = Field(ge=0, le=6)
    isClosed: bool = False
    opensAtMinutes: int = Field(default=540, ge=0, le=1440)
    closesAtMinutes: int = Field(default=1200, ge=0, le=1440)


class ReplaceScheduleIn(_Base):
    hours: list[ScheduleEntryIn] = Field(default_factory=list, max_length=7)


class AssignBookingIn(_Base):
    professionalId: str
