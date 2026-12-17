from __future__ import annotations

from typing import Literal, Optional

from pydantic import BaseModel, Field, field_validator

RoleLiteral = Literal["CLIENT", "SALON_OWNER", "PROFESSIONAL", "ADMIN"]
SalonStatusLiteral = Literal["PENDING", "APPROVED", "SUSPENDED"]
AudienceLiteral = Literal["MEN", "WOMEN", "ALL"]


class AdminUsersQuery(BaseModel):
    q: Optional[str] = None
    role: Optional[RoleLiteral] = None
    isActive: Optional[bool] = None
    page: int = Field(default=1, ge=1)
    limit: int = Field(default=20, ge=1, le=100)


class AdminSalonsQuery(BaseModel):
    q: Optional[str] = None
    status: Optional[SalonStatusLiteral] = None
    page: int = Field(default=1, ge=1)
    limit: int = Field(default=20, ge=1, le=100)


class AdminReviewsQuery(BaseModel):
    q: Optional[str] = None
    isPublished: Optional[bool] = None
    page: int = Field(default=1, ge=1)
    limit: int = Field(default=20, ge=1, le=100)


class AdminUpdateUserIn(BaseModel):
    role: Optional[RoleLiteral] = None
    isActive: Optional[bool] = None


class AdminSalonStatusIn(BaseModel):
    status: SalonStatusLiteral


DiscoveryCategoryLiteral = Literal["barber-men", "hair-women", "massage"]


class AdminDiscoveryImportIn(BaseModel):
    """Import Google Maps places for one city as pending Lamsa fiches."""

    city: str = Field(min_length=2, max_length=120)
    categories: list[DiscoveryCategoryLiteral] = Field(default_factory=list, max_length=3)
    limitPerCategory: int = Field(default=10, ge=1, le=20)
    # None → follow AUTO_APPROVE_GOOGLE_IMPORTS (default false).
    autoApprove: Optional[bool] = None

    @field_validator("city")
    @classmethod
    def _city(cls, value: str) -> str:
        value = value.strip()
        if len(value) < 2:
            raise ValueError("Ville invalide")
        return value

    @field_validator("categories")
    @classmethod
    def _unique_categories(cls, value: list[str]) -> list[str]:
        return list(dict.fromkeys(value))


class AdminReviewPatchIn(BaseModel):
    isPublished: bool


class CityIn(BaseModel):
    name: str
    region: Optional[str] = Field(default=None, max_length=120)
    latitude: Optional[float] = Field(default=None, ge=-90, le=90)
    longitude: Optional[float] = Field(default=None, ge=-180, le=180)

    @field_validator("name")
    @classmethod
    def _name(cls, value: str) -> str:
        value = value.strip()
        if not 2 <= len(value) <= 120:
            raise ValueError("Nom invalide")
        return value


class CityPatchIn(BaseModel):
    name: Optional[str] = None
    region: Optional[str] = Field(default=None, max_length=120)
    latitude: Optional[float] = Field(default=None, ge=-90, le=90)
    longitude: Optional[float] = Field(default=None, ge=-180, le=180)

    @field_validator("name")
    @classmethod
    def _name(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        value = value.strip()
        if not 2 <= len(value) <= 120:
            raise ValueError("Nom invalide")
        return value


class CategoryIn(BaseModel):
    name: str
    icon: Optional[str] = Field(default=None, max_length=60)
    audience: Optional[AudienceLiteral] = None
    position: Optional[int] = Field(default=None, ge=0, le=999)
    isActive: Optional[bool] = None

    @field_validator("name")
    @classmethod
    def _name(cls, value: str) -> str:
        value = value.strip()
        if not 2 <= len(value) <= 120:
            raise ValueError("Nom invalide")
        return value


class CategoryPatchIn(BaseModel):
    name: Optional[str] = None
    icon: Optional[str] = Field(default=None, max_length=60)
    audience: Optional[AudienceLiteral] = None
    position: Optional[int] = Field(default=None, ge=0, le=999)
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
