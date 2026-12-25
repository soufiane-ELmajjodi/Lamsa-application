"""Discovery feed: salon posts, likes and comments."""

from __future__ import annotations

import uuid
from datetime import timedelta
from pathlib import Path
from typing import Any, Optional

from sqlalchemy import and_, func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from ..config import settings
from ..errors import bad_request, not_found
from ..ids import cuid
from ..models import (
    City,
    Post,
    PostComment,
    PostLike,
    Role,
    Salon,
    Story,
    StoryLike,
    StoryView,
    User,
)
from ..timeutil import now_utc
from ..utils import iso, money, page_meta, pagination_from
from .visibility import public_salon_conditions, salon_is_public
from . import subscriptions as subscriptions_service

_IMAGE_TYPES = {
    "image/jpeg": (".jpg", "IMAGE"),
    "image/png": (".png", "IMAGE"),
    "image/webp": (".webp", "IMAGE"),
    "video/mp4": (".mp4", "VIDEO"),
    "video/webm": (".webm", "VIDEO"),
    "video/quicktime": (".mov", "VIDEO"),
}


def _json(post: Post, *, liked: bool = False) -> dict[str, Any]:
    salon = post.salon
    city = salon.city
    author = post.author
    return {
        "id": post.id,
        "mediaUrl": post.mediaUrl,
        "mediaType": post.mediaType,
        "caption": post.caption,
        "theme": post.theme,
        "likeCount": post.likeCount,
        "commentCount": post.commentCount,
        "isLiked": liked,
        "createdAt": iso(post.createdAt),
        "salon": {
            "id": salon.id,
            "name": salon.name,
            "district": salon.district,
            "coverImage": salon.coverImage,
            "audience": salon.audience.value,
            "rating": money(salon.ratingAvg) or 0,
            "reviewCount": salon.ratingCount,
            "minPrice": money(salon.minPrice),
            "city": {"id": city.id, "name": city.name, "slug": city.slug},
        },
        "author": {
            "id": author.id,
            "fullName": author.fullName,
            "avatarUrl": author.avatarUrl,
        },
    }


def _comment_json(comment: PostComment) -> dict[str, Any]:
    return {
        "id": comment.id,
        "body": comment.body,
        "createdAt": iso(comment.createdAt),
        "user": {
            "id": comment.user.id,
            "fullName": comment.user.fullName,
            "avatarUrl": comment.user.avatarUrl,
        },
    }


async def list_feed(
    db: AsyncSession,
    viewer_id: str,
    *,
    theme: Optional[str] = None,
    city: Optional[str] = None,
    page: int = 1,
    limit: int = 10,
) -> dict:
    page, limit, skip = pagination_from(page, limit)
    filters = [Post.isActive.is_(True), *public_salon_conditions()]
    if theme:
        filters.append(Post.theme == theme)
    if city:
        filters.append(
            (City.slug == city)
            | (City.id == city)
            | (func.lower(City.name) == city.strip().lower())
        )

    base = (
        select(Post)
        .join(Salon, Salon.id == Post.salonId)
        .join(City, City.id == Salon.cityId)
        .where(*filters)
    )
    total = (
        await db.scalar(select(func.count()).select_from(Post).join(
            Salon, Salon.id == Post.salonId
        ).join(City, City.id == Salon.cityId).where(*filters))
        or 0
    )
    rows = (
        await db.scalars(
            base.options(
                selectinload(Post.salon).selectinload(Salon.city),
                selectinload(Post.author),
            )
            .order_by(Post.createdAt.desc())
            .offset(skip)
            .limit(limit)
        )
    ).all()

    liked_ids: set[str] = set()
    if rows:
        liked_ids = set(
            (
                await db.scalars(
                    select(PostLike.postId).where(
                        PostLike.userId == viewer_id,
                        PostLike.postId.in_([post.id for post in rows]),
                    )
                )
            ).all()
        )

    return {
        "items": [_json(post, liked=post.id in liked_ids) for post in rows],
        "meta": page_meta(page, limit, int(total)),
    }


