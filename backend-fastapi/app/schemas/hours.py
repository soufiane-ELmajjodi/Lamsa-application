from __future__ import annotations

from typing import Optional

from pydantic import BaseModel, Field, model_validator

ISO_DATE_PATTERN = r"^\d{4}-\d{2}-\d{2}$"


class HoursEntry(BaseModel):
    dayOfWeek: int = Field(ge=0, le=6)
    isClosed: bool = False
    opensAtMinutes: int = Field(default=540, ge=0, le=1440)
    closesAtMinutes: int = Field(default=1200, ge=0, le=1440)

    @model_validator(mode="after")
    def _order(self) -> "HoursEntry":
        if not self.isClosed and self.opensAtMinutes >= self.closesAtMinutes:
            raise ValueError("L’ouverture doit précéder la fermeture")
        return self


class ReplaceHoursIn(BaseModel):
    hours: list[HoursEntry] = Field(min_length=1, max_length=7)


class ExceptionIn(BaseModel):
    date: str = Field(pattern=ISO_DATE_PATTERN)
    isClosed: bool = True
    opensAtMinutes: Optional[int] = Field(default=None, ge=0, le=1440)
    closesAtMinutes: Optional[int] = Field(default=None, ge=0, le=1440)
    professionalId: Optional[str] = None
    reason: Optional[str] = Field(default=None, max_length=200)

    @model_validator(mode="after")
    def _hours_required(self) -> "ExceptionIn":
        if not self.isClosed:
            if self.opensAtMinutes is None or self.closesAtMinutes is None:
                raise ValueError("Renseignez les horaires d’ouverture exceptionnels")
            if self.opensAtMinutes >= self.closesAtMinutes:
                raise ValueError("L’ouverture doit précéder la fermeture")
        return self


class ProfessionalExceptionIn(BaseModel):
    date: str = Field(pattern=ISO_DATE_PATTERN)
    isClosed: bool = True
    opensAtMinutes: Optional[int] = Field(default=None, ge=0, le=1440)
    closesAtMinutes: Optional[int] = Field(default=None, ge=0, le=1440)
    reason: Optional[str] = Field(default=None, max_length=200)

    @model_validator(mode="after")
    def _valid(self) -> "ProfessionalExceptionIn":
        if not self.isClosed:
            if self.opensAtMinutes is None or self.closesAtMinutes is None:
                raise ValueError("Renseignez les horaires d’ouverture exceptionnels")
            if self.opensAtMinutes >= self.closesAtMinutes:
                raise ValueError("L’ouverture doit précéder la fermeture")
        return self
