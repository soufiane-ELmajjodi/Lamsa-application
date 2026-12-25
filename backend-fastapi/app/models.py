"""SQLAlchemy models mirroring the existing Prisma-managed PostgreSQL schema.

The database is shared with the Express backend: table and column names, enum
types and constraints must stay exactly as Prisma created them.
Do not run create_all() against a production database; the schema is owned by
the Prisma migrations (backend/prisma/migrations).
"""

from __future__ import annotations

import enum
from typing import Optional
from datetime import date, datetime, timezone
from decimal import Decimal

from sqlalchemy import (
    ARRAY,
    UniqueConstraint,
    Boolean,
    Date,
    DateTime,
    Enum,
    Float,
    ForeignKey,
    Index,
    Integer,
    JSON,
    Numeric,
    String,
    Text,
)
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship
from sqlalchemy.types import TypeDecorator


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


class Base(DeclarativeBase):
    pass


# --------------------------------------------------------------- PostgreSQL enums
# native_enum + create_type=False: the types already exist (created by Prisma).
class Role(str, enum.Enum):
    CLIENT = "CLIENT"
    SALON_OWNER = "SALON_OWNER"
    PROFESSIONAL = "PROFESSIONAL"
    ADMIN = "ADMIN"


class Audience(str, enum.Enum):
    MEN = "MEN"
    WOMEN = "WOMEN"
    ALL = "ALL"


class SalonStatus(str, enum.Enum):
    PENDING = "PENDING"
    APPROVED = "APPROVED"
    SUSPENDED = "SUSPENDED"


class BookingStatus(str, enum.Enum):
    PENDING = "PENDING"
    CONFIRMED = "CONFIRMED"
    COMPLETED = "COMPLETED"
    CANCELLED = "CANCELLED"
    REJECTED = "REJECTED"
    NO_SHOW = "NO_SHOW"


def _pg_enum(python_enum, name: str) -> Enum:
    return Enum(
        python_enum,
        name=name,
        native_enum=True,
        create_constraint=False,
        validate_strings=True,
    )


RoleType = _pg_enum(Role, "Role")
AudienceType = _pg_enum(Audience, "Audience")
SalonStatusType = _pg_enum(SalonStatus, "SalonStatus")
BookingStatusType = _pg_enum(BookingStatus, "BookingStatus")


class UTCDateTime(TypeDecorator):
    """timestamptz that always comes back timezone-aware in UTC."""

    impl = DateTime(timezone=True)
    cache_ok = True

    def process_result_value(self, value, dialect):  # noqa: ANN001
        if value is not None and value.tzinfo is None:
            return value.replace(tzinfo=timezone.utc)
        return value


class TimestampsMixin:
    createdAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )
    updatedAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, onupdate=utcnow
    )


# ------------------------------------------------------------------------- models
class User(TimestampsMixin, Base):
    __tablename__ = "User"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    fullName: Mapped[str] = mapped_column(Text, nullable=False)
    email: Mapped[Optional[str]] = mapped_column(Text, unique=True)
    phone: Mapped[Optional[str]] = mapped_column(Text, unique=True)
    avatarUrl: Mapped[Optional[str]] = mapped_column(Text)
    passwordHash: Mapped[str] = mapped_column(Text, nullable=False)
    role: Mapped[Role] = mapped_column(RoleType, nullable=False, default=Role.CLIENT)
    isActive: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    emailVerifiedAt: Mapped[Optional[datetime]] = mapped_column(UTCDateTime())
    phoneVerifiedAt: Mapped[Optional[datetime]] = mapped_column(UTCDateTime())

    salons: Mapped[list["Salon"]] = relationship(back_populates="owner")


class EmailOtp(Base):
    """Hashed 6-digit codes for email verification and password reset."""

    __tablename__ = "EmailOtp"
    __table_args__ = (
        Index("EmailOtp_user_purpose_created_idx", "userId", "purpose", "createdAt"),
    )

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    userId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), nullable=False
    )
    purpose: Mapped[str] = mapped_column(Text, nullable=False)
    codeHash: Mapped[str] = mapped_column(Text, nullable=False)
    expiresAt: Mapped[datetime] = mapped_column(UTCDateTime(), nullable=False)
    consumedAt: Mapped[Optional[datetime]] = mapped_column(UTCDateTime())
    attempts: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    createdAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )


