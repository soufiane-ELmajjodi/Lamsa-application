from __future__ import annotations

from typing import Optional

from pydantic import BaseModel, Field


class CreateReviewIn(BaseModel):
    bookingId: str = Field(min_length=1)
    rating: int = Field(ge=1, le=5)
    comment: Optional[str] = Field(default=None, max_length=1000)


class ReviewListQuery(BaseModel):
    page: int = Field(default=1, ge=1)
    limit: int = Field(default=20, ge=1, le=50)
