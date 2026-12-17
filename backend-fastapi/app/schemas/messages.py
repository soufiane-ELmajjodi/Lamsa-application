from __future__ import annotations

from typing import Optional

from pydantic import BaseModel, Field, field_validator, model_validator


class StartConversationIn(BaseModel):
    salonId: Optional[str] = None
    clientId: Optional[str] = None
    professionalId: Optional[str] = None
    message: Optional[str] = Field(default=None, max_length=2000)

    @model_validator(mode="after")
    def _has_target(self) -> "StartConversationIn":
        if not self.salonId and not self.clientId:
            raise ValueError("Indiquez un salon ou un client.")
        return self


class SendMessageIn(BaseModel):
    body: str

    @field_validator("body")
    @classmethod
    def _body(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Le message est vide.")
        if len(value) > 2000:
            raise ValueError("Message trop long (2000 caractères max).")
        return value
