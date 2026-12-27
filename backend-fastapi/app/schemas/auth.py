from __future__ import annotations

import re
from typing import Literal, Optional

from pydantic import BaseModel, EmailStr, Field, field_validator, model_validator

E164_MOROCCO = re.compile(r"^\+212[5-7]\d{8}$")
EMAIL_RE = re.compile(r"^[\w.+-]+@[\w-]+\.[\w.-]+$")
VerificationChannel = Literal["EMAIL", "PHONE"]
BusinessCategory = Literal[
    "barber",
    "hairdresser",
    "beauty",
    "massage",
    "spa",
    "facial",
    "nails",
    "lashes_brows",
    "body",
    "other",
]


def normalize_moroccan_phone(raw: str) -> Optional[str]:
    cleaned = re.sub(r"[\s.\-]", "", raw)
    digits = cleaned
    if digits.startswith("+212"):
        digits = digits[4:]
    elif digits.startswith("00212"):
        digits = digits[5:]
    elif digits.startswith("212"):
        digits = digits[3:]
    elif digits.startswith("0"):
        digits = digits[1:]
    if not re.fullmatch(r"[5-7]\d{8}", digits):
        return None
    e164 = f"+212{digits}"
    return e164 if E164_MOROCCO.fullmatch(e164) else None


class _Base(BaseModel):
    model_config = {"str_strip_whitespace": True}


class RegisterBusinessIn(_Base):
    name: str
    address: str
    city: str
    description: Optional[str] = None
    coverImage: Optional[str] = None
    latitude: Optional[float] = Field(default=None, ge=-90, le=90)
    longitude: Optional[float] = Field(default=None, ge=-180, le=180)
    businessCategories: list[BusinessCategory] = Field(min_length=1, max_length=10)
    specialties: list[str] = Field(default_factory=list, max_length=40)

    @field_validator("name")
    @classmethod
    def _business_name(cls, value: str) -> str:
        if not 2 <= len(value) <= 120:
            raise ValueError("Nom du salon invalide")
        return value

    @field_validator("address")
    @classmethod
    def _address(cls, value: str) -> str:
        if not 4 <= len(value) <= 240:
            raise ValueError("Adresse invalide")
        return value

    @field_validator("city")
    @classmethod
    def _city(cls, value: str) -> str:
        if not 2 <= len(value) <= 120:
            raise ValueError("Ville invalide")
        return value

    @field_validator("description")
    @classmethod
    def _description(cls, value: Optional[str]) -> Optional[str]:
        if value is not None and len(value) > 2000:
            raise ValueError("Description trop longue")
        return value or None

    @field_validator("coverImage")
    @classmethod
    def _cover_image(cls, value: Optional[str]) -> Optional[str]:
        if value is None or value == "":
            return None
        if len(value) > 500 or not value.startswith(("https://", "http://")):
            raise ValueError("URL du logo invalide")
        return value

    @field_validator("specialties")
    @classmethod
    def _specialties(cls, value: list[str]) -> list[str]:
        cleaned = [item.strip() for item in value]
        if any(not item or len(item) > 120 for item in cleaned):
            raise ValueError("Prestation invalide")
        if len({item.casefold() for item in cleaned}) != len(cleaned):
            raise ValueError("Les prestations ne doivent pas être répétées")
        return cleaned

    @field_validator("businessCategories")
    @classmethod
    def _unique_categories(cls, value: list[BusinessCategory]) -> list[BusinessCategory]:
        if len(set(value)) != len(value):
            raise ValueError("Les activités ne doivent pas être répétées")
        return value


