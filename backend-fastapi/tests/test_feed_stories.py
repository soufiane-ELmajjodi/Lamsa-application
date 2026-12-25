from datetime import datetime, timedelta, timezone
from types import SimpleNamespace

from app.services.feed import _story_json


def test_story_json_exposes_unique_views_likes_and_own_state():
    story = SimpleNamespace(
        id="story-1",
        authorId="owner-1",
        salonId="salon-1",
        mediaUrl="/uploads/stories/salon-1/media.jpg",
        mediaType="IMAGE",
        caption="Nouvelle collection",
        createdAt=datetime(2026, 12, 20, 10, 0, tzinfo=timezone.utc),
        expiresAt=datetime(2026, 12, 21, 10, 0, tzinfo=timezone.utc),
        views=[SimpleNamespace(userId="client-1"), SimpleNamespace(userId="client-2")],
        likes=[SimpleNamespace(userId="client-1"), SimpleNamespace(userId="owner-1")],
    )

    as_client = _story_json(story, "client-1")
    assert as_client["viewed"] is True
    assert as_client["isOwn"] is False
    assert as_client["viewCount"] == 2
    assert as_client["likeCount"] == 2
    assert as_client["liked"] is True

    stranger = _story_json(story, "client-3")
    assert stranger["viewed"] is False
    assert stranger["liked"] is False
    assert stranger["likeCount"] == 2

    owner = _story_json(story, "owner-1")
    assert owner["isOwn"] is True
    assert owner["viewed"] is True
    assert owner["likeCount"] == 2


def test_story_json_defaults_when_relations_empty():
    story = SimpleNamespace(
        id="story-2",
        authorId="owner-1",
        salonId="salon-1",
        mediaUrl="/uploads/stories/salon-1/media.mp4",
        mediaType="VIDEO",
        caption=None,
        createdAt=datetime(2026, 12, 20, 10, 0, tzinfo=timezone.utc),
        expiresAt=datetime(2026, 12, 21, 10, 0, tzinfo=timezone.utc),
        views=[],
        likes=[],
    )
    payload = _story_json(story, "client-1")
    assert payload["viewCount"] == 0
    assert payload["likeCount"] == 0
    assert payload["liked"] is False
    assert payload["viewed"] is False


def test_story_ttl_is_24_hours():
    from app.services import feed as feed_service

    assert feed_service.STORY_TTL_HOURS == 24