class City(TimestampsMixin, Base):
    __tablename__ = "City"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    name: Mapped[str] = mapped_column(Text, nullable=False, unique=True)
    slug: Mapped[str] = mapped_column(Text, nullable=False, unique=True)
    region: Mapped[Optional[str]] = mapped_column(Text)
    latitude: Mapped[Optional[float]] = mapped_column(Float)
    longitude: Mapped[Optional[float]] = mapped_column(Float)

    salons: Mapped[list["Salon"]] = relationship(back_populates="city")


class Category(TimestampsMixin, Base):
    __tablename__ = "Category"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    name: Mapped[str] = mapped_column(Text, nullable=False, unique=True)
    slug: Mapped[str] = mapped_column(Text, nullable=False, unique=True)
    icon: Mapped[Optional[str]] = mapped_column(Text)
    audience: Mapped[Audience] = mapped_column(AudienceType, nullable=False, default=Audience.ALL)
    position: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    isActive: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)


class Salon(TimestampsMixin, Base):
    __tablename__ = "Salon"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    ownerId: Mapped[str] = mapped_column(ForeignKey("User.id", ondelete="CASCADE"), nullable=False)
    name: Mapped[str] = mapped_column(Text, nullable=False)
    slug: Mapped[str] = mapped_column(Text, nullable=False, unique=True)
    description: Mapped[Optional[str]] = mapped_column(Text)
    address: Mapped[str] = mapped_column(Text, nullable=False)
    district: Mapped[Optional[str]] = mapped_column(Text)
    cityId: Mapped[str] = mapped_column(ForeignKey("City.id", ondelete="RESTRICT"), nullable=False)
    latitude: Mapped[Optional[float]] = mapped_column(Float)
    longitude: Mapped[Optional[float]] = mapped_column(Float)
    phone: Mapped[Optional[str]] = mapped_column(Text)
    coverImage: Mapped[Optional[str]] = mapped_column(Text)
    businessCategories: Mapped[list[str]] = mapped_column(
        ARRAY(Text), nullable=False, default=list
    )
    specialties: Mapped[list[str]] = mapped_column(ARRAY(Text), nullable=False, default=list)
    audience: Mapped[Audience] = mapped_column(AudienceType, nullable=False, default=Audience.ALL)
    status: Mapped[SalonStatus] = mapped_column(
        SalonStatusType, nullable=False, default=SalonStatus.PENDING
    )
    timezone: Mapped[str] = mapped_column(Text, nullable=False, default="Africa/Casablanca")
    ratingAvg: Mapped[Optional[Decimal]] = mapped_column(Numeric(3, 2))
    ratingCount: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    minPrice: Mapped[Optional[Decimal]] = mapped_column(Numeric(10, 2))

    # Provenance: "LHLA9" for registered salons, "GOOGLE" for places imported
    # from Google Maps. Google ratings stay separate from Lamsa reviews so the
    # app never presents them as first-party ratings.
    source: Mapped[str] = mapped_column(Text, nullable=False, default="LHLA9")
    googlePlaceId: Mapped[Optional[str]] = mapped_column(Text, unique=True)
    googleMapsUrl: Mapped[Optional[str]] = mapped_column(Text)
    googleRating: Mapped[Optional[Decimal]] = mapped_column(Numeric(2, 1))
    googleRatingCount: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    importedAt: Mapped[Optional[datetime]] = mapped_column(UTCDateTime())

    owner: Mapped[User] = relationship(back_populates="salons")
    city: Mapped[City] = relationship(back_populates="salons")
    services: Mapped[list["Service"]] = relationship(
        back_populates="salon", cascade="all, delete-orphan"
    )
    staff: Mapped[list["Professional"]] = relationship(
        back_populates="salon", cascade="all, delete-orphan"
    )
    images: Mapped[list["SalonImage"]] = relationship(
        back_populates="salon", cascade="all, delete-orphan"
    )
    opening_hours: Mapped[list["OpeningHour"]] = relationship(
        back_populates="salon", cascade="all, delete-orphan"
    )
    exceptions: Mapped[list["AvailabilityException"]] = relationship(
        back_populates="salon", cascade="all, delete-orphan"
    )


class SalonImage(Base):
    __tablename__ = "SalonImage"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    salonId: Mapped[str] = mapped_column(
        ForeignKey("Salon.id", ondelete="CASCADE"), nullable=False
    )
    url: Mapped[str] = mapped_column(Text, nullable=False)
    position: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    createdAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )

    salon: Mapped[Salon] = relationship(back_populates="images")