async def _public_post(db: AsyncSession, post_id: str) -> Post:
    post = await db.scalar(
        select(Post)
        .options(
            selectinload(Post.salon).selectinload(Salon.city),
            selectinload(Post.author),
        )
        .where(Post.id == post_id, Post.isActive.is_(True))
    )
    if post is None or not await salon_is_public(db, post.salonId):
        raise not_found("Publication introuvable.")
    return post


async def set_like(
    db: AsyncSession, user: User, post_id: str, liked: bool
) -> dict:
    post = await db.scalar(
        select(Post).where(Post.id == post_id, Post.isActive.is_(True)).with_for_update()
    )
    if post is None or not await salon_is_public(db, post.salonId):
        raise not_found("Publication introuvable.")

    existing = await db.get(PostLike, (user.id, post_id))
    if liked and existing is None:
        db.add(PostLike(userId=user.id, postId=post_id))
        post.likeCount += 1
    elif not liked and existing is not None:
        await db.delete(existing)
        post.likeCount = max(0, post.likeCount - 1)
    await db.commit()
    await db.refresh(post)
    return {"liked": liked, "likeCount": post.likeCount}


async def list_comments(
    db: AsyncSession, post_id: str, page: int = 1, limit: int = 30
) -> dict:
    await _public_post(db, post_id)
    page, limit, skip = pagination_from(page, limit)
    total = (
        await db.scalar(
            select(func.count()).select_from(PostComment).where(
                PostComment.postId == post_id
            )
        )
        or 0
    )
    rows = (
        await db.scalars(
            select(PostComment)
            .options(selectinload(PostComment.user))
            .where(PostComment.postId == post_id)
            .order_by(PostComment.createdAt.asc())
            .offset(skip)
            .limit(limit)
        )
    ).all()
    return {
        "items": [_comment_json(comment) for comment in rows],
        "meta": page_meta(page, limit, int(total)),
    }


async def add_comment(
    db: AsyncSession, user: User, post_id: str, body: str
) -> dict:
    value = body.strip()
    if not value:
        raise bad_request("Le commentaire est vide.")
    if len(value) > 1000:
        raise bad_request("Commentaire trop long (1000 caractères max).")

    post = await db.scalar(
        select(Post).where(Post.id == post_id, Post.isActive.is_(True)).with_for_update()
    )
    if post is None or not await salon_is_public(db, post.salonId):
        raise not_found("Publication introuvable.")

    comment = PostComment(
        id=cuid(), postId=post_id, userId=user.id, body=value
    )
    db.add(comment)
    post.commentCount += 1
    await db.commit()
    await db.refresh(comment)
    comment = await db.scalar(
        select(PostComment)
        .options(selectinload(PostComment.user))
        .where(PostComment.id == comment.id)
    )
    return {**_comment_json(comment), "commentCount": post.commentCount}


def _media_meta(content_type: Optional[str], filename: str) -> tuple[str, str]:
    mime = (content_type or "").split(";")[0].strip().lower()
    meta = _IMAGE_TYPES.get(mime)
    if meta is None:
        suffix = Path(filename or "").suffix.lower()
        meta = next(
            (
                (extension, kind)
                for extension, kind in _IMAGE_TYPES.values()
                if extension == suffix
            ),
            None,
        )
    if meta is None:
        raise bad_request(
            "Format pris en charge : JPEG, PNG, WebP, MP4, WebM ou MOV."
        )
    return meta


def _remove_post_file(url: str) -> None:
    if not url.startswith("/uploads/posts/"):
        return
    path = (settings.upload_path / url[len("/uploads/") :]).resolve()
    if settings.upload_path in path.parents:
        try:
            path.unlink()
        except OSError:
            pass


async def _assert_post_owner(
    db: AsyncSession, user: User, salon_id: str
) -> Salon:
    salon = await db.scalar(select(Salon).where(Salon.id == salon_id))
    if salon is None:
        raise not_found("Salon introuvable.")
    if user.role != Role.ADMIN and salon.ownerId != user.id:
        raise not_found("Salon introuvable.")
    return salon