class RegisterIn(_Base):
    fullName: str
    email: Optional[EmailStr] = None
    password: str
    phone: Optional[str] = None
    role: Literal["CLIENT", "SALON_OWNER"] = "CLIENT"
    verificationChannel: VerificationChannel = "EMAIL"
    planCode: Optional[Literal["BASIC", "PRO", "BUSINESS"]] = None
    businessProfile: Optional[RegisterBusinessIn] = None

    @model_validator(mode="after")
    def _business_profile_matches_role(self) -> "RegisterIn":
        if self.role == "SALON_OWNER" and self.businessProfile is None:
            raise ValueError("Le profil de votre établissement est requis")
        if self.role == "CLIENT" and self.businessProfile is not None:
            raise ValueError("Un compte client ne peut pas contenir de profil professionnel")
        if self.role == "SALON_OWNER" and not self.phone:
            raise ValueError("Le téléphone de l’établissement est requis")
        if self.verificationChannel == "EMAIL" and not self.email:
            raise ValueError("Adresse e-mail requise")
        if self.verificationChannel == "PHONE" and not self.phone:
            raise ValueError("Numéro de téléphone requis")
        if self.role == "CLIENT":
            # Client registration is intentionally unchanged: plan selection
            # only applies to new professional accounts.
            self.planCode = None
        return self

    @field_validator("fullName")
    @classmethod
    def _name(cls, value: str) -> str:
        if not 2 <= len(value) <= 120:
            raise ValueError("Nom trop court")
        return value

    @field_validator("email")
    @classmethod
    def _email(cls, value: Optional[str]) -> Optional[str]:
        return value.strip().lower() if value else None

    @field_validator("password")
    @classmethod
    def _password(cls, value: str) -> str:
        if len(value) < 8:
            raise ValueError("Le mot de passe doit contenir au moins 8 caractères")
        if len(value) > 128:
            raise ValueError("Mot de passe trop long")
        # bcrypt only accepts 72 UTF-8 bytes; reject earlier with a 400.
        if len(value.encode("utf-8")) > 72:
            raise ValueError("Mot de passe trop long (72 octets maximum)")
        if not re.search(r"[A-Za-z]", value):
            raise ValueError("Ajoutez au moins une lettre")
        if not re.search(r"\d", value):
            raise ValueError("Ajoutez au moins un chiffre")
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


class LoginIn(_Base):
    email: Optional[EmailStr] = None
    identifier: Optional[str] = None
    password: str

    @model_validator(mode="after")
    def _identifier(self) -> "LoginIn":
        raw = (self.identifier or "").strip()
        if not raw and self.email:
            raw = str(self.email)
        if not raw:
            raise ValueError("E-mail ou numéro de téléphone requis")
        if "@" in raw:
            normalized = raw.lower()
            if not EMAIL_RE.fullmatch(normalized):
                raise ValueError("E-mail invalide")
            self.identifier = normalized
            self.email = normalized
        else:
            normalized_phone = normalize_moroccan_phone(raw)
            if normalized_phone is None:
                raise ValueError("Numéro marocain invalide (ex. 0612345678)")
            self.identifier = normalized_phone
        return self

    @field_validator("password")
    @classmethod
    def _password(cls, value: str) -> str:
        if len(value) < 1 or len(value) > 128:
            raise ValueError("Mot de passe requis")
        return value


class RefreshIn(_Base):
    refreshToken: str

    @field_validator("refreshToken")
    @classmethod
    def _token(cls, value: str) -> str:
        if len(value) < 20:
            raise ValueError("Jeton de rafraîchissement requis")
        return value


class ForgotPasswordIn(_Base):
    email: EmailStr

    @field_validator("email")
    @classmethod
    def _email(cls, value: str) -> str:
        return value.strip().lower()


class VerifyEmailIn(_Base):
    email: EmailStr
    code: str

    @field_validator("email")
    @classmethod
    def _email(cls, value: str) -> str:
        return value.strip().lower()

    @field_validator("code")
    @classmethod
    def _code(cls, value: str) -> str:
        value = value.strip()
        if not re.fullmatch(r"\d{6}", value):
            raise ValueError("Le code doit contenir 6 chiffres")
        return value


class ResendVerificationIn(_Base):
    email: EmailStr

    @field_validator("email")
    @classmethod
    def _email(cls, value: str) -> str:
        return value.strip().lower()


class ResetPasswordIn(_Base):
    email: EmailStr
    code: str
    newPassword: str

    @field_validator("email")
    @classmethod
    def _email(cls, value: str) -> str:
        return value.strip().lower()

    @field_validator("code")
    @classmethod
    def _code(cls, value: str) -> str:
        value = value.strip()
        if not re.fullmatch(r"\d{6}", value):
            raise ValueError("Le code doit contenir 6 chiffres")
        return value

    @field_validator("newPassword")
    @classmethod
    def _password(cls, value: str) -> str:
        if len(value) < 8:
            raise ValueError("Le mot de passe doit contenir au moins 8 caractères")
        if len(value) > 128:
            raise ValueError("Mot de passe trop long")
        # bcrypt only accepts 72 UTF-8 bytes; reject earlier with a 400.
        if len(value.encode("utf-8")) > 72:
            raise ValueError("Mot de passe trop long (72 octets maximum)")
        if not re.search(r"[A-Za-z]", value):
            raise ValueError("Ajoutez au moins une lettre")
        if not re.search(r"\d", value):
            raise ValueError("Ajoutez au moins un chiffre")
        return value