class Department(TimestampsMixin, Base):
    """An owner-defined department grouping services inside one salon."""

    __tablename__ = "Department"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    salonId: Mapped[str] = mapped_column(
        ForeignKey("Salon.id", ondelete="CASCADE"), nullable=False
    )
    name: Mapped[str] = mapped_column(Text, nullable=False)
    description: Mapped[Optional[str]] = mapped_column(Text)
    isActive: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)

    salon: Mapped[Salon] = relationship()
    services: Mapped[list["Service"]] = relationship(back_populates="department")


class Promotion(TimestampsMixin, Base):
    """A time-boxed promotion or discount for one service or the whole salon."""

    __tablename__ = "Promotion"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    salonId: Mapped[str] = mapped_column(
        ForeignKey("Salon.id", ondelete="CASCADE"), nullable=False
    )
    serviceId: Mapped[Optional[str]] = mapped_column(
        ForeignKey("Service.id", ondelete="CASCADE")
    )
    title: Mapped[str] = mapped_column(Text, nullable=False)
    description: Mapped[Optional[str]] = mapped_column(Text)
    kind: Mapped[str] = mapped_column(Text, nullable=False, default="PROMOTION")
    discountType: Mapped[str] = mapped_column(Text, nullable=False, default="PERCENT")
    value: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    startsAt: Mapped[datetime] = mapped_column(UTCDateTime(), nullable=False)
    endsAt: Mapped[datetime] = mapped_column(UTCDateTime(), nullable=False)
    isActive: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)

    salon: Mapped[Salon] = relationship()
    service: Mapped[Optional[Service]] = relationship()


class Service(TimestampsMixin, Base):
    __tablename__ = "Service"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    salonId: Mapped[str] = mapped_column(
        ForeignKey("Salon.id", ondelete="CASCADE"), nullable=False
    )
    categoryId: Mapped[Optional[str]] = mapped_column(
        ForeignKey("Category.id", ondelete="SET NULL")
    )
    departmentId: Mapped[Optional[str]] = mapped_column(
        ForeignKey("Department.id", ondelete="SET NULL")
    )
    name: Mapped[str] = mapped_column(Text, nullable=False)
    description: Mapped[Optional[str]] = mapped_column(Text)
    price: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    durationMinutes: Mapped[int] = mapped_column(Integer, nullable=False)
    audience: Mapped[Audience] = mapped_column(AudienceType, nullable=False, default=Audience.ALL)
    isActive: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)

    salon: Mapped[Salon] = relationship(back_populates="services")
    category: Mapped[Optional[Category]] = relationship()
    department: Mapped[Optional[Department]] = relationship(back_populates="services")
    professionals: Mapped[list["Professional"]] = relationship(
        secondary="ProfessionalService", back_populates="services"
    )


class Professional(TimestampsMixin, Base):
    __tablename__ = "Professional"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    salonId: Mapped[str] = mapped_column(
        ForeignKey("Salon.id", ondelete="CASCADE"), nullable=False
    )
    userId: Mapped[Optional[str]] = mapped_column(
        ForeignKey("User.id", ondelete="SET NULL"), unique=True
    )
    displayName: Mapped[str] = mapped_column(Text, nullable=False)
    title: Mapped[Optional[str]] = mapped_column(Text)
    bio: Mapped[Optional[str]] = mapped_column(Text)
    avatarUrl: Mapped[Optional[str]] = mapped_column(Text)
    isActive: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    ratingAvg: Mapped[Optional[Decimal]] = mapped_column(Numeric(3, 2))
    ratingCount: Mapped[int] = mapped_column(Integer, nullable=False, default=0)

    salon: Mapped[Salon] = relationship(back_populates="staff")
    services: Mapped[list[Service]] = relationship(
        secondary="ProfessionalService", back_populates="professionals"
    )
    user: Mapped[Optional[User]] = relationship()
    reviews: Mapped[list["Review"]] = relationship(back_populates="professional")
    exceptions: Mapped[list["AvailabilityException"]] = relationship(
        back_populates="professional"
    )
    schedules: Mapped[list["ProfessionalSchedule"]] = relationship(
        back_populates="professional", cascade="all, delete-orphan"
    )


class ProfessionalService(Base):
    __tablename__ = "ProfessionalService"

    professionalId: Mapped[str] = mapped_column(
        ForeignKey("Professional.id", ondelete="CASCADE"), primary_key=True
    )
    serviceId: Mapped[str] = mapped_column(
        ForeignKey("Service.id", ondelete="CASCADE"), primary_key=True
    )