async def create_post(
    db: AsyncSession,
    user: User,
    salon_id: str,
    data: bytes,
    content_type: Optional[str],
    filename: str,
    *,
    caption: Optional[str],
    theme: Optional[str],
) -> dict:
    salon = await _assert_post_owner(db, user, salon_id)
    await subscriptions_service.require_active_subscription(db, user)
    extension, media_type = _media_meta(content_type, filename)
    if media_type == "VIDEO":
        await subscriptions_service.require_feature(db, user, "video_portfolio")
    max_mb = (
        settings.MAX_VIDEO_UPLOAD_MB
        if media_type == "VIDEO"
        else settings.MAX_UPLOAD_MB
    )
    if not data:
        raise bad_request("Le fichier est vide.")
    if len(data) > max_mb * 1024 * 1024:
        raise bad_request(f"Le fichier dépasse {max_mb} Mo.")
    if caption is not None:
        caption = caption.strip()[:2200] or None
    if theme is not None:
        theme = theme.strip()[:80] or None

    folder = settings.upload_path / "posts" / salon.id
    folder.mkdir(parents=True, exist_ok=True)
    stored_name = f"{uuid.uuid4().hex}{extension}"
    (folder / stored_name).write_bytes(data)
    post = Post(
        id=cuid(),
        salonId=salon.id,
        authorId=user.id,
        mediaUrl=f"/uploads/posts/{salon.id}/{stored_name}",
        mediaType=media_type,
        caption=caption,
        theme=theme,
    )
    db.add(post)
    await db.commit()
    post = await db.scalar(
        select(Post)
        .options(
            selectinload(Post.salon).selectinload(Salon.city),
            selectinload(Post.author),
        )
        .where(Post.id == post.id)
    )
    return _json(post)


async def list_owner_posts(
    db: AsyncSession, user: User, salon_id: str
) -> list[dict]:
    salon = await _assert_post_owner(db, user, salon_id)
    posts = (
        await db.scalars(
            select(Post)
            .options(
                selectinload(Post.salon).selectinload(Salon.city),
                selectinload(Post.author),
            )
            .where(Post.salonId == salon.id, Post.isActive.is_(True))
            .order_by(Post.createdAt.desc())
        )
    ).all()
    return [_json(post) for post in posts]


async def delete_post(db: AsyncSession, user: User, post_id: str) -> None:
    post = await db.scalar(
        select(Post)
        .options(selectinload(Post.salon))
        .where(Post.id == post_id, Post.isActive.is_(True))
    )
    if post is None:
        raise not_found("Publication introuvable.")
    await _assert_post_owner(db, user, post.salonId)
    url = post.mediaUrl
    await db.delete(post)
    await db.commit()
    _remove_post_file(url)


# ------------------------------------------------------------------- stories
STORY_TTL_HOURS = 24


def _story_json(story: Story, viewer_id: str) -> dict:
    views = list(getattr(story, "views", []) or [])
    likes = list(getattr(story, "likes", []) or [])
    viewed = story.authorId == viewer_id or any(
        view.userId == viewer_id for view in views
    )
    liked = any(like.userId == viewer_id for like in likes)
    return {
        "id": story.id,
        "mediaUrl": story.mediaUrl,
        "mediaType": story.mediaType,
        "caption": story.caption,
        "createdAt": iso(story.createdAt),
        "expiresAt": iso(story.expiresAt),
        "viewed": viewed,
        "isOwn": story.authorId == viewer_id,
        # Both counts are unique: StoryView/StoryLike have composite PKs.
        "viewCount": len(views),
        "likeCount": len(likes),
        "liked": liked,
    }


def _remove_story_file(url: str) -> None:
    if not url.startswith("/uploads/stories/"):
        return
    path = (settings.upload_path / url[len("/uploads/") :]).resolve()
    if settings.upload_path in path.parents:
        try:
            path.unlink()
        except OSError:
            pass


async def expire_stories(db: AsyncSession) -> int:
    """Deactivate stories older than 24h and remove their media files."""
    now = now_utc()
    expired = (
        await db.scalars(
            select(Story).where(
                Story.isActive.is_(True),
                Story.expiresAt <= now,
            )
        )
    ).all()
    if not expired:
        return 0
    urls = [story.mediaUrl for story in expired]
    for story in expired:
        story.isActive = False
    await db.commit()
    for url in urls:
        _remove_story_file(url)
    return len(expired)


