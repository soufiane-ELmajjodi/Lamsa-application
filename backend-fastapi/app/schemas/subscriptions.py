from __future__ import annotations

from typing import Literal, Optional

from pydantic import BaseModel, Field, model_validator

SubscriptionStatus = Literal["TRIAL", "ACTIVE", "EXPIRED", "CANCELLED"]


class PlanRequestIn(BaseModel):
    planId: str = Field(min_length=1)


class AdminSubscriptionUpdateIn(BaseModel):
    planId: Optional[str] = None
    status: Optional[SubscriptionStatus] = None
    extendDays: Optional[int] = Field(default=None, ge=1, le=3650)

    @model_validator(mode="after")
    def _not_empty(self) -> "AdminSubscriptionUpdateIn":
        if self.planId is None and self.status is None and self.extendDays is None:
            raise ValueError("Aucune modification fournie")
        return self


class AdminRenewIn(BaseModel):
    planId: Optional[str] = None
    days: int = Field(default=30, ge=1, le=3650)


class PlanUpdateIn(BaseModel):
    name: Optional[str] = Field(default=None, min_length=2, max_length=80)
    description: Optional[str] = Field(default=None, max_length=500)
    price: Optional[float] = Field(default=None, ge=0, le=100000)
    trialDays: Optional[int] = Field(default=None, ge=0, le=90)
    isActive: Optional[bool] = None

    @model_validator(mode="after")
    def _not_empty(self) -> "PlanUpdateIn":
        if all(
            value is None
            for value in (
                self.name,
                self.description,
                self.price,
                self.trialDays,
                self.isActive,
            )
        ):
            raise ValueError("Aucune modification fournie")
        return self


class FeatureToggleIn(BaseModel):
    enabled: bool