class ProfessionalSchedule(TimestampsMixin, Base):
    """Weekly availability for an employee account, overriding salon hours."""

    __tablename__ = "ProfessionalSchedule"
    __table_args__ = (
        UniqueConstraint("professionalId", "dayOfWeek", name="ProfessionalSchedule_day_key"),
    )

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    professionalId: Mapped[str] = mapped_column(
        ForeignKey("Professional.id", ondelete="CASCADE"), nullable=False
    )
    dayOfWeek: Mapped[int] = mapped_column(Integer, nullable=False)
    isClosed: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    opensAtMinutes: Mapped[int] = mapped_column(Integer, nullable=False, default=540)
    closesAtMinutes: Mapped[int] = mapped_column(Integer, nullable=False, default=1200)

    professional: Mapped[Professional] = relationship(back_populates="schedules")


class OpeningHour(TimestampsMixin, Base):
    __tablename__ = "OpeningHour"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    salonId: Mapped[str] = mapped_column(
        ForeignKey("Salon.id", ondelete="CASCADE"), nullable=False
    )
    dayOfWeek: Mapped[int] = mapped_column(Integer, nullable=False)
    isClosed: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    opensAtMinutes: Mapped[int] = mapped_column(Integer, nullable=False, default=540)
    closesAtMinutes: Mapped[int] = mapped_column(Integer, nullable=False, default=1200)

    salon: Mapped[Salon] = relationship(back_populates="opening_hours")


class AvailabilityException(Base):
    __tablename__ = "AvailabilityException"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    salonId: Mapped[str] = mapped_column(
        ForeignKey("Salon.id", ondelete="CASCADE"), nullable=False
    )
    professionalId: Mapped[Optional[str]] = mapped_column(
        ForeignKey("Professional.id", ondelete="CASCADE")
    )
    date: Mapped[date] = mapped_column(Date, nullable=False)
    isClosed: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    opensAtMinutes: Mapped[Optional[int]] = mapped_column(Integer)
    closesAtMinutes: Mapped[Optional[int]] = mapped_column(Integer)
    reason: Mapped[Optional[str]] = mapped_column(Text)
    createdAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )

    salon: Mapped[Salon] = relationship(back_populates="exceptions")
    professional: Mapped[Optional[Professional]] = relationship(back_populates="exceptions")


class Booking(Base):
    __tablename__ = "Booking"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    clientId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), nullable=False
    )
    salonId: Mapped[str] = mapped_column(
        ForeignKey("Salon.id", ondelete="CASCADE"), nullable=False
    )
    serviceId: Mapped[str] = mapped_column(
        ForeignKey("Service.id", ondelete="RESTRICT"), nullable=False
    )
    professionalId: Mapped[Optional[str]] = mapped_column(
        ForeignKey("Professional.id", ondelete="SET NULL")
    )
    startAt: Mapped[datetime] = mapped_column(UTCDateTime(), nullable=False)
    endAt: Mapped[datetime] = mapped_column(UTCDateTime(), nullable=False)
    status: Mapped[BookingStatus] = mapped_column(
        BookingStatusType, nullable=False, default=BookingStatus.PENDING
    )
    totalPrice: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    originalPrice: Mapped[Optional[Decimal]] = mapped_column(Numeric(10, 2))
    discountAmount: Mapped[Decimal] = mapped_column(
        Numeric(10, 2), nullable=False, default=0, server_default="0"
    )
    promotionId: Mapped[Optional[str]] = mapped_column(
        ForeignKey("Promotion.id", ondelete="SET NULL")
    )
    currency: Mapped[str] = mapped_column(Text, nullable=False, default="MAD")
    notes: Mapped[Optional[str]] = mapped_column(Text)
    cancelledAt: Mapped[Optional[datetime]] = mapped_column(UTCDateTime())
    cancelledById: Mapped[Optional[str]] = mapped_column(Text)
    createdAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )
    updatedAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, onupdate=utcnow
    )

    salon: Mapped[Salon] = relationship()
    service: Mapped[Service] = relationship()
    professional: Mapped[Optional[Professional]] = relationship()
    client: Mapped[User] = relationship()
    promotion: Mapped[Optional[Promotion]] = relationship()


