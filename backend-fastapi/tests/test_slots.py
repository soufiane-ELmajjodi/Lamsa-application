from datetime import datetime, timezone

from app.services.availability import (
    BusyInterval,
    DateException,
    OpeningWindow,
    SlotContext,
    compute_slots,
    effective_window,
    intervals_overlap,
    validate_requested_window,
)
from app.timeutil import instant_at

NOW = datetime(2026, 5, 1, 0, 0, tzinfo=timezone.utc)
DATE = "2026-05-04"  # Monday
TZ = "Africa/Casablanca"


def context(**overrides):
    values = dict(
        timezone=TZ,
        date_iso=DATE,
        day_of_week=1,
        opening_hours=[OpeningWindow(1, False, 540, 1200)],
        exceptions=[],
        duration_minutes=30,
        granularity_minutes=15,
        busy=[],
        now=NOW,
        min_lead_time_minutes=30,
    )
    values.update(overrides)
    return SlotContext(**values)


def test_slots_cover_the_opening_window():
    slots = compute_slots(context())
    assert len(slots) == 43
    assert slots[0]["label"] == "09:00"
    assert slots[-1]["label"] == "19:30"
    assert slots[0]["startAt"] == "2026-05-04T08:00:00.000Z"
    assert slots[0]["endAt"] == "2026-05-04T08:30:00.000Z"


def test_closed_day_and_salon_exception_return_no_slots():
    assert compute_slots(context(opening_hours=[OpeningWindow(1, True, 540, 1200)])) == []
    closed = DateException(DATE, None, True, None, None)
    assert compute_slots(context(exceptions=[closed])) == []
    assert effective_window(context(exceptions=[closed])) is None


def test_staff_exception_overrides_salon_exception():
    salon = DateException(DATE, None, False, 600, 720)
    staff = DateException(DATE, "pro-1", False, 660, 780)
    window = effective_window(context(exceptions=[salon, staff]))
    assert window == (660, 780)


def test_busy_interval_blocks_overlapping_slots_only():
    busy = BusyInterval(
        instant_at(DATE, 600, TZ), instant_at(DATE, 630, TZ)
    )
    labels = [slot["label"] for slot in compute_slots(context(busy=[busy]))]
    assert "10:00" not in labels
    assert "10:15" not in labels
    assert "10:30" in labels
    assert intervals_overlap(
        instant_at(DATE, 600, TZ), instant_at(DATE, 630, TZ),
        instant_at(DATE, 615, TZ), instant_at(DATE, 645, TZ),
    )
    assert not intervals_overlap(
        instant_at(DATE, 600, TZ), instant_at(DATE, 630, TZ),
        instant_at(DATE, 630, TZ), instant_at(DATE, 660, TZ),
    )


def test_validate_requested_window_rules():
    ctx = context()
    assert validate_requested_window(ctx, instant_at(DATE, 600, TZ), instant_at(DATE, 630, TZ)) is None
    assert validate_requested_window(ctx, instant_at(DATE, 601, TZ), instant_at(DATE, 631, TZ)) == "OFF_GRID"
    assert validate_requested_window(ctx, instant_at(DATE, 480, TZ), instant_at(DATE, 510, TZ)) == "OUTSIDE_OPENING_HOURS"
    assert validate_requested_window(ctx, instant_at(DATE, 1190, TZ), instant_at(DATE, 1220, TZ)) == "OUTSIDE_OPENING_HOURS"
    assert validate_requested_window(
        context(now=datetime(2026, 5, 4, 9, 0, tzinfo=timezone.utc)),
        instant_at(DATE, 600, TZ),
        instant_at(DATE, 630, TZ),
    ) == "IN_THE_PAST"
    busy = BusyInterval(instant_at(DATE, 600, TZ), instant_at(DATE, 630, TZ))
    assert validate_requested_window(
        context(busy=[busy]), instant_at(DATE, 600, TZ), instant_at(DATE, 630, TZ)
    ) == "SLOT_TAKEN"
    assert validate_requested_window(
        context(opening_hours=[OpeningWindow(1, True, 540, 1200)]),
        instant_at(DATE, 600, TZ),
        instant_at(DATE, 630, TZ),
    ) == "CLOSED"


def test_open_exception_reopens_a_closed_day():
    closed_week = [OpeningWindow(1, True, 540, 1200)]
    salon_open = DateException(DATE, None, False, 600, 720)
    assert (
        effective_window(context(opening_hours=closed_week, exceptions=[salon_open]))
        == (600, 720)
    )
    # Missing weekly row is also reopened by the exception.
    assert effective_window(context(opening_hours=[], exceptions=[salon_open])) == (600, 720)


def test_slot_grid_is_anchored_on_window_start():
    from datetime import timedelta

    ctx = context(opening_hours=[OpeningWindow(1, False, 545, 720)])
    slots = compute_slots(ctx)
    assert slots
    assert slots[0]["label"] == "09:05"
    start = instant_at(DATE, 545, TZ)
    assert (
        validate_requested_window(ctx, start, start + timedelta(minutes=30)) is None
    )
