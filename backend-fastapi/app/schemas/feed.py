from __future__ import annotations

from typing import Optional

from pydantic import BaseModel, Field, field_validator


class FeedQuery(BaseModel):
    theme: Optional[str] = None
    city: Optional[str] = None
    page: int = Field(default=1, ge=1)
    limit: int = Field(default=10, ge=1, le=30)

    @field_validator("theme", "city")
    @classmethod
    def _trim(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        value = value.strip()
        return value or None


class PostCommentIn(BaseModel):
    body: str

    @field_validator("body")
    @classmethod
    def _body(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Le commentaire est vide")
        if len(value) > 1000:
            raise ValueError("Commentaire trop long (1000 caractères max)")
        return value