class Review(TimestampsMixin, Base):
    __tablename__ = "Review"
    __table_args__ = (
        Index(
            "Review_professionalId_isPublished_createdAt_idx",
            "professionalId",
            "isPublished",
            "createdAt",
        ),
    )

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    salonId: Mapped[str] = mapped_column(
        ForeignKey("Salon.id", ondelete="CASCADE"), nullable=False
    )
    clientId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), nullable=False
    )
    bookingId: Mapped[str] = mapped_column(
        ForeignKey("Booking.id", ondelete="CASCADE"), nullable=False, unique=True
    )
    professionalId: Mapped[Optional[str]] = mapped_column(
        ForeignKey("Professional.id", ondelete="SET NULL")
    )
    rating: Mapped[int] = mapped_column(Integer, nullable=False)
    comment: Mapped[Optional[str]] = mapped_column(Text)
    isPublished: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)

    salon: Mapped[Salon] = relationship()
    client: Mapped[User] = relationship()
    booking: Mapped[Booking] = relationship()
    professional: Mapped[Optional[Professional]] = relationship(
        back_populates="reviews"
    )


class Notification(Base):
    __tablename__ = "Notification"
    __table_args__ = (
        Index("Notification_user_created_idx", "userId", "createdAt"),
        Index("Notification_user_unread_idx", "userId", "isRead"),
    )

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    userId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), nullable=False
    )
    type: Mapped[str] = mapped_column(Text, nullable=False)
    title: Mapped[str] = mapped_column(Text, nullable=False)
    body: Mapped[str] = mapped_column(Text, nullable=False)
    referenceId: Mapped[Optional[str]] = mapped_column(Text)
    data: Mapped[Optional[dict]] = mapped_column(JSON)
    isRead: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    readAt: Mapped[Optional[datetime]] = mapped_column(UTCDateTime())
    createdAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )


class Favorite(Base):
    __tablename__ = "Favorite"

    userId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), primary_key=True
    )
    salonId: Mapped[str] = mapped_column(
        ForeignKey("Salon.id", ondelete="CASCADE"), primary_key=True
    )
    createdAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )
    # Null until the user consults their favorites: drives the heart badge.
    seenAt: Mapped[Optional[datetime]] = mapped_column(UTCDateTime())

    salon: Mapped[Salon] = relationship()


class Post(TimestampsMixin, Base):
    """A photo/video published by a salon for the discovery feed."""

    __tablename__ = "Post"
    __table_args__ = (
        Index("Post_salon_created_idx", "salonId", "createdAt"),
        Index("Post_theme_created_idx", "theme", "createdAt"),
    )

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    salonId: Mapped[str] = mapped_column(
        ForeignKey("Salon.id", ondelete="CASCADE"), nullable=False
    )
    authorId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), nullable=False
    )
    mediaUrl: Mapped[str] = mapped_column(Text, nullable=False)
    mediaType: Mapped[str] = mapped_column(Text, nullable=False, default="IMAGE")
    caption: Mapped[Optional[str]] = mapped_column(Text)
    theme: Mapped[Optional[str]] = mapped_column(Text)
    likeCount: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    commentCount: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    isActive: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)

    salon: Mapped[Salon] = relationship()
    author: Mapped[User] = relationship()


class PostLike(Base):
    __tablename__ = "PostLike"

    userId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), primary_key=True
    )
    postId: Mapped[str] = mapped_column(
        ForeignKey("Post.id", ondelete="CASCADE"), primary_key=True
    )
    createdAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )

    post: Mapped[Post] = relationship()


class PostComment(Base):
    __tablename__ = "PostComment"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    postId: Mapped[str] = mapped_column(
        ForeignKey("Post.id", ondelete="CASCADE"), nullable=False
    )
    userId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), nullable=False
    )
    body: Mapped[str] = mapped_column(Text, nullable=False)
    createdAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )

    post: Mapped[Post] = relationship()
    user: Mapped[User] = relationship()