class VerifyOtpIn(_Base):
    identifier: str
    channel: VerificationChannel = "EMAIL"
    code: str

    @field_validator("identifier")
    @classmethod
    def _identifier(cls, value: str, info):
        raw = value.strip()
        if not raw:
            raise ValueError("Identifiant requis")
        return raw.lower() if "@" in raw else raw

    @field_validator("code")
    @classmethod
    def _code(cls, value: str) -> str:
        value = value.strip()
        if not re.fullmatch(r"\d{6}", value):
            raise ValueError("Le code doit contenir 6 chiffres")
        return value

    @model_validator(mode="after")
    def _normalized(self) -> "VerifyOtpIn":
        if self.channel == "EMAIL":
            if "@" not in self.identifier or not EMAIL_RE.fullmatch(self.identifier):
                raise ValueError("Adresse e-mail invalide")
            self.identifier = self.identifier.lower()
        else:
            phone = normalize_moroccan_phone(self.identifier)
            if phone is None:
                raise ValueError("Numéro marocain invalide")
            self.identifier = phone
        return self


class SocialGoogleIn(_Base):
    """ID token issued by the Google Sign-In SDK on the device."""

    idToken: str

    @field_validator("idToken")
    @classmethod
    def _id_token(cls, value: str) -> str:
        if not 20 <= len(value) <= 8192:
            raise ValueError("Jeton Google requis")
        return value


class SocialAppleIn(_Base):
    """Identity token issued by Sign in with Apple on the device."""

    identityToken: str
    nonce: Optional[str] = None
    fullName: Optional[str] = None

    @field_validator("identityToken")
    @classmethod
    def _identity_token(cls, value: str) -> str:
        if not 20 <= len(value) <= 8192:
            raise ValueError("Jeton Apple requis")
        return value

    @field_validator("nonce")
    @classmethod
    def _nonce(cls, value: Optional[str]) -> Optional[str]:
        if value is None or value == "":
            return None
        if len(value) > 256:
            raise ValueError("Nonce invalide")
        return value

    @field_validator("fullName")
    @classmethod
    def _full_name(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        cleaned = " ".join(value.split())
        return cleaned[:120] or None


class SocialCompleteIn(_Base):
    """Only the details the provider did not supply: role and phone."""

    registrationToken: str
    role: Literal["CLIENT", "SALON_OWNER"] = "CLIENT"
    phone: Optional[str] = None
    businessProfile: Optional[RegisterBusinessIn] = None

    @field_validator("registrationToken")
    @classmethod
    def _registration_token(cls, value: str) -> str:
        if not 20 <= len(value) <= 8192:
            raise ValueError("Jeton d’inscription requis")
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

    @model_validator(mode="after")
    def _profile_matches_role(self) -> "SocialCompleteIn":
        if self.role == "SALON_OWNER" and self.businessProfile is None:
            raise ValueError("Le profil de votre établissement est requis")
        if self.role == "SALON_OWNER" and not self.phone:
            raise ValueError("Le téléphone de l’établissement est requis")
        if self.role == "CLIENT" and self.businessProfile is not None:
            raise ValueError(
                "Un compte client ne peut pas contenir de profil professionnel"
            )
        return self


class ResendOtpIn(_Base):
    identifier: str
    channel: VerificationChannel = "EMAIL"

    @field_validator("identifier")
    @classmethod
    def _identifier(cls, value: str) -> str:
        return value.strip()

    @model_validator(mode="after")
    def _normalized(self) -> "ResendOtpIn":
        if self.channel == "EMAIL":
            if "@" not in self.identifier or not EMAIL_RE.fullmatch(self.identifier):
                raise ValueError("Adresse e-mail invalide")
            self.identifier = self.identifier.lower()
        else:
            phone = normalize_moroccan_phone(self.identifier)
            if phone is None:
                raise ValueError("Numéro marocain invalide")
            self.identifier = phone
        return self
