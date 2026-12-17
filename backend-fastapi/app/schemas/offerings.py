from __future__ import annotations

from decimal import Decimal
from typing import Literal, Optional

from pydantic import BaseModel, Field, field_validator

AudienceLiteral = Literal["MEN", "WOMEN", "ALL"]


class CreateServiceIn(BaseModel):
    name: str
    description: Optional[str] = Field(default=None, max_length=1000)
    price: Decimal = Field(gt=0, le=100000)
    durationMinutes: int = Field(ge=5, le=600)
    categoryId: Optional[str] = None
    departmentId: Optional[str] = None
    audience: AudienceLiteral = "ALL"
    isActive: bool = True

    @field_validator("name")
    @classmethod
    def _name(cls, value: str) -> str:
        value = value.strip()
        if not 2 <= len(value) <= 120:
            raise ValueError("Nom invalide")
        return value

    @field_validator("description")
    @classmethod
    def _description(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        return value.strip() or None


class UpdateServiceIn(BaseModel):
    name: Optional[str] = None
    description: Optional[str] = Field(default=None, max_length=1000)
    price: Optional[Decimal] = Field(default=None, gt=0, le=100000)
    durationMinutes: Optional[int] = Field(default=None, ge=5, le=600)
    categoryId: Optional[str] = None
    departmentId: Optional[str] = None
    audience: Optional[AudienceLiteral] = None
    isActive: Optional[bool] = None

    @field_validator("name")
    @classmethod
    def _name(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        value = value.strip()
        if not 2 <= len(value) <= 120:
            raise ValueError("Nom invalide")
        return value


class ServiceStatusIn(BaseModel):
    isActive: bool