class Story(TimestampsMixin, Base):
    """A 24-hour photo/video story published by a salon."""

    __tablename__ = "Story"
    __table_args__ = (
        Index("Story_salon_created_idx", "salonId", "createdAt"),
        Index("Story_expiry_idx", "expiresAt", "isActive"),
    )

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    salonId: Mapped[str] = mapped_column(
        ForeignKey("Salon.id", ondelete="CASCADE"), nullable=False
    )
    authorId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), nullable=False
    )
    mediaUrl: Mapped[str] = mapped_column(Text, nullable=False)
    mediaType: Mapped[str] = mapped_column(Text, nullable=False, default="IMAGE")
    caption: Mapped[Optional[str]] = mapped_column(Text)
    expiresAt: Mapped[datetime] = mapped_column(UTCDateTime(), nullable=False)
    isActive: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)

    salon: Mapped[Salon] = relationship()
    author: Mapped[User] = relationship()
    views: Mapped[list["StoryView"]] = relationship(
        back_populates="story", cascade="all, delete-orphan"
    )
    likes: Mapped[list["StoryLike"]] = relationship(
        back_populates="story", cascade="all, delete-orphan"
    )


class StoryView(Base):
    __tablename__ = "StoryView"

    userId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), primary_key=True
    )
    storyId: Mapped[str] = mapped_column(
        ForeignKey("Story.id", ondelete="CASCADE"), primary_key=True
    )
    viewedAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )

    story: Mapped[Story] = relationship(back_populates="views")


class StoryLike(Base):
    __tablename__ = "StoryLike"

    userId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), primary_key=True
    )
    storyId: Mapped[str] = mapped_column(
        ForeignKey("Story.id", ondelete="CASCADE"), primary_key=True
    )
    createdAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )

    story: Mapped[Story] = relationship(back_populates="likes")


class RefreshToken(Base):
    __tablename__ = "RefreshToken"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    userId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), nullable=False
    )
    tokenHash: Mapped[str] = mapped_column(Text, nullable=False, unique=True)
    expiresAt: Mapped[datetime] = mapped_column(UTCDateTime(), nullable=False)
    revokedAt: Mapped[Optional[datetime]] = mapped_column(UTCDateTime())
    replacedByTokenId: Mapped[Optional[str]] = mapped_column(Text)
    createdByIp: Mapped[Optional[str]] = mapped_column(Text)
    userAgent: Mapped[Optional[str]] = mapped_column(Text)
    createdAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )


class PasswordResetToken(Base):
    __tablename__ = "PasswordResetToken"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    userId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), nullable=False
    )
    tokenHash: Mapped[str] = mapped_column(Text, nullable=False, unique=True)
    expiresAt: Mapped[datetime] = mapped_column(UTCDateTime(), nullable=False)
    usedAt: Mapped[Optional[datetime]] = mapped_column(UTCDateTime())
    createdAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )


class Conversation(TimestampsMixin, Base):
    """One thread per client and salon; the owner/staff answer their clients."""

    __tablename__ = "Conversation"
    __table_args__ = (
        UniqueConstraint("clientId", "salonId", name="Conversation_client_salon_key"),
    )

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    clientId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), nullable=False
    )
    salonId: Mapped[str] = mapped_column(
        ForeignKey("Salon.id", ondelete="CASCADE"), nullable=False
    )
    professionalId: Mapped[Optional[str]] = mapped_column(
        ForeignKey("Professional.id", ondelete="SET NULL")
    )
    lastMessageAt: Mapped[Optional[datetime]] = mapped_column(UTCDateTime())

    client: Mapped[User] = relationship(foreign_keys=[clientId])
    salon: Mapped[Salon] = relationship()
    professional: Mapped[Optional[Professional]] = relationship()
    messages: Mapped[list["Message"]] = relationship(
        back_populates="conversation",
        cascade="all, delete-orphan",
        order_by="Message.createdAt",
    )


class Message(Base):
    __tablename__ = "Message"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    conversationId: Mapped[str] = mapped_column(
        ForeignKey("Conversation.id", ondelete="CASCADE"), nullable=False
    )
    senderId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), nullable=False
    )
    body: Mapped[str] = mapped_column(Text, nullable=False)
    attachmentUrl: Mapped[Optional[str]] = mapped_column(Text)
    attachmentName: Mapped[Optional[str]] = mapped_column(Text)
    attachmentType: Mapped[Optional[str]] = mapped_column(Text)
    attachmentKind: Mapped[Optional[str]] = mapped_column(Text)
    attachmentSize: Mapped[Optional[int]] = mapped_column(Integer)
    readAt: Mapped[Optional[datetime]] = mapped_column(UTCDateTime())
    createdAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )

    conversation: Mapped[Conversation] = relationship(back_populates="messages")
    sender: Mapped[User] = relationship()


