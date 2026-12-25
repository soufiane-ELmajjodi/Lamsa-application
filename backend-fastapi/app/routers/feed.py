from __future__ import annotations

from typing import Annotated, Optional

from fastapi import APIRouter, Depends, File, Form, Path, Query, Response, UploadFile
from sqlalchemy.ext.asyncio import AsyncSession

from ..db import get_db
from ..deps import get_current_user, require_roles
from ..models import Role, User
from ..schemas.feed import FeedQuery, PostCommentIn
from ..services import feed as feed_service
from ..utils import data_response, page_response

router = APIRouter(prefix="/feed", tags=["Feed"])

owner_router = APIRouter(prefix="/owner", tags=["Owner Feed"])
owner_guard = require_roles(Role.SALON_OWNER, Role.ADMIN)


@router.get("")
async def list_feed(
    query: Annotated[FeedQuery, Query()],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    result = await feed_service.list_feed(
        db,
        user.id,
        theme=query.theme,
        city=query.city,
        page=query.page,
        limit=query.limit,
    )
    meta = result["meta"]
    return page_response(
        result["items"], meta["page"], meta["limit"], meta["total"]
    )


@router.get("/stories")
async def list_stories(
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await feed_service.list_story_groups(db, user.id))


@router.post("/stories/{story_id}/view")
async def view_story(
    story_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await feed_service.mark_story_viewed(db, user.id, story_id)
    )


@router.post("/stories/{story_id}/like")
async def like_story(
    story_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await feed_service.set_story_like(db, user, story_id, True)
    )


@router.delete("/stories/{story_id}/like")
async def unlike_story(
    story_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await feed_service.set_story_like(db, user, story_id, False)
    )


@router.post("/{post_id}/like")
async def like_post(
    post_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await feed_service.set_like(db, user, post_id, True))


@router.delete("/{post_id}/like")
async def unlike_post(
    post_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(await feed_service.set_like(db, user, post_id, False))


@router.get("/{post_id}/comments")
async def list_comments(
    post_id: Annotated[str, Path(min_length=1)],
    page: int = Query(default=1, ge=1),
    limit: int = Query(default=30, ge=1, le=50),
    _user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    result = await feed_service.list_comments(db, post_id, page, limit)
    meta = result["meta"]
    return page_response(
        result["items"], meta["page"], meta["limit"], meta["total"]
    )


@router.post("/{post_id}/comments", status_code=201)
async def add_comment(
    post_id: Annotated[str, Path(min_length=1)],
    payload: PostCommentIn,
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await feed_service.add_comment(db, user, post_id, payload.body)
    )


# ------------------------------------------------------------ owner publishing
@owner_router.post("/posts", status_code=201)
async def create_post(
    salonId: Annotated[str, Form(min_length=1)],
    file: Annotated[UploadFile, File()],
    caption: Annotated[Optional[str], Form()] = None,
    theme: Annotated[Optional[str], Form()] = None,
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    data = await file.read()
    return data_response(
        await feed_service.create_post(
            db,
            user,
            salonId,
            data,
            file.content_type,
            file.filename or "media",
            caption=caption,
            theme=theme,
        )
    )


@owner_router.post("/stories", status_code=201)
async def create_story(
    salonId: Annotated[str, Form(min_length=1)],
    file: Annotated[UploadFile, File()],
    caption: Annotated[Optional[str], Form()] = None,
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    data = await file.read()
    return data_response(
        await feed_service.create_story(
            db,
            user,
            salonId,
            data,
            file.content_type,
            file.filename or "story",
            caption=caption,
        )
    )


@owner_router.get("/stories")
async def my_stories(
    salonId: str = Query(min_length=1),
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await feed_service.list_owner_stories(db, user, salonId)
    )


@owner_router.get("/stories/{story_id}/viewers")
async def story_viewers(
    story_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await feed_service.list_story_viewers(db, user, story_id)
    )


@owner_router.delete("/stories/{story_id}", status_code=204)
async def delete_story(
    story_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> Response:
    await feed_service.delete_story(db, user, story_id)
    return Response(status_code=204)


@owner_router.get("/posts")
async def my_posts(
    salonId: str = Query(min_length=1),
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> dict:
    return data_response(
        await feed_service.list_owner_posts(db, user, salonId)
    )


@owner_router.delete("/posts/{post_id}", status_code=204)
async def delete_post(
    post_id: Annotated[str, Path(min_length=1)],
    user: User = Depends(owner_guard),
    db: AsyncSession = Depends(get_db),
) -> Response:
    await feed_service.delete_post(db, user, post_id)
    return Response(status_code=204)