async def list_story_groups(db: AsyncSession, viewer_id: str) -> list[dict]:
    await expire_stories(db)
    now = now_utc()
    rows = (
        await db.scalars(
            select(Story)
            .join(Salon, Salon.id == Story.salonId)
            .options(
                selectinload(Story.salon).selectinload(Salon.city),
                selectinload(Story.author),
                selectinload(Story.views),
                selectinload(Story.likes),
            )
            .where(
                Story.isActive.is_(True),
                Story.expiresAt > now,
                # Public conditions are a set of ANDed predicates: combine
                # them first, then OR with "own salon" (never spread them
                # directly into or_ — that would drop the approval check).
                or_(
                    and_(*public_salon_conditions()),
                    Salon.ownerId == viewer_id,
                ),
            )
            .order_by(Story.createdAt.asc())
        )
    ).all()

    groups: dict[str, list[Story]] = {}
    for story in rows:
        groups.setdefault(story.salonId, []).append(story)

    result = []
    for stories in groups.values():
        latest = stories[-1]
        salon = latest.salon
        author = latest.author
        city = salon.city
        seen = all(
            story.authorId == viewer_id
            or any(view.userId == viewer_id for view in story.views)
            for story in stories
        )
        result.append(
            {
                "salon": {
                    "id": salon.id,
                    "name": salon.name,
                    "district": salon.district,
                    "coverImage": salon.coverImage,
                    "audience": salon.audience.value,
                    "rating": money(salon.ratingAvg) or 0,
                    "reviewCount": salon.ratingCount,
                    "minPrice": money(salon.minPrice),
                    "city": {
                        "id": city.id,
                        "name": city.name,
                        "slug": city.slug,
                    },
                },
                "author": {
                    "id": author.id,
                    "fullName": author.fullName,
                    "avatarUrl": author.avatarUrl,
                },
                "seen": seen,
                "latestAt": iso(latest.createdAt),
                "stories": [_story_json(story, viewer_id) for story in stories],
            }
        )

    result.sort(
        key=lambda group: (
            group["seen"],
            group["latestAt"],
        ),
        reverse=False,
    )
    # Unseen first, then most recent groups.
    unseen = [group for group in result if not group["seen"]][::-1]
    seen = [group for group in result if group["seen"]][::-1]
    return unseen + seen


async def mark_story_viewed(db: AsyncSession, viewer_id: str, story_id: str) -> dict:
    story = await db.scalar(
        select(Story)
        .join(Salon, Salon.id == Story.salonId)
        .where(
            Story.id == story_id,
            Story.isActive.is_(True),
            Story.expiresAt > now_utc(),
            or_(
                and_(*public_salon_conditions()),
                Salon.ownerId == viewer_id,
            ),
        )
    )
    if story is None:
        raise not_found("Story introuvable.")
    existing = await db.get(StoryView, (viewer_id, story.id))
    if existing is None and story.authorId != viewer_id:
        db.add(StoryView(userId=viewer_id, storyId=story.id))
        try:
            await db.commit()
        except IntegrityError:
            # Concurrent view request already recorded it.
            await db.rollback()
    view_count = (
        await db.scalar(
            select(func.count())
            .select_from(StoryView)
            .where(StoryView.storyId == story.id)
        )
        or 0
    )
    return {
        "storyId": story.id,
        "viewed": True,
        "viewCount": int(view_count),
    }


async def set_story_like(
    db: AsyncSession, user: User, story_id: str, liked: bool
) -> dict:
    await expire_stories(db)
    story = await db.scalar(
        select(Story)
        .join(Salon, Salon.id == Story.salonId)
        .where(
            Story.id == story_id,
            Story.isActive.is_(True),
            Story.expiresAt > now_utc(),
            or_(
                and_(*public_salon_conditions()),
                Salon.ownerId == user.id,
            ),
        )
        .with_for_update(of=Story)
    )
    if story is None:
        raise not_found("Story introuvable.")
    existing = await db.get(StoryLike, (user.id, story.id))
    if liked and existing is None:
        db.add(StoryLike(userId=user.id, storyId=story.id))
        try:
            await db.commit()
        except IntegrityError:
            await db.rollback()
    elif not liked and existing is not None:
        await db.delete(existing)
        await db.commit()
    like_count = (
        await db.scalar(
            select(func.count())
            .select_from(StoryLike)
            .where(StoryLike.storyId == story.id)
        )
        or 0
    )
    return {
        "storyId": story.id,
        "liked": liked,
        "likeCount": int(like_count),
    }


