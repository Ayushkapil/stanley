"""A book's month, as a calendar (build 90, a product decision: the brief of
2026-11-30, "Merge the mood sheet and a month calendar into one screen").

Each day of a month in one book, with the day's photograph where there is
one the reader can still see, and, in a circle's book, who wrote there
that day, as faces. The marks on your days aren't here: they're yours alone
and the phone has them already (`GET /moods`); no circle response carries
one.

What a reader can still see is what they could see anywhere else: a photo
in its public life, or one they hold. A faded photo nobody kept doesn't
come back in a calendar, a photo its poster deleted is gone, and nothing
crosses a block. Nothing here counts anything: a day has a photo or not,
and faces, never how many.

A month before the reader's first day (the account made, for their own
book; the day they joined, for a circle's) has nothing in it, and `first`
says which day that is, so the phone turns no further back."""
from __future__ import annotations

import calendar as _calendar
import re
from datetime import date

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from .. import journal, physics, sharing
from ..deps import get_circle_photo, get_clock, get_current_user, get_db, get_settings, membership_in
from ..models import Anchor, JournalPage, Photo, User
from ..serialize import blocked_ids, photo_payload, user_brief
from ..storage import read_url

router = APIRouter(tags=["month"])

_MONTH = re.compile(r"^(\d{4})-(\d{2})$")


def month_bounds(month: str) -> tuple[date, date]:
    """The first and last day of "2026-11". A month that isn't one is a 400."""
    match = _MONTH.match(month)
    if not match:
        raise HTTPException(400, {"code": "bad_month"})
    year, number = int(match.group(1)), int(match.group(2))
    if not 1 <= number <= 12 or not 2000 <= year <= 2200:
        raise HTTPException(400, {"code": "bad_month"})
    return date(year, number, 1), date(year, number, _calendar.monthrange(year, number)[1])


def _seen_photos(db: Session, user: User, where, start: date, end: date, blocked: set[str]) -> dict[date, Photo]:
    """The newest entry each day of the stretch that the reader can still
    see: in its public life, or held by them. Its poster's own day decides
    which day it's on (`local_date`)."""
    held = select(Anchor.photo_id).where(Anchor.user_id == user.id)
    rows = db.scalars(
        select(Photo)
        .where(
            *where,
            Photo.deleted_at.is_(None),
            Photo.blob_key.is_not(None),
            Photo.owner_id.is_not(None),
            Photo.local_date >= start,
            Photo.local_date <= end,
            or_(Photo.state.in_(physics.PUBLIC_STATES), Photo.id.in_(held)),
        )
        .order_by(Photo.created_at.desc(), Photo.id.desc())
    ).all()
    out: dict[date, Photo] = {}
    for photo in rows:
        if photo.owner_id in blocked:
            continue
        out.setdefault(photo.local_date, photo)
    return out


def _photo_url(settings, photo: Photo | None, now) -> str | None:
    key = photo and (photo.thumb_key or photo.deriv_key)
    return read_url(settings, key, now) if key else None


@router.get("/me/month")
def my_month(
    month: str = Query(...),
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    settings=Depends(get_settings),
    clock=Depends(get_clock),
):
    """Your own book's month: each day with your own photograph, from any
    circle, while you can still see it. `first` is the day your account was
    made, on your own calendar."""
    start, end = month_bounds(month)
    first = journal.local_day(user.created_at, user.tz_last_seen or "UTC")
    start = max(start, first)
    now = clock.now()
    photos = _seen_photos(db, user, (Photo.owner_id == user.id,), start, end, set()) if start <= end else {}
    return {
        "month": month,
        "first": first.isoformat(),
        "days": [
            {"day": day.isoformat(), "photo_id": photo.id, "photo_url": _photo_url(settings, photo, now)}
            for day, photo in sorted(photos.items())
        ],
    }


@router.get("/circles/{circle_id}/month")
def circle_month(
    circle_id: str,
    month: str = Query(...),
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    settings=Depends(get_settings),
    clock=Depends(get_clock),
):
    """A circle's book's month, from the day the reader joined: each day
    with that day's photograph from whoever posted (the newest, if several
    did), and the faces of who wrote in the circle's book that day, as the
    reader can read it (a page for the whole circle, or one for one person
    to them or by them). Faces, never a number of people or of entries.
    Nobody across a block, either way."""
    membership, circle = membership_in(db, user, circle_id)
    start, end = month_bounds(month)
    first = sharing.joined_day(membership, user)
    start = max(start, first)
    now = clock.now()
    blocked = blocked_ids(db, user.id)
    days: dict[date, dict] = {}
    if start <= end:
        photos = _seen_photos(db, user, (Photo.circle_id == circle.id,), start, end, blocked)
        for day, photo in photos.items():
            days[day] = {"photo_id": photo.id, "photo_url": _photo_url(settings, photo, now), "writers": []}
        pages = db.execute(
            select(JournalPage.day, JournalPage.owner_id, JournalPage.recipient_id)
            .where(
                JournalPage.circle_id == circle.id,
                JournalPage.shared.is_(True),
                JournalPage.day >= start,
                JournalPage.day <= end,
            )
            .order_by(JournalPage.day, JournalPage.created_at, JournalPage.id)
        ).all()
        for day, owner_id, recipient_id in pages:
            if owner_id in blocked or (recipient_id is not None and recipient_id in blocked):
                continue
            if recipient_id is not None and user.id not in (owner_id, recipient_id):
                continue
            entry = days.setdefault(day, {"photo_id": None, "photo_url": None, "writers": []})
            if owner_id not in entry["writers"]:
                entry["writers"].append(owner_id)
    return {
        "month": month,
        "first": first.isoformat(),
        "days": [
            {
                "day": day.isoformat(),
                "photo_id": entry["photo_id"],
                "photo_url": entry["photo_url"],
                "writers": [user_brief(db, writer, settings, now) for writer in entry["writers"]],
            }
            for day, entry in sorted(days.items())
        ],
    }


@router.get("/photos/{photo_id}")
def one_entry(
    photo_id: str,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    settings=Depends(get_settings),
    clock=Depends(get_clock),
):
    """One entry, opened from a day in the calendar that has its photograph
    and no page (build 90: no day with something in it is inert). The same
    entry the calendar showed, by the same rule: in a circle the reader is
    in, nothing across a block, its poster hasn't deleted it, and it's in
    its public life or the reader holds it. Anything else is a 404, so
    nothing says a photo exists. The payload is the feed's own
    (`photo_payload`): no count, no one else's hold or heart."""
    photo = get_circle_photo(db, user, photo_id)
    held = db.get(Anchor, (photo.id, user.id)) is not None
    if (
        photo.deleted_at is not None
        or photo.owner_id is None
        or photo.blob_key is None
        or not (photo.state in physics.PUBLIC_STATES or held)
    ):
        raise HTTPException(404, "not found")
    return photo_payload(db, settings, clock.now(), photo, user)