# --------------------------------------------------------------- subscriptions
class SubscriptionPlan(TimestampsMixin, Base):
    """Configurable monthly plan. Prices and features are admin-editable."""

    __tablename__ = "SubscriptionPlan"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    code: Mapped[str] = mapped_column(Text, nullable=False, unique=True)
    name: Mapped[str] = mapped_column(Text, nullable=False)
    description: Mapped[Optional[str]] = mapped_column(Text)
    price: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    currency: Mapped[str] = mapped_column(Text, nullable=False, default="MAD")
    interval: Mapped[str] = mapped_column(Text, nullable=False, default="MONTH")
    trialDays: Mapped[int] = mapped_column(Integer, nullable=False, default=7)
    rank: Mapped[int] = mapped_column(Integer, nullable=False, default=1)
    isActive: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)

    features: Mapped[list["SubscriptionFeature"]] = relationship(
        back_populates="plan", cascade="all, delete-orphan"
    )


class SubscriptionFeature(Base):
    """A feature enabled for a given plan (admin-toggleable)."""

    __tablename__ = "SubscriptionFeature"
    __table_args__ = (
        UniqueConstraint("planId", "featureKey", name="SubscriptionFeature_plan_feature_key"),
    )

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    planId: Mapped[str] = mapped_column(
        ForeignKey("SubscriptionPlan.id", ondelete="CASCADE"), nullable=False
    )
    featureKey: Mapped[str] = mapped_column(Text, nullable=False)
    enabled: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    createdAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )

    plan: Mapped["SubscriptionPlan"] = relationship(back_populates="features")


class Subscription(TimestampsMixin, Base):
    """One current subscription per professional account (user)."""

    __tablename__ = "Subscription"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    userId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), nullable=False, unique=True
    )
    planId: Mapped[str] = mapped_column(
        ForeignKey("SubscriptionPlan.id", ondelete="RESTRICT"), nullable=False
    )
    status: Mapped[str] = mapped_column(Text, nullable=False, default="TRIAL")
    startedAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow
    )
    trialEndsAt: Mapped[Optional[datetime]] = mapped_column(UTCDateTime())
    currentPeriodEnd: Mapped[datetime] = mapped_column(UTCDateTime(), nullable=False)
    cancelledAt: Mapped[Optional[datetime]] = mapped_column(UTCDateTime())

    plan: Mapped["SubscriptionPlan"] = relationship()


class SubscriptionPayment(TimestampsMixin, Base):
    """Payment record. A plan only activates after a verified PAID payment."""

    __tablename__ = "SubscriptionPayment"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    userId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), nullable=False
    )
    subscriptionId: Mapped[Optional[str]] = mapped_column(
        ForeignKey("Subscription.id", ondelete="SET NULL")
    )
    planId: Mapped[str] = mapped_column(
        ForeignKey("SubscriptionPlan.id", ondelete="RESTRICT"), nullable=False
    )
    amount: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    currency: Mapped[str] = mapped_column(Text, nullable=False, default="MAD")
    status: Mapped[str] = mapped_column(Text, nullable=False, default="PENDING")
    provider: Mapped[str] = mapped_column(Text, nullable=False, default="MANUAL")
    providerReference: Mapped[Optional[str]] = mapped_column(Text)
    notes: Mapped[Optional[str]] = mapped_column(Text)
    verifiedAt: Mapped[Optional[datetime]] = mapped_column(UTCDateTime())
    verifiedById: Mapped[Optional[str]] = mapped_column(
        ForeignKey("User.id", ondelete="SET NULL")
    )


class SubscriptionHistory(Base):
    """Append-only audit trail of subscription lifecycle events."""

    __tablename__ = "SubscriptionHistory"

    id: Mapped[str] = mapped_column(Text, primary_key=True)
    subscriptionId: Mapped[str] = mapped_column(
        ForeignKey("Subscription.id", ondelete="CASCADE"), nullable=False
    )
    userId: Mapped[str] = mapped_column(
        ForeignKey("User.id", ondelete="CASCADE"), nullable=False
    )
    eventType: Mapped[str] = mapped_column(Text, nullable=False)
    fromPlanId: Mapped[Optional[str]] = mapped_column(Text)
    toPlanId: Mapped[Optional[str]] = mapped_column(Text)
    details: Mapped[Optional[dict]] = mapped_column(JSON)
    createdAt: Mapped[datetime] = mapped_column(
        UTCDateTime(), nullable=False, default=utcnow, server_default="CURRENT_TIMESTAMP"
    )
