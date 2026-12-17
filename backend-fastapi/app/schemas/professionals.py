from __future__ import annotations

from typing import Optional

from pydantic import BaseModel, Field, field_validator


def _clean(value: Optional[str]) -> Optional[str]:
    if value is None:
        return None
    value = value.strip()
    return value or None


class CreateProfessionalIn(BaseModel):
    displayName: str
    title: Optional[str] = Field(default=None, max_length=120)
    bio: Optional[str] = Field(default=None, max_length=1000)
    avatarUrl: Optional[str] = Field(default=None, max_length=500)
    userId: Optional[str] = None
    isActive: bool = True

    @field_validator("displayName")
    @classmethod
    def _name(cls, value: str) -> str:
        value = value.strip()
        if not 2 <= len(value) <= 120:
            raise ValueError("Nom invalide")
        return value

    @field_validator("title", "bio", "avatarUrl", "userId")
    @classmethod
    def _optional(cls, value: Optional[str]) -> Optional[str]:
        return _clean(value)


class UpdateProfessionalIn(BaseModel):
    displayName: Optional[str] = None
    title: Optional[str] = Field(default=None, max_length=120)
    bio: Optional[str] = Field(default=None, max_length=1000)
    avatarUrl: Optional[str] = Field(default=None, max_length=500)
    userId: Optional[str] = None  # accepted but ignored, like the Express API
    isActive: Optional[bool] = None

    @field_validator("displayName")
    @classmethod
    def _name(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        value = value.strip()
        if not 2 <= len(value) <= 120:
            raise ValueError("Nom invalide")
        return value

    @field_validator("title", "bio", "avatarUrl", "userId")
    @classmethod
    def _optional(cls, value: Optional[str]) -> Optional[str]:
        return _clean(value)


class ServiceAssignmentIn(BaseModel):
    serviceIds: list[str] = Field(default_factory=list, max_length=100)
