from __future__ import annotations

from typing import Literal, Optional
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from pydantic import BaseModel, Field, field_validator, model_validator

from .auth import normalize_moroccan_phone

AudienceLiteral = Literal["MEN", "WOMEN", "ALL"]


class SalonListQuery(BaseModel):
    q: Optional[str] = None
    city: Optional[str] = None
    category: Optional[str] = None
    audience: Optional[AudienceLiteral] = None
    minPrice: Optional[float] = Field(default=None, ge=0)
    maxPrice: Optional[float] = Field(default=None, ge=0)
    minRating: Optional[float] = Field(default=None, ge=0, le=5)
    sort: Literal["rating", "price_asc", "price_desc", "newest"] = "rating"
    page: int = Field(default=1, ge=1)
    limit: int = Field(default=20, ge=1, le=100)

    @field_validator("q", "city", "category")
    @classmethod
    def _trim(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        value = value.strip()
        return value or None

    @field_validator("q")
    @classmethod
    def _max_q(cls, value: Optional[str]) -> Optional[str]:
        if value is not None and len(value) > 80:
            raise ValueError("Recherche trop longue")
        return value

    @model_validator(mode="after")
    def _price_range(self) -> "SalonListQuery":
        if (
            self.minPrice is not None
            and self.maxPrice is not None
            and self.minPrice > self.maxPrice
        ):
            raise ValueError("minPrice doit être inférieur ou égal à maxPrice")
        return self


class CreateSalonIn(BaseModel):
    name: str
    description: Optional[str] = None
    address: str
    district: Optional[str] = None
    cityId: str
    latitude: Optional[float] = Field(default=None, ge=-90, le=90)
    longitude: Optional[float] = Field(default=None, ge=-180, le=180)
    phone: Optional[str] = None
    coverImage: Optional[str] = None
    audience: AudienceLiteral = "ALL"
    timezone: str = "Africa/Casablanca"

    @field_validator("name")
    @classmethod
    def _name(cls, value: str) -> str:
        value = value.strip()
        if not 2 <= len(value) <= 120:
            raise ValueError("Nom invalide")
        return value

    @field_validator("address")
    @classmethod
    def _address(cls, value: str) -> str:
        value = value.strip()
        if not 4 <= len(value) <= 240:
            raise ValueError("Adresse invalide")
        return value

    @field_validator("description")
    @classmethod
    def _description(cls, value: Optional[str]) -> Optional[str]:
        if value is not None:
            value = value.strip()
            if len(value) > 2000:
                raise ValueError("Description trop longue")
        return value

    @field_validator("district")
    @classmethod
    def _district(cls, value: Optional[str]) -> Optional[str]:
        if value is not None:
            value = value.strip()
            if len(value) > 120:
                raise ValueError("Quartier trop long")
        return value

    @field_validator("cityId")
    @classmethod
    def _city(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Ville requise")
        return value

    @field_validator("coverImage")
    @classmethod
    def _cover(cls, value: Optional[str]) -> Optional[str]:
        if value is not None and len(value) > 500:
            raise ValueError("URL trop longue")
        return value

    @field_validator("phone")
    @classmethod
    def _phone(cls, value: Optional[str]) -> Optional[str]:
        if value is None or value == "":
            return None
        normalized = normalize_moroccan_phone(value)
        if normalized is None:
            raise ValueError("Numéro marocain invalide (ex. 0612345678)")
        return normalized

    @field_validator("timezone")
    @classmethod
    def _timezone(cls, value: str) -> str:
        value = value.strip()
        if not 3 <= len(value) <= 60:
            raise ValueError("Fuseau horaire invalide")
        try:
            ZoneInfo(value)
        except (ZoneInfoNotFoundError, ValueError):
            raise ValueError("Fuseau horaire invalide") from None
        return value


class UpdateSalonIn(BaseModel):
    name: Optional[str] = None
    description: Optional[str] = None
    address: Optional[str] = None
    district: Optional[str] = None
    cityId: Optional[str] = None
    cityName: Optional[str] = None
    latitude: Optional[float] = Field(default=None, ge=-90, le=90)
    longitude: Optional[float] = Field(default=None, ge=-180, le=180)
    phone: Optional[str] = None
    coverImage: Optional[str] = None
    audience: Optional[AudienceLiteral] = None
    timezone: Optional[str] = None

    @field_validator("cityName")
    @classmethod
    def _city_name(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        value = value.strip()
        if not 2 <= len(value) <= 120:
            raise ValueError("Ville invalide")
        return value

    @field_validator("phone")
    @classmethod
    def _phone(cls, value: Optional[str]) -> Optional[str]:
        if value is None or value == "":
            return None
        normalized = normalize_moroccan_phone(value)
        if normalized is None:
            raise ValueError("Numéro marocain invalide (ex. 0612345678)")
        return normalized

    @field_validator("timezone")
    @classmethod
    def _timezone(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        value = value.strip()
        if not 3 <= len(value) <= 60:
            raise ValueError("Fuseau horaire invalide")
        try:
            ZoneInfo(value)
        except (ZoneInfoNotFoundError, ValueError):
            raise ValueError("Fuseau horaire invalide") from None
        return value


class AddSalonImageIn(BaseModel):
    url: str
    position: Optional[int] = Field(default=None, ge=0, le=50)

    @field_validator("url")
    @classmethod
    def _url(cls, value: str) -> str:
        if not value.startswith(("http://", "https://")) or len(value) > 500:
            raise ValueError("URL invalide")
        return value