async def list_story_viewers(
    db: AsyncSession, user: User, story_id: str
) -> dict:
    """Unique viewer list for a salon's own story (owner/admin only)."""
    story = await db.scalar(
        select(Story).where(
            Story.id == story_id,
            Story.isActive.is_(True),
            Story.expiresAt > now_utc(),
        )
    )
    if story is None:
        raise not_found("Story introuvable.")
    await _assert_post_owner(db, user, story.salonId)
    rows = (
        await db.execute(
            select(StoryView, User)
            .join(User, User.id == StoryView.userId)
            .where(StoryView.storyId == story.id)
            .order_by(StoryView.viewedAt.desc())
        )
    ).all()
    like_count = (
        await db.scalar(
            select(func.count())
            .select_from(StoryLike)
            .where(StoryLike.storyId == story.id)
        )
        or 0
    )
    return {
        "storyId": story.id,
        "viewCount": len(rows),
        "likeCount": int(like_count),
        "viewers": [
            {
                "user": {
                    "id": viewer.id,
                    "fullName": viewer.fullName,
                    "avatarUrl": viewer.avatarUrl,
                },
                "viewedAt": iso(view.viewedAt),
            }
            for view, viewer in rows
        ],
    }


async def create_story(
    db: AsyncSession,
    user: User,
    salon_id: str,
    data: bytes,
    content_type: Optional[str],
    filename: str,
    *,
    caption: Optional[str],
) -> dict:
    salon = await _assert_post_owner(db, user, salon_id)
    await subscriptions_service.require_active_subscription(db, user)
    extension, media_type = _media_meta(content_type, filename)
    if media_type == "VIDEO":
        await subscriptions_service.require_feature(db, user, "video_portfolio")
    max_mb = (
        settings.MAX_VIDEO_UPLOAD_MB
        if media_type == "VIDEO"
        else settings.MAX_UPLOAD_MB
    )
    if not data:
        raise bad_request("Le fichier est vide.")
    if len(data) > max_mb * 1024 * 1024:
        raise bad_request(f"Le fichier dépasse {max_mb} Mo.")
    if caption is not None:
        caption = caption.strip()[:500] or None

    folder = settings.upload_path / "stories" / salon.id
    folder.mkdir(parents=True, exist_ok=True)
    stored_name = f"{uuid.uuid4().hex}{extension}"
    (folder / stored_name).write_bytes(data)
    story = Story(
        id=cuid(),
        salonId=salon.id,
        authorId=user.id,
        mediaUrl=f"/uploads/stories/{salon.id}/{stored_name}",
        mediaType=media_type,
        caption=caption,
        expiresAt=now_utc() + timedelta(hours=STORY_TTL_HOURS),
    )
    db.add(story)
    await db.commit()
    story = await db.scalar(
        select(Story)
        .options(
            selectinload(Story.salon).selectinload(Salon.city),
            selectinload(Story.author),
            selectinload(Story.views),
            selectinload(Story.likes),
        )
        .where(Story.id == story.id)
    )
    return _story_json(story, user.id)


async def list_owner_stories(db: AsyncSession, user: User, salon_id: str) -> list[dict]:
    await expire_stories(db)
    salon = await _assert_post_owner(db, user, salon_id)
    rows = (
        await db.scalars(
            select(Story)
            .options(
                selectinload(Story.salon).selectinload(Salon.city),
                selectinload(Story.author),
                selectinload(Story.views),
                selectinload(Story.likes),
            )
            .where(
                Story.salonId == salon.id,
                Story.isActive.is_(True),
                Story.expiresAt > now_utc(),
            )
            .order_by(Story.createdAt.desc())
        )
    ).all()
    return [_story_json(story, user.id) for story in rows]


async def delete_story(db: AsyncSession, user: User, story_id: str) -> None:
    story = await db.scalar(
        select(Story).options(selectinload(Story.salon)).where(Story.id == story_id)
    )
    if story is None:
        raise not_found("Story introuvable.")
    await _assert_post_owner(db, user, story.salonId)
    url = story.mediaUrl
    await db.delete(story)
    await db.commit()
    _remove_story_file(url)
