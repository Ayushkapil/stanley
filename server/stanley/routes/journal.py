"""Writing things down (build 26): the private journal entry on your own
photo, your reflection on the week, and the circle's question of the week.
The weeks and the questions are in `journal.py`; who may read and write
what is here, route by route. Nothing here counts anything, and nothing
here sends a notification, except a page landing in a shared journal
(build 57, §10 N7 in `notifications.py`), to those who asked for it."""
from __future__ import annotations

import base64
import binascii
import json
from typing import Literal
from datetime import date, datetime, timedelta

from fastapi import APIRouter, BackgroundTasks, Depends, File, HTTPException, Query, UploadFile
from pydantic import BaseModel, Field, model_validator
from sqlalchemy import and_, delete, or_, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.dialects.sqlite import insert as sqlite_insert
from sqlalchemy.orm import Session

from .. import journal, physics, questions, sharing
from ..decay import forget_journal
from ..deps import (
    active_circle_id, event, get_clock, get_current_user, get_db, get_notifier, get_settings, get_storage,
    membership_in, refuse_objectionable, require_membership,
)
from ..images import BadImage, Busy, process_cover, process_page_photo
from ..notifications import send_journal_page_notices, send_question_nudges
from ..models import (
    Anchor, Circle, CirclePrompt, DayAnswer, DayQuestion, JournalEntry, JournalPage, Membership, PageHeart, PagePhoto, Photo, PromptResponse, Report,
    User, WeeklyReflection, new_id,
)
from ..ratelimit import per_person
from ..serialize import blocked_ids, circle_name, iso, user_brief
from ..storage import delete_after_commit, read_url
from ..text import clean, clean_optional
from .photos import valid_timezone

router = APIRouter(tags=["journal"])

# Reflections and the circle's past questions come a page at a time.
PAGE = 20
PAGE_MAX = 50


class JournalBody(BaseModel):
    body: str = Field(min_length=1, max_length=journal.JOURNAL_MAX)


class ReflectionBody(BaseModel):
    body: str = Field(min_length=1, max_length=journal.REFLECTION_MAX)
    # The phone's zone, so the week is the writer's own.
    tz: str | None = Field(default=None, max_length=64)


class InkRun(BaseModel):
    """A stretch of a page written in one ink (build 50)."""

    ink: str = Field(max_length=8)
    text: str = Field(max_length=journal.PAGE_MAX)


class PagePiece(BaseModel):
    """Build 91: one piece of a page as the phone sends it. Either a stretch
    of words in one ink (with the marks on it) or a marker for one of the
    page's photos, standing where it sits in the words."""

    ink: str | None = Field(default=None, max_length=8)
    text: str | None = Field(default=None, max_length=journal.PAGE_MAX)
    b: bool | None = None
    hl: bool | None = None
    h: bool | None = None
    # Build 96: the line's rapid-logging mark, "dot" (a task), "ring" (an
    # event) or "dash" (a note). Writing, not a system: it has no state.
    log: Literal["dot", "ring", "dash"] | None = None
    photo: str | None = Field(default=None, max_length=64)

    @model_validator(mode="after")
    def _one_or_the_other(self):
        if self.photo is None and (self.ink is None or self.text is None):
            raise ValueError("a piece is words in an ink, or a photo")
        return self


class TodaysPageBody(BaseModel):
    body: str | None = Field(default=None, min_length=1, max_length=journal.PAGE_MAX)
    ink: str = Field(default="black", max_length=8)
    # The page ink by ink, when it's in more than one. When it's sent, it
    # is the page: `body` and `ink` are for a server that doesn't know it.
    runs: list[InkRun] | None = Field(default=None, max_length=journal.RUNS_MAX)
    # Build 91: the page piece by piece, with its marks and photos. When
    # it's sent it is the page (over `runs`, `body` and `ink`).
    pieces: list[PagePiece] | None = Field(default=None, max_length=journal.RUNS_MAX)
    # Where the page lands (build 51): true puts it in the shared journal of
    # the circle on screen, false keeps it (or takes it back to being) the
    # writer's alone. Left out, a page already written stays where it is and
    # a new one is private.
    shared: bool | None = None
    # Build 52: with `shared` true, the one member of the circle on screen
    # the page is for, instead of the whole circle. Without it, the circle.
    recipient_id: str | None = Field(default=None, max_length=64)
    # The phone's zone, so the day is the writer's own.
    tz: str | None = Field(default=None, max_length=64)

    @model_validator(mode="after")
    def _has_words(self):
        if self.pieces is None and self.body is None:
            raise ValueError("body is required without pieces")
        return self


class PagePatch(BaseModel):
    body: str | None = Field(default=None, min_length=1, max_length=journal.PAGE_MAX)
    ink: str | None = Field(default=None, max_length=8)
    runs: list[InkRun] | None = Field(default=None, max_length=journal.RUNS_MAX)
    pieces: list[PagePiece] | None = Field(default=None, max_length=journal.RUNS_MAX)


class ShareBody(BaseModel):
    shared: bool
    # Build 52: the one member it's for, with `shared` true; left out, the
    # whole circle.
    recipient_id: str | None = Field(default=None, max_length=64)


class JournalTitleBody(BaseModel):
    # Blank puts the app's own title back.
    title: str = Field(max_length=200)


class JournalPatch(BaseModel):
    """Build 76: what the journal is called, and whether its cover is the
    automatic one. Each is changed only when it's sent. A title may not be
    blank here (the opened cover refuses an empty name); `cover` takes only
    null, which puts the automatic cover back."""
    title: str | None = Field(default=None, max_length=200)
    cover: None = None


class AnswerBody(BaseModel):
    body: str = Field(min_length=1, max_length=journal.ANSWER_MAX)


def _cursor(week: date, key: str) -> str:
    raw = f"{week.isoformat()}|{key}".encode()
    return base64.urlsafe_b64encode(raw).decode().rstrip("=")


def _parse_cursor(cursor: str) -> tuple[date, str]:
    """Where the last page ended: its last week and id, opaque to the app."""
    try:
        raw = base64.urlsafe_b64decode(cursor + "=" * (-len(cursor) % 4)).decode()
        week, key = raw.split("|", 1)
        start = date.fromisoformat(week)
    except (binascii.Error, UnicodeDecodeError, ValueError):
        raise HTTPException(400, {"code": "bad_cursor"})
    if not key:
        raise HTTPException(400, {"code": "bad_cursor"})
    return start, key


def _before(columns, cursor: str | None):
    """Rows after the cursor, newest first by (week, id)."""
    if cursor is None:
        return True
    week, key = _parse_cursor(cursor)
    week_col, id_col = columns
    return or_(week_col < week, and_(week_col == week, id_col < key))


# --- The journal entry on your own photo -------------------------------------


def _own_photo(db: Session, user: User, photo_id: str) -> Photo:
    """Your own photo, still there. Anyone else's reads as not found: whether
    someone wrote about their photo isn't anyone else's to learn."""
    photo = db.get(Photo, photo_id)
    if (
        photo is None
        or photo.owner_id is None
        or photo.owner_id != user.id
        or photo.deleted_at is not None
        or photo.state == physics.PURGED
    ):
        raise HTTPException(404, "not found")
    return photo


def _entry(db: Session, photo_id: str) -> JournalEntry | None:
    return db.scalars(select(JournalEntry).where(JournalEntry.photo_id == photo_id)).first()


def _entry_payload(entry: JournalEntry) -> dict:
    return {
        "photo_id": entry.photo_id,
        "body": entry.body,
        "created_at": iso(entry.created_at),
        "updated_at": iso(entry.updated_at),
    }


@router.get("/photos/{photo_id}/journal")
def read_entry(
    photo_id: str,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
):
    """Your entry on your own photo, fetched only when you open it."""
    entry = _entry(db, _own_photo(db, user, photo_id).id)
    if entry is None:
        raise HTTPException(404, "not found")
    return _entry_payload(entry)


@router.put("/photos/{photo_id}/journal", dependencies=[per_person("journal")])
def write_entry(
    photo_id: str,
    body: JournalBody,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
):
    """Write or rewrite your entry. Only while the photo is still yours to
    look at: in Today, or held by you after it leaves."""
    photo = _own_photo(db, user, photo_id)
    if photo.state not in physics.PUBLIC_STATES and db.get(Anchor, (photo.id, user.id)) is None:
        raise HTTPException(410, {"code": "faded"})
    words = clean_optional(body.body, multiline=True)
    if words is None:
        raise HTTPException(400, {"code": "empty_entry"})
    refuse_objectionable(words)
    now = clock.now()
    # One statement, so a double tap on Keep is one entry, never a 500.
    db.execute(
        sqlite_insert(JournalEntry)
        .values(id=new_id(), photo_id=photo.id, owner_id=user.id, body=words, created_at=now, updated_at=now)
        .on_conflict_do_update(index_elements=["photo_id"], set_={"body": words, "updated_at": now})
    )
    return _entry_payload(_entry(db, photo.id))


@router.delete("/photos/{photo_id}/journal", status_code=204)
def delete_entry(
    photo_id: str,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
):
    photo = db.get(Photo, photo_id)
    if photo is None or photo.owner_id is None or photo.owner_id != user.id:
        raise HTTPException(404, "not found")
    forget_journal(db, photo.id)


# --- Your reflection on the week ---------------------------------------------


def _week_photos(db: Session, settings, now: datetime, user: User, week_start: date) -> list[dict]:
    """Your own photos from that week that are still there for you: in
    Today, or held by you. The rest have faded, and a reflection doesn't
    bring them back. In the order they were taken, from any of your circles."""
    held = set(db.scalars(select(Anchor.photo_id).where(Anchor.user_id == user.id)).all())
    photos = db.scalars(
        select(Photo)
        .where(
            Photo.owner_id == user.id,
            Photo.local_date >= week_start,
            Photo.local_date <= journal.week_end(week_start),
            Photo.deleted_at.is_(None),
            Photo.state != physics.PURGED,
            Photo.thumb_key.is_not(None),
        )
        .order_by(Photo.taken_at)
    ).all()
    return [
        {
            "id": p.id,
            "taken_at": iso(p.taken_at),
            "thumb": read_url(settings, p.thumb_key, now),
            "image": read_url(settings, p.deriv_key, now) if p.deriv_key else None,
            "caption": p.caption,
            # Held by you: at full light, as in Held. Otherwise it's still
            # in Today and fades as it does there.
            "held": p.id in held,
            "decay_progress": physics.decay_progress(p.taken_at, now),
        }
        for p in photos
        if p.state in physics.PUBLIC_STATES or p.id in held
    ]


def _reflection_payload(db: Session, settings, now: datetime, user: User, row: WeeklyReflection) -> dict:
    return {
        "id": row.id,
        "week_start": row.week_start.isoformat(),
        "week_end": journal.week_end(row.week_start).isoformat(),
        "body": row.body,
        "created_at": iso(row.created_at),
        "photos": _week_photos(db, settings, now, user, row.week_start),
    }


def _zone(user: User, tz: str | None) -> str:
    if tz is not None and not valid_timezone(tz):
        raise HTTPException(400, {"code": "bad_timezone"})
    if tz:
        user.tz_last_seen = tz
    return tz or user.tz_last_seen or "UTC"


@router.post("/me/reflections", status_code=201, dependencies=[per_person("journal")])
def write_reflection(
    body: ReflectionBody,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
):
    """This week's reflection: the server says which week (its Monday, in
    the writer's zone), and there is one per week."""
    tz = _zone(user, body.tz)
    words = clean_optional(body.body, multiline=True)
    if words is None:
        raise HTTPException(400, {"code": "empty_reflection"})
    refuse_objectionable(words)
    now = clock.now()
    week = journal.reflection_week(now, tz)
    written = db.execute(
        sqlite_insert(WeeklyReflection)
        .values(id=new_id(), owner_id=user.id, week_start=week, body=words, created_at=now)
        .on_conflict_do_nothing(index_elements=["owner_id", "week_start"])
    )
    if not written.rowcount:
        raise HTTPException(409, {"code": "already_reflected"})
    row = db.scalars(
        select(WeeklyReflection).where(WeeklyReflection.owner_id == user.id, WeeklyReflection.week_start == week)
    ).one()
    return _reflection_payload(db, settings, now, user, row)


@router.get("/me/reflections")
def my_reflections(
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
    limit: int = Query(default=PAGE, ge=1, le=PAGE_MAX),
    cursor: str | None = Query(default=None, max_length=200),
):
    """Every reflection you've written, newest week first, a page at a time."""
    rows = db.scalars(
        select(WeeklyReflection)
        .where(
            WeeklyReflection.owner_id == user.id,
            _before((WeeklyReflection.week_start, WeeklyReflection.id), cursor),
        )
        .order_by(WeeklyReflection.week_start.desc(), WeeklyReflection.id.desc())
        .limit(limit + 1)
    ).all()
    page, more = rows[:limit], len(rows) > limit
    now = clock.now()
    return {
        "reflections": [_reflection_payload(db, settings, now, user, r) for r in page],
        "next_cursor": _cursor(page[-1].week_start, page[-1].id) if more else None,
    }


@router.get("/me/reflections/this-week")
def this_week(
    tz: str | None = Query(default=None, max_length=64),
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
):
    """The week a reflection written now would be about: its days, your
    photos from it still there for you, and the reflection if it's written.
    The app asks on Sunday evening; the server doesn't hold to the hour."""
    tz_name = _zone(user, tz)
    now = clock.now()
    week = journal.reflection_week(now, tz_name)
    row = db.scalars(
        select(WeeklyReflection).where(WeeklyReflection.owner_id == user.id, WeeklyReflection.week_start == week)
    ).first()
    return {
        "week_start": week.isoformat(),
        "week_end": journal.week_end(week).isoformat(),
        "photos": _week_photos(db, settings, now, user, week),
        "reflection": _reflection_payload(db, settings, now, user, row) if row else None,
    }


def _own_reflection(db: Session, user: User, reflection_id: str) -> WeeklyReflection:
    row = db.get(WeeklyReflection, reflection_id)
    if row is None or row.owner_id != user.id:
        raise HTTPException(404, "not found")
    return row


@router.get("/me/reflections/{reflection_id}")
def read_reflection(
    reflection_id: str,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
):
    row = _own_reflection(db, user, reflection_id)
    return _reflection_payload(db, settings, clock.now(), user, row)


@router.delete("/me/reflections/{reflection_id}", status_code=204)
def delete_reflection(
    reflection_id: str,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
):
    """A reflection never fades, but its writer can always take it back."""
    db.delete(_own_reflection(db, user, reflection_id))


# --- The journal as a book: a page a day --------------------------------------
#
# Build 45. What someone writes in their journal on a day, in the ink they
# chose. Nobody else reads it, anywhere: every route here is about the
# caller's own pages, and anyone else's id answers 404. The slur filter
# isn't on these: it's for what a circle reads (`wordfilter.py`), and a
# private page that refused someone's own account of their day would be
# keeping no one safe. Nothing here counts or notifies.

BOOK_PAGE = 100
BOOK_PAGE_MAX = 200


# Build 96: the three rapid-logging marks are line marks, as "h" is: a
# filled dot (a task), an open ring (an event), a dash (a note). They're
# writing, not a system: nothing reads them, nothing carries them to
# another day, and they have no state beyond being there.
LOG_KINDS = ("dot", "ring", "dash")
MARK_KINDS = ("h", "b", "hl") + LOG_KINDS


def page_runs(row: JournalPage) -> list[dict] | None:
    """A page that's in more than one ink, as its stretches: each ink and
    the words in it, in order, adding up to `body`. None for a page that's
    all one ink (or whose record of them doesn't fit its words)."""
    if not row.inks:
        return None
    try:
        kept = json.loads(row.inks)
        if sum(n for _, n in kept) != len(row.body):
            return None
    except (ValueError, TypeError):
        return None
    runs, at = [], 0
    for ink, n in kept:
        runs.append({"ink": journal.ink_out(ink), "text": row.body[at : at + n]})
        at += n
    return runs


def _page_marks(row: JournalPage) -> list[tuple[str, int, int]]:
    """A page's stored marks, or none when they're absent or don't parse."""
    if not row.marks:
        return []
    try:
        out = []
        for kind, start, end in json.loads(row.marks):
            if kind in MARK_KINDS and isinstance(start, int) and isinstance(end, int) and 0 <= start < end <= len(row.body):
                out.append((kind, start, end))
        return out
    except (ValueError, TypeError):
        return []


def page_pieces(db: Session, row: JournalPage) -> list[dict]:
    """A page as pieces (build 91): its words split wherever the ink, a
    mark or a photo changes, each photo a marker where it sits (the
    unplaced ones first). The text pieces join to `body` exactly."""
    n = len(row.body)
    runs = page_runs(row) or [{"ink": journal.ink_out(row.ink), "text": row.body}]
    ink_at, at = [], 0
    for run in runs:
        ink_at.append((at, run["ink"]))
        at += len(run["text"])
    marks = _page_marks(row)
    photos = db.scalars(select(PagePhoto).where(PagePhoto.page_id == row.id).order_by(PagePhoto.place)).all()
    where = {p.id: (None if p.at is None else min(max(p.at, 0), n)) for p in photos}
    cuts = {0, n} | {a for a, _ in ink_at}
    for _, a, b in marks:
        cuts |= {a, b}
    cuts |= {w for w in where.values() if w is not None}
    cuts = sorted(c for c in cuts if 0 <= c <= n)
    out: list[dict] = [{"photo": p.id} for p in photos if where[p.id] is None]
    for i, p0 in enumerate(cuts):
        out += [{"photo": p.id} for p in photos if where[p.id] == p0 and p0 < n]
        if p0 >= n:
            break
        p1 = cuts[i + 1]
        ink = [k for a, k in ink_at if a <= p0][-1]
        piece = {"ink": ink, "text": row.body[p0:p1]}
        for kind, key in (("b", "b"), ("hl", "hl"), ("h", "h")):
            if any(k == kind and a <= p0 < b for k, a, b in marks):
                piece[key] = True
        log = [k for k, a, b in marks if k in LOG_KINDS and a <= p0 < b]
        if log:
            piece["log"] = log[-1]
        out.append(piece)
    out += [{"photo": p.id} for p in photos if where[p.id] == n]
    return out


def page_photos(db: Session, row: JournalPage, settings, now: datetime | None) -> list[dict]:
    """The photos its writer put on a page (build 87), in their places,
    each behind a signed link. Only ever in a payload about the page, to
    someone who may read the page."""
    if settings is None or now is None:
        return []
    return [
        {
            "id": p.id,
            "url": read_url(settings, p.blob_key, now),
            "width": p.width,
            "height": p.height,
            "turn": p.turn / 10,
            "at": p.at,
        }
        for p in db.scalars(select(PagePhoto).where(PagePhoto.page_id == row.id).order_by(PagePhoto.place)).all()
    ]


def forget_page_photos(db: Session, storage, page_ids) -> None:
    """A page's photos go with it, files and all, once this commits."""
    if not page_ids:
        return
    for p in db.scalars(select(PagePhoto).where(PagePhoto.page_id.in_(list(page_ids)))).all():
        delete_after_commit(db, storage, p.blob_key)
        db.delete(p)
    db.flush()


def _page_payload(db: Session, row: JournalPage, settings=None, now: datetime | None = None) -> dict:
    """A page as its writer is sent it: with whether it's shared, in which
    circle, and (build 52) with whom, when it's one person and not the
    whole circle."""
    return {
        "id": row.id,
        "day": row.day.isoformat(),
        "body": row.body,
        "ink": journal.ink_out(row.ink),
        "runs": page_runs(row),
        "pieces": page_pieces(db, row),
        "shared": bool(row.shared),
        "circle_id": row.circle_id if row.shared else None,
        "circle_name": circle_name(db, row.circle_id) if row.shared else None,
        "recipient": user_brief(db, row.recipient_id, settings, now) if row.shared and row.recipient_id else None,
        "photos": page_photos(db, row, settings, now),
        "created_at": iso(row.created_at),
        "updated_at": iso(row.updated_at),
    }


def _recipient(db: Session, user: User, circle_id: str, recipient_id: str) -> str:
    """The one person a page is shared with (build 52): someone else in the
    circle it's shared in, with no block between them either way."""
    if (
        recipient_id == user.id
        or db.get(Membership, (circle_id, recipient_id)) is None
        or recipient_id in blocked_ids(db, user.id)
    ):
        raise HTTPException(400, {"code": "bad_recipient"})
    return recipient_id


def _destination(db: Session, user: User, active: str | None, recipient_id: str | None) -> tuple[str, str | None]:
    """Where a page being shared lands: the circle on screen, and the one
    member of it it's for, or None for the whole circle."""
    _, circle = require_membership(db, user, active)
    if recipient_id is None:
        return circle.id, None
    return circle.id, _recipient(db, user, circle.id, recipient_id)


def _ink(value: str) -> str:
    value = journal.ink_in(value)
    if value not in journal.INKS:
        raise HTTPException(400, {"code": "bad_ink"})
    return value


def _words(value: str) -> str:
    words = clean(value, multiline=True)
    if not words:
        raise HTTPException(400, {"code": "empty_page"})
    return words


def _inked(runs: list[InkRun]) -> tuple[str, str, str | None]:
    """A page sent ink by ink: its words, the ink it begins in, and what's
    kept of the rest (None when it comes to one ink). Each stretch is
    cleaned like any text but keeps its own ends, since a space between
    two inks is the page's; only the page's ends are trimmed."""
    parts: list[list] = []
    for run in runs:
        ink = _ink(run.ink)
        words = clean(run.text, multiline=True, trim=False)
        if not words:
            continue
        if parts and parts[-1][0] == ink:
            parts[-1][1] += words
        else:
            parts.append([ink, words])
    while parts and not (lead := parts[0][1].lstrip()):
        parts.pop(0)
    if parts:
        parts[0][1] = lead
    while parts and not (tail := parts[-1][1].rstrip()):
        parts.pop()
    if parts:
        parts[-1][1] = tail
    body = "".join(words for _, words in parts)
    if not body:
        raise HTTPException(400, {"code": "empty_page"})
    if len(body) > journal.PAGE_MAX:
        raise HTTPException(422, "page too long")
    inks = json.dumps([[ink, len(words)] for ink, words in parts]) if len(parts) > 1 else None
    return body, parts[0][0], inks


def _canonical_marks(ranges: list[tuple[str, int, int]], body: str) -> str | None:
    """Marks in their one form: clamped to the words, a heading or a
    logging mark taken out to whole lines, empty ranges gone, same-kind
    ranges that overlap or touch made one, sorted by start then kind. A
    line has at most one logging mark, each line its own range; where two
    were sent for one line, the later wins. JSON, or None for none."""
    n = len(body)
    by_kind: dict[str, list[list[int]]] = {}
    logged: dict[int, tuple[str, int]] = {}  # line start -> kind, line end
    for kind, start, end in ranges:
        start, end = min(max(start, 0), n), min(max(end, 0), n)
        if end <= start:
            continue
        if kind in LOG_KINDS:
            # Each line the range has a character of, taken out to the whole
            # line: a range that starts on a line break marks the line after
            # it, not the one before (the phone cuts its pieces there too).
            at = start
            while at < end:
                nl = body.find("\n", at)
                stop = end if nl == -1 or nl >= end else nl
                if stop > at:
                    line = body.rfind("\n", 0, at) + 1
                    close = body.find("\n", at)
                    logged[line] = (kind, n if close == -1 else close)
                at = stop + 1
            continue
        if kind == "h":
            start = body.rfind("\n", 0, start) + 1
            nl = body.find("\n", end - 1)
            end = n if nl == -1 else nl
            if end <= start:
                continue
        by_kind.setdefault(kind, []).append([start, end])
    for start, (kind, end) in logged.items():
        by_kind.setdefault(kind, []).append([start, end])
    out: list[list] = []
    for kind, spans in by_kind.items():
        spans.sort()
        merged = [spans[0]]
        for a, b in spans[1:]:
            if a <= merged[-1][1]:
                merged[-1][1] = max(merged[-1][1], b)
            else:
                merged.append([a, b])
        out += [[kind, a, b] for a, b in merged]
    out.sort(key=lambda m: (m[1], m[0]))
    return json.dumps(out) if out else None


def _pieced(pieces: list[PagePiece]):
    """A page sent as pieces (build 91): its words, the ink it begins in,
    its inks, its marks (canonical JSON or None) and where each photo marker
    stood (id -> code point offset in the words). Each text piece is cleaned
    as `_inked` cleans a run; the page's ends are trimmed the same way and
    every offset shifts with them."""
    # Neighbouring words alike are one stretch before they're cleaned, as
    # the phone joins them (`PagePiece.canonical`), so NFC composes across
    # a cut that marks nothing, the same on both sides.
    runs: list[list] = []  # photo id, or [ink, b, hl, h, log, text]
    for piece in pieces:
        if piece.photo is not None:
            runs.append(piece.photo)
            continue
        key = [_ink(piece.ink), bool(piece.b), bool(piece.hl), bool(piece.h), piece.log]
        if runs and isinstance(runs[-1], list) and runs[-1][:5] == key:
            runs[-1][5] += piece.text
        else:
            runs.append(key + [piece.text])
    text_parts: list[tuple] = []  # ink, words, start, b, hl, h, log
    markers: list[tuple[str, int]] = []
    full, at = [], 0
    for run in runs:
        if isinstance(run, str):
            markers.append((run, at))
            continue
        ink, b, hl, h, log, raw = run
        words = clean(raw, multiline=True, trim=False)
        if not words:
            continue
        text_parts.append((ink, words, at, b, hl, h, log))
        full.append(words)
        at += len(words)
    joined = "".join(full)
    lead = len(joined) - len(joined.lstrip())
    body = joined.strip()
    if not body:
        raise HTTPException(400, {"code": "empty_page"})
    if len(body) > journal.PAGE_MAX:
        raise HTTPException(422, "page too long")
    n = len(body)

    def shift(x: int) -> int:
        return min(max(x - lead, 0), n)

    ink_runs: list[list] = []
    ranges: list[tuple[str, int, int]] = []
    for ink, words, start, b, hl, h, log in text_parts:
        a, z = shift(start), shift(start + len(words))
        if z <= a:
            continue
        if ink_runs and ink_runs[-1][0] == ink:
            ink_runs[-1][1] += z - a
        else:
            ink_runs.append([ink, z - a])
        for flag, kind in ((b, "b"), (hl, "hl"), (h, "h")):
            if flag:
                ranges.append((kind, a, z))
        if log:
            ranges.append((log, a, z))
    inks = json.dumps(ink_runs) if len(ink_runs) > 1 else None
    offsets: dict[str, int] = {}
    for pid, off in markers:
        offsets.setdefault(pid, shift(off))
    return body, ink_runs[0][0], inks, _canonical_marks(ranges, body), offsets


def _place_photos(db: Session, row: JournalPage, offsets: dict[str, int]) -> None:
    """Where the page's photos now sit: those the pieces name at their
    offsets, the rest unplaced. Ids that aren't this page's are ignored."""
    for p in db.scalars(select(PagePhoto).where(PagePhoto.page_id == row.id)).all():
        p.at = offsets.get(p.id)


def _unplace_photos(db: Session, row: JournalPage) -> None:
    for p in db.scalars(select(PagePhoto).where(PagePhoto.page_id == row.id)).all():
        p.at = None


def _own_page(db: Session, user: User, page_id: str) -> JournalPage:
    row = db.get(JournalPage, page_id)
    if row is None or row.owner_id != user.id:
        raise HTTPException(404, "not found")
    return row


@router.get("/me/journal")
def my_journal(
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    settings=Depends(get_settings),
    clock=Depends(get_clock),
    limit: int = Query(default=BOOK_PAGE, ge=1, le=BOOK_PAGE_MAX),
    after: date | None = Query(default=None),
):
    """Your journal: what you call it, and its written pages from the
    first day, oldest first as a book is read, a stretch at a time
    (`after` is the last day of the stretch before)."""
    rows = db.scalars(
        select(JournalPage)
        .where(JournalPage.owner_id == user.id, True if after is None else JournalPage.day > after)
        .order_by(JournalPage.day)
        .limit(limit + 1)
    ).all()
    stretch, more = rows[:limit], len(rows) > limit
    now = clock.now()
    return {
        "title": user.journal_title,
        # Build 53: the photo on your book's cover, your own newest keep;
        # build 76, or the one you chose.
        **_my_cover(db, user, settings, now),
        "pages": [_page_payload(db, r, settings, now) for r in stretch],
        "next_after": stretch[-1].day.isoformat() if more else None,
    }


@router.put("/me/journal/today", dependencies=[per_person("journal")])
def write_today(
    body: TodaysPageBody,
    background: BackgroundTasks,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
    active: str | None = Depends(active_circle_id),
    notifier=Depends(get_notifier),
):
    """Today's page: the server says which day (the writer's own, from the
    zone the phone sends). One a day in each book (build 87; one a day in
    all until then): writing again in the same book replaces that book's
    page, it doesn't add to it, and never touches another book's. `shared`
    says which book (build 51): true, the shared journal of the circle on
    screen; false, the writer's own. With `shared` true, `recipient_id`
    (build 52) makes it one member's of that circle rather than the whole
    circle's; that's still the circle's page for the day, so writing to
    the whole circle after it moves it there. Left out (a build before 87,
    which knew one page a day), the page rewritten is today's private one,
    or else the one shared today, or a new private one. A page that lands
    somewhere it wasn't tells the people who read it there, if they asked
    (§10 N7, build 57); a rewrite in place tells nobody."""
    tz = _zone(user, body.tz)
    marks = offsets = None
    if body.pieces is not None:
        words, ink, inks, marks, offsets = _pieced(body.pieces)
    elif body.runs:
        words, ink, inks = _inked(body.runs)
    else:
        words, ink, inks = _words(body.body), _ink(body.ink), None
    now = clock.now()
    day = journal.local_day(now, tz)
    today = db.scalars(
        select(JournalPage).where(JournalPage.owner_id == user.id, JournalPage.day == day).order_by(JournalPage.created_at)
    ).all()
    if body.shared:
        circle_id, recipient_id = _destination(db, user, active, body.recipient_id)
        shared, slot = True, circle_id
        was = next((p for p in today if p.slot == slot), None)
    elif body.shared is False:
        shared, circle_id, recipient_id, slot = False, None, None, ""
        was = next((p for p in today if p.slot == ""), None)
    else:
        was = next((p for p in today if not p.shared), None) or next(iter(today), None)
        if was is not None:
            shared, circle_id, recipient_id, slot = was.shared, was.circle_id, was.recipient_id, was.slot
        else:
            shared, circle_id, recipient_id, slot = False, None, None, ""
    if shared:
        # What a circle (or someone in it) reads goes past the word filter;
        # a private page doesn't.
        refuse_objectionable(words)
    # Within its circle, from one person to the whole circle or another.
    moved = was is not None and was.shared and (was.circle_id, was.recipient_id) != (circle_id, recipient_id)
    landed = shared and (was is None or moved)
    if moved:
        # Out of where it was: the hearts left on it there go.
        sharing.drop_hearts(db, was.id)
    if was is None:
        row = JournalPage(
            id=new_id(), owner_id=user.id, day=day, body=words, ink=ink, inks=inks, marks=marks, shared=shared,
            circle_id=circle_id, recipient_id=recipient_id, slot=slot, created_at=now, updated_at=now,
        )
        db.add(row)
        try:
            db.flush()
        except IntegrityError:
            # Two at once, for the same book: the other one is that book's page.
            raise HTTPException(409, {"code": "page_there"})
    else:
        row = was
        same = row.body == words
        row.body, row.ink, row.inks = words, ink, inks
        if offsets is not None:
            row.marks = marks
            _place_photos(db, row, offsets)
        elif not same:
            # Old clients don't know marks: new words leave them nowhere to stand.
            row.marks = None
            _unplace_photos(db, row)
        row.shared, row.circle_id, row.recipient_id = shared, circle_id, recipient_id
        row.updated_at = now
    if landed:
        event("page_shared", circle=circle_id, user=user.id)
        send_journal_page_notices(db, notifier, row, user, now, later=background)
    return _page_payload(db, row, settings, now)


@router.patch("/me/journal/pages/{page_id}", dependencies=[per_person("journal")])
def edit_page(
    page_id: str,
    body: PagePatch,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
):
    """Rewrite a page you've written, or change its ink. Its day stays.
    Sent ink by ink (`runs`), that's the page. Sent as words or one ink,
    the page is all one ink again: new words have nowhere to keep the old
    stretches, and a change of ink is the whole page's."""
    row = _own_page(db, user, page_id)
    was_body = row.body
    if body.pieces is not None:
        row.body, row.ink, row.inks, row.marks, offsets = _pieced(body.pieces)
        _place_photos(db, row, offsets)
    else:
        if body.runs:
            row.body, row.ink, row.inks = _inked(body.runs)
        else:
            if body.body is not None:
                row.body = _words(body.body)
                row.inks = None
            if body.ink is not None:
                row.ink = _ink(body.ink)
                row.inks = None
        if row.body != was_body:
            row.marks = None
            _unplace_photos(db, row)
    if row.shared:
        # A page in a circle's book (or shared with one person in it) is
        # still read once it's rewritten.
        refuse_objectionable(row.body)
    row.updated_at = now = clock.now()
    return _page_payload(db, row, settings, now)


@router.delete("/me/journal/pages/{page_id}", status_code=204)
def delete_page(
    page_id: str,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    storage=Depends(get_storage),
):
    """A page never fades, but its writer can always tear it out. Out of
    a circle's book too, if it was in one, and its photos with it."""
    row = _own_page(db, user, page_id)
    db.execute(delete(PageHeart).where(PageHeart.page_id == row.id))
    forget_page_photos(db, storage, [row.id])
    db.delete(row)


# --- A page's photos (build 87) ---------------------------------------------
#
# Up to two photos its writer puts on a page, as illustrations: placed, not
# gridded, each at a slight lean of its own. They belong to the page: never
# in Today, never kept, never fading, never a journal's cover, nothing else
# reads them. Whoever reads the page sees them (its writer alone, or the
# circle or one person it's shared with); they go when the page does.

_TURNS = [t for t in range(-14, 15) if abs(t) >= 4]


@router.post("/me/journal/pages/{page_id}/photos", status_code=201, dependencies=[per_person("avatar")])
def add_page_photo(
    page_id: str,
    file: UploadFile = File(...),
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
    storage=Depends(get_storage),
):
    """A photo from the phone's library, put on one of your pages. A third
    on one page is refused (409 `page_full`)."""
    row = _own_page(db, user, page_id)
    taken = set(db.scalars(select(PagePhoto.place).where(PagePhoto.page_id == row.id)).all())
    free = [n for n in range(physics.PHOTOS_PER_PAGE) if n not in taken]
    if not free:
        raise HTTPException(409, {"code": "page_full"})
    data = file.file.read(settings.max_upload_bytes + 1)
    if len(data) > settings.max_upload_bytes:
        raise HTTPException(413, {"code": "too_large"})
    try:
        jpeg, width, height = process_page_photo(data)
    except BadImage:
        raise HTTPException(400, {"code": "bad_image"})
    except Busy:
        raise HTTPException(503, {"code": "busy"})
    photo_id = new_id()
    key = f"page-photos/{user.id}-{photo_id}.jpg"
    now = clock.now()
    photo = PagePhoto(
        id=photo_id, page_id=row.id, owner_id=user.id, place=free[0],
        turn=_TURNS[int(photo_id[:8], 16) % len(_TURNS)],
        blob_key=key, width=width, height=height, created_at=now,
        # Put on from the page's menu, with no cursor to say where (build
        # 91): after the last word, where the next thing on paper would go.
        # The editor sends its own place for it once it's on.
        at=len(row.body),
    )
    db.add(photo)
    try:
        db.flush()
    except IntegrityError:
        # Two at once for the same place: one of them is the page's.
        db.rollback()
        raise HTTPException(409, {"code": "page_full"})
    storage.put(key, jpeg)
    row.updated_at = now
    event("page_photo_added", user=user.id)
    return _page_payload(db, row, settings, now)


@router.delete("/me/journal/pages/{page_id}/photos/{photo_id}")
def remove_page_photo(
    page_id: str,
    photo_id: str,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
    storage=Depends(get_storage),
):
    """Take a photo off your page. The file goes once this commits."""
    row = _own_page(db, user, page_id)
    photo = db.get(PagePhoto, photo_id)
    if photo is None or photo.page_id != row.id:
        raise HTTPException(404, "not found")
    delete_after_commit(db, storage, photo.blob_key)
    db.delete(photo)
    row.updated_at = now = clock.now()
    db.flush()
    return _page_payload(db, row, settings, now)


# --- The shared journal ---------------------------------------------------------
#
# Build 51. A page is its writer's alone until they put it in a circle's
# shared journal; then the circle reads it, in a book of facing pages: two
# people's pages from the same day, side by side. Who faces whom is
# `journal.pairings`, the same for every member. A reader may leave one
# heart on a page; only its writer is told who, as faces, and nobody is
# told how many. No comments, no notification for a heart, and a shared
# page doesn't fade. Since build 57 a page landing in a shared journal is a
# notice to those who read it there and asked for one (§10 N7). The word filter is on shared pages (a circle reads them), never on
# private ones.
#
# Build 52: a page can be shared with one person in the circle instead
# (`recipient_id`). Its writer and that person read it, as a `single` on
# its day, never paired on a spread; only that person may leave a heart on
# it; nobody else in the circle is sent anything about it.

SPREAD_DAYS = 30
SPREAD_DAYS_MAX = 60


def _heart_faces(db: Session, settings, now: datetime, row: JournalPage, blocked: set[str]) -> list[dict]:
    """Who left a heart on a page, for its writer: faces, never a number,
    in the order they were left, minus anyone a block stands between."""
    who = db.scalars(
        select(PageHeart.user_id).where(PageHeart.page_id == row.id).order_by(PageHeart.created_at, PageHeart.user_id)
    ).all()
    return [user_brief(db, uid, settings, now) for uid in who if uid not in blocked]


def _shared_payload(
    db: Session, settings, now: datetime, row: JournalPage, viewer: User, blocked: set[str]
) -> dict:
    """A page as a circle's book shows it: its words in their inks and who
    wrote it. The reader's own heart is theirs to see; who else left one is
    only ever sent to the writer."""
    mine = row.owner_id == viewer.id
    return {
        "id": row.id,
        "day": row.day.isoformat(),
        "body": row.body,
        "ink": journal.ink_out(row.ink),
        "runs": page_runs(row),
        "pieces": page_pieces(db, row),
        "writer": user_brief(db, row.owner_id, settings, now),
        # Build 52: the one person it's shared with, or None for a page in
        # the circle's book.
        "to": user_brief(db, row.recipient_id, settings, now) if row.recipient_id else None,
        "pieces": page_pieces(db, row),
        "photos": page_photos(db, row, settings, now),
        "mine": mine,
        "hearted": (not mine) and db.get(PageHeart, (row.id, viewer.id)) is not None,
        "hearts": _heart_faces(db, settings, now, row, blocked) if mine else None,
    }


@router.patch("/journal/{page_id}", dependencies=[per_person("journal")])
def share_page(
    page_id: str,
    body: ShareBody,
    background: BackgroundTasks,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    settings=Depends(get_settings),
    clock=Depends(get_clock),
    active: str | None = Depends(active_circle_id),
    notifier=Depends(get_notifier),
):
    """Put a page you've written into the shared journal of the circle on
    screen, or give it to one person in that circle (`recipient_id`, build
    52), or take it back. Shared, it's read in that circle's book and no
    longer in your own (build 87: the phone builds your own book from the
    pages that aren't shared); taken back, it's in yours again. Landing
    somewhere new tells the people who read it there, if they asked (§10
    N7, build 57); taking it back tells nobody.

    A day has one page in each book (build 87), so a page can't go where
    that book already has one for its day: 409 `page_there`, and nothing
    moves. (Within one circle, from the whole of it to one person in it or
    back, is the same book.)"""
    row = _own_page(db, user, page_id)
    now = clock.now()
    if body.shared:
        circle_id, recipient_id = _destination(db, user, active, body.recipient_id)
        refuse_objectionable(row.body)
        landed = not row.shared or (row.circle_id, row.recipient_id) != (circle_id, recipient_id)
        if landed:
            _take_slot(db, row, circle_id)
            # Somewhere new (from another book or person, perhaps: the
            # hearts left on it there don't come with it).
            sharing.drop_hearts(db, row.id)
            event("page_shared", circle=circle_id, user=user.id)
        row.shared, row.circle_id, row.recipient_id = True, circle_id, recipient_id
        if landed:
            send_journal_page_notices(db, notifier, row, user, now, later=background)
    elif row.shared:
        _take_slot(db, row, "")
        sharing.drop_hearts(db, row.id)
        row.shared, row.circle_id, row.recipient_id = False, None, None
    return _page_payload(db, row, settings, now)


def _take_slot(db: Session, row: JournalPage, slot: str) -> None:
    """Move a page into a book's place for its day, or 409 `page_there`
    when that book has a page that day already."""
    if row.slot == slot:
        return
    there = db.scalars(
        select(JournalPage.id).where(
            JournalPage.owner_id == row.owner_id, JournalPage.day == row.day,
            JournalPage.slot == slot, JournalPage.id != row.id,
        )
    ).first()
    if there is not None:
        raise HTTPException(409, {"code": "page_there"})
    row.slot = slot


@router.get("/circles/{circle_id}/journal")
def shared_journal(
    circle_id: str,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    settings=Depends(get_settings),
    clock=Depends(get_clock),
    limit: int = Query(default=SPREAD_DAYS, ge=1, le=SPREAD_DAYS_MAX),
    after: date | None = Query(default=None),
):
    """A circle's shared journal: its days oldest first, a stretch at a time
    (`after` is the last day of the stretch before), each day as spreads of
    two facing pages. A day nobody wrote isn't there. A member reads from
    the day they joined. Who faces whom is worked out from everyone who
    wrote that day, so it's the same for every reader; a page a block hides
    is simply missing from its spread.

    Build 52: each day also has `singles`, the pages in this circle shared
    with one person, where the reader is that person or wrote it. They're
    never paired, and read whatever day the reader joined. A day is in the
    book for a reader when it has a spread or a single they can read."""
    membership, circle = membership_in(db, user, circle_id)
    since = sharing.joined_day(membership, user)
    blocked = blocked_ids(db, user.id)
    in_book = (
        JournalPage.circle_id == circle.id,
        JournalPage.shared.is_(True),
        JournalPage.recipient_id.is_(None),
        JournalPage.day >= since,
    )
    # Pages for one person: the reader's own to someone, or someone's to the
    # reader, with no block between the two.
    singles_of = (
        JournalPage.circle_id == circle.id,
        JournalPage.shared.is_(True),
        JournalPage.recipient_id.is_not(None),
        or_(JournalPage.owner_id == user.id, JournalPage.recipient_id == user.id),
        JournalPage.owner_id.not_in(blocked),
        JournalPage.recipient_id.not_in(blocked),
    )
    later = True if after is None else JournalPage.day > after

    def days_of(where) -> list[date]:
        return list(db.scalars(
            select(JournalPage.day).where(*where, later).distinct().order_by(JournalPage.day).limit(limit + 1)
        ).all())

    days = sorted(set(days_of(in_book)) | set(days_of(singles_of)))[: limit + 1]
    stretch, more = days[:limit], len(days) > limit
    rows = db.scalars(select(JournalPage).where(*in_book, JournalPage.day.in_(stretch))).all() if stretch else []
    by_day: dict[date, dict[str, JournalPage]] = {}
    for row in rows:
        by_day.setdefault(row.day, {})[row.owner_id] = row
    single_rows = db.scalars(
        select(JournalPage)
        .where(*singles_of, JournalPage.day.in_(stretch))
        .order_by(JournalPage.owner_id, JournalPage.id)
    ).all() if stretch else []
    singles_by_day: dict[date, list[JournalPage]] = {}
    for row in single_rows:
        singles_by_day.setdefault(row.day, []).append(row)
    now = clock.now()

    def page(day: date, writer: str | None) -> dict | None:
        if writer is None or writer in blocked:
            return None
        return _shared_payload(db, settings, now, by_day[day][writer], user, blocked)

    out = []
    for day in stretch:
        spreads = []
        for left, right in journal.pairings(day, circle.id, list(by_day.get(day, {}))):
            a, b = page(day, left), page(day, right)
            if a is None and b is None:
                continue
            # Whatever can be read is on the left; the right is its facing
            # page, or nothing.
            spreads.append({"left": a or b, "right": b if a else None})
        singles = [_shared_payload(db, settings, now, row, user, blocked) for row in singles_by_day.get(day, [])]
        if spreads or singles:
            out.append({"day": day.isoformat(), "spreads": spreads, "singles": singles})
    return {"days": out, "next_after": stretch[-1].isoformat() if more else None}


@router.post("/journal/{page_id}/heart")
def heart_page(
    page_id: str,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
):
    """Leave your heart on a shared page, or take it back: one each. Not on
    your own."""
    row = sharing.readable_page(db, user, page_id)
    if row is None:
        raise HTTPException(404, "not found")
    if row.owner_id == user.id:
        raise HTTPException(400, {"code": "own_page"})
    mine = (PageHeart.page_id == row.id, PageHeart.user_id == user.id)
    if db.scalars(select(PageHeart).where(*mine)).first() is not None:
        db.execute(delete(PageHeart).where(*mine))
        return {"hearted": False}
    # A double tap arrives as two requests; the second finds it there.
    db.execute(
        sqlite_insert(PageHeart)
        .values(page_id=row.id, user_id=user.id, created_at=clock.now())
        .on_conflict_do_nothing()
    )
    return {"hearted": True}


@router.get("/journal/{page_id}/hearts")
def page_hearts(
    page_id: str,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    settings=Depends(get_settings),
    clock=Depends(get_clock),
):
    """Who left a heart on your page: faces, to its writer only. To anyone
    else there's no such thing."""
    row = db.get(JournalPage, page_id)
    if row is None or row.owner_id != user.id or not row.shared:
        raise HTTPException(404, "not found")
    return {"hearts": _heart_faces(db, settings, clock.now(), row, blocked_ids(db, user.id))}


def _my_cover(db: Session, user: User, settings, now) -> dict:
    """Your journal's cover: a photo you chose (build 76), which nothing
    automatic ever replaces, or else the automatic one."""
    if user.journal_cover_key:
        return {
            "cover_photo_id": None,
            "cover_url": read_url(settings, user.journal_cover_key, now),
            "cover_chosen": True,
        }
    return {**sharing.cover(db, user, settings, now), "cover_chosen": False}


@router.post("/me/journal/cover", dependencies=[per_person("avatar")])
def choose_journal_cover(
    file: UploadFile = File(...),
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
    storage=Depends(get_storage),
):
    """A photo from your phone's library for your journal's cover (build
    76): upright, small, with no EXIF at all. Yours alone, as the title is;
    shared journals have no chosen photo. It stays until you choose another
    or put the automatic one back."""
    data = file.file.read(settings.max_upload_bytes + 1)
    if len(data) > settings.max_upload_bytes:
        raise HTTPException(413, {"code": "too_large"})
    try:
        jpeg = process_cover(data)
    except BadImage:
        raise HTTPException(400, {"code": "bad_image"})
    except Busy:
        raise HTTPException(503, {"code": "busy"})
    # A new name each time, so a link to the old picture never shows the
    # new one, and the old one is deleted.
    old = user.journal_cover_key
    key = f"journal-covers/{user.id}-{new_id()}.jpg"
    storage.put(key, jpeg)
    user.journal_cover_key = key
    delete_after_commit(db, storage, old)
    return _my_cover(db, user, settings, clock.now())


@router.patch("/me/journal")
def change_journal(
    body: JournalPatch,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
    storage=Depends(get_storage),
):
    """Rename your journal, or put its automatic cover back (build 76).
    A name is trimmed, must say something (400 `empty_title`) and fit the
    cover (400 `title_too_long`)."""
    if "title" in body.model_fields_set:
        title = clean(body.title or "")
        if not title:
            raise HTTPException(400, {"code": "empty_title"})
        if len(title) > journal.TITLE_MAX:
            raise HTTPException(400, {"code": "title_too_long"})
        user.journal_title = title
    if "cover" in body.model_fields_set and user.journal_cover_key:
        delete_after_commit(db, storage, user.journal_cover_key)
        user.journal_cover_key = None
    return {"title": user.journal_title, **_my_cover(db, user, settings, clock.now())}


@router.put("/me/journal/title")
def name_journal(
    body: JournalTitleBody,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
):
    """What the journal is called, on its cover. Blank is the app's own."""
    title = clean(body.title)
    if len(title) > journal.TITLE_MAX:
        raise HTTPException(400, {"code": "title_too_long"})
    user.journal_title = title or None
    return {"title": user.journal_title}


# --- The circle's question of the week (build 26, until build 85) -------------
#
# The weeks already answered stay readable, from the week a member joined;
# no new week starts. The routes that asked and answered this week's are
# gone (404), so a phone from before build 85 shows no question at all
# rather than a weekly one beside the daily.


def _prompt_payload(prompt: CirclePrompt) -> dict:
    return {
        "id": prompt.id,
        "text": prompt.prompt,
        "week_start": prompt.week_start.isoformat(),
        "week_end": journal.week_end(prompt.week_start).isoformat(),
        "reveals_at": iso(journal.reveals_at(prompt.week_start)),
    }


def _answer_payload(db: Session, settings, now: datetime, row: PromptResponse) -> dict:
    return {
        "id": row.id,
        "author": user_brief(db, row.user_id, settings, now),
        "body": row.body,
        "created_at": iso(row.created_at),
    }


def _answers(db: Session, settings, now: datetime, prompt: CirclePrompt, viewer: User) -> list[dict]:
    """A week's answers, in the order they were written, without anyone a
    block stands between."""
    hidden = blocked_ids(db, viewer.id)
    rows = db.scalars(
        select(PromptResponse)
        .where(PromptResponse.prompt_id == prompt.id)
        .order_by(PromptResponse.created_at, PromptResponse.id)
    ).all()
    return [_answer_payload(db, settings, now, r) for r in rows if r.user_id not in hidden]


def _first_week(membership: Membership) -> date:
    """The first week a member reads: the one they joined in. The weeks
    before were answered for the people who were here then."""
    return journal.question_week(membership.joined_at)


@router.get("/circles/{circle_id}/prompts")
def circle_journal(
    circle_id: str,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
    limit: int = Query(default=PAGE, ge=1, le=PAGE_MAX),
    cursor: str | None = Query(default=None, max_length=200),
):
    """The circle journal: every week's question whose answers are open,
    newest first, with what everyone said, from the week you joined on. A
    week nobody answered (that you can see) isn't a page. The weeks stop at
    build 85, when the question became a daily one."""
    membership, circle = membership_in(db, user, circle_id)
    now = clock.now()
    rows = db.scalars(
        select(CirclePrompt)
        .where(
            CirclePrompt.circle_id == circle.id,
            CirclePrompt.week_start <= journal.last_revealed_week(now),
            CirclePrompt.week_start >= _first_week(membership),
            _before((CirclePrompt.week_start, CirclePrompt.id), cursor),
        )
        .order_by(CirclePrompt.week_start.desc(), CirclePrompt.id.desc())
        .limit(limit + 1)
    ).all()
    page, more = rows[:limit], len(rows) > limit
    weeks = []
    for prompt in page:
        answers = _answers(db, settings, now, prompt, user)
        if answers:
            weeks.append(_prompt_payload(prompt) | {"responses": answers})
    return {
        "prompts": weeks,
        "next_cursor": _cursor(page[-1].week_start, page[-1].id) if more else None,
    }


# --- The circle's question of the day (build 85) ------------------------------
#
# Who answers, when a day opens and who is waited for are in `questions.py`.
# Before a day opens, someone who has answered sees who is still to answer,
# as faces, and nothing else: no count, no "3 of 9", nobody's words.


class DayAnswerBody(BaseModel):
    body: str = Field(min_length=1, max_length=journal.ANSWER_MAX)
    # The phone's zone, so the day is the answerer's own.
    tz: str | None = Field(default=None, max_length=64)


class NudgeBody(BaseModel):
    tz: str | None = Field(default=None, max_length=64)


def _day_question_payload(question: DayQuestion) -> dict:
    return {"id": question.id, "day": question.day.isoformat(), "text": question.prompt}


def _day_answer_payload(db: Session, settings, now: datetime, row: DayAnswer) -> dict:
    return {
        "id": row.id,
        "author": user_brief(db, row.user_id, settings, now),
        "body": row.body,
        "created_at": iso(row.created_at),
    }


def _day_answers(db: Session, settings, now: datetime, question: DayQuestion, viewer: User) -> list[dict]:
    """A day's answers, in the order written, without anyone a block stands
    between."""
    hidden = blocked_ids(db, viewer.id)
    return [
        _day_answer_payload(db, settings, now, row)
        for row in questions.answers(db, question)
        if row.user_id not in hidden
    ]


def _day(db: Session, settings, now: datetime, question: DayQuestion, user: User, today: date) -> dict:
    """What someone is shown of a day's question. Before it opens: the
    question, their own answer, and once they've answered, the faces of who
    is still to answer. After: everyone's answers."""
    revealed = questions.reveal_if_due(db, question, now)
    mine = questions.mine(db, question, user)
    waiting: list[dict] = []
    can_nudge = False
    if mine is not None and not revealed:
        hidden = blocked_ids(db, user.id)
        still = [u for u in questions.still_to_answer(db, question, now) if u.id != user.id and u.id not in hidden]
        waiting = [user_brief(db, u.id, settings, now) for u in still]
        can_nudge = mine.nudged_at is None and any(questions.today_for(u, now) == question.day for u in still)
    return {
        "question": _day_question_payload(question),
        "answer": _day_answer_payload(db, settings, now, mine) if mine else None,
        "open": mine is None and not revealed and question.day == today,
        "revealed": revealed,
        "waiting_on": waiting,
        "can_nudge": can_nudge,
        # Only whether you did, today: never who else has, or how often.
        "nudged": bool(mine is not None and mine.nudged_at is not None and not revealed),
        "answers": _day_answers(db, settings, now, question, user) if revealed else None,
    }


def _previous(db: Session, settings, now: datetime, circle_id: str, membership: Membership, user: User, today: date):
    """Yesterday's question, on your calendar, once it's open and has words
    you can read: the day that most often opens at someone else's midnight."""
    yesterday = today - timedelta(days=1)
    if yesterday < questions.joined_on(membership, user):
        return None
    question = questions.existing(db, circle_id, yesterday)
    if question is None or not questions.reveal_if_due(db, question, now):
        return None
    words = _day_answers(db, settings, now, question, user)
    if not words:
        return None
    return {"question": _day_question_payload(question), "answers": words}


def _todays(db: Session, settings, now: datetime, membership: Membership, circle_id: str, user: User, tz: str):
    today = journal.local_day(now, tz)
    question = questions.question_for(db, circle_id, today, now)
    return question, today, _day(db, settings, now, question, user, today) | {
        "previous": _previous(db, settings, now, circle_id, membership, user, today)
    }


@router.get("/circles/{circle_id}/question")
def todays_question(
    circle_id: str,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
    tz: str | None = Query(default=None, max_length=64),
):
    """Today's question, on your own calendar, and where it stands for you."""
    membership, circle = membership_in(db, user, circle_id)
    now = clock.now()
    _, _, payload = _todays(db, settings, now, membership, circle.id, user, _zone(user, tz))
    return payload


@router.post("/circles/{circle_id}/question/answer", status_code=201, dependencies=[per_person("journal")])
def answer_todays_question(
    circle_id: str,
    body: DayAnswerBody,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
):
    """Your answer to today's question, once. If you were the last the day
    was waiting for, everyone's answers open now."""
    membership, circle = membership_in(db, user, circle_id)
    now = clock.now()
    tz = _zone(user, body.tz)
    today = journal.local_day(now, tz)
    question = questions.question_for(db, circle.id, today, now)
    if questions.reveal_if_due(db, question, now):
        raise HTTPException(409, {"code": "question_closed"})
    words = clean_optional(body.body, multiline=True)
    if words is None:
        raise HTTPException(400, {"code": "empty_answer"})
    refuse_objectionable(words)
    written = db.execute(
        sqlite_insert(DayAnswer)
        .values(id=new_id(), question_id=question.id, user_id=user.id, body=words, created_at=now)
        .on_conflict_do_nothing(index_elements=["question_id", "user_id"])
    )
    if not written.rowcount:
        raise HTTPException(409, {"code": "already_answered"})
    db.flush()
    event("question_answered", user=user.id, circle=circle.id)
    _, _, payload = _todays(db, settings, now, membership, circle.id, user, tz)
    return payload


@router.post("/circles/{circle_id}/question/nudge")
def nudge(
    circle_id: str,
    body: NudgeBody,
    background: BackgroundTasks,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
    notifier=Depends(get_notifier),
):
    """One tap, once a day, for someone who has answered: "{name} is still
    waiting on you" to those still to answer whose day it is (§10 N8). Says
    nothing back about who heard it, or how many."""
    membership, circle = membership_in(db, user, circle_id)
    now = clock.now()
    tz = _zone(user, body.tz)
    today = journal.local_day(now, tz)
    question = questions.question_for(db, circle.id, today, now)
    if questions.reveal_if_due(db, question, now):
        raise HTTPException(409, {"code": "question_closed"})
    mine = questions.mine(db, question, user)
    if mine is None:
        raise HTTPException(409, {"code": "answer_first"})
    if mine.nudged_at is not None:
        raise HTTPException(409, {"code": "already_nudged"})
    mine.nudged_at = now
    recipients = [u for u in questions.still_to_answer(db, question, now) if questions.today_for(u, now) == today]
    send_question_nudges(db, notifier, question, user, recipients, now, later=background)
    event("question_nudged", user=user.id, circle=circle.id)
    _, _, payload = _todays(db, settings, now, membership, circle.id, user, tz)
    return payload


@router.get("/me/questions")
def my_question_days(
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
    limit: int = Query(default=PAGE, ge=1, le=PAGE_MAX),
    cursor: str | None = Query(default=None, max_length=200),
):
    """The days of the circles' questions, for each circle's book (build 87;
    they were in your own book until then): every day that has opened in a
    circle you're in, from the day you joined it, newest first, a page
    each, with what everyone said. A day nobody answered (that you can see)
    isn't a page. Leaving a circle takes its days out of your hands; they
    were the circle's to read together.

    `pending` (build 87, with the first stretch only): the days you've
    answered that haven't opened yet, each with your own answer and
    nothing of anyone else's, not even whether they've answered. The
    circle's book shows it as a page waiting to be read."""
    now = clock.now()
    rows = db.execute(
        select(Membership, Circle).join(Circle, Circle.id == Membership.circle_id).where(Membership.user_id == user.id)
    ).all()
    if not rows:
        return {"days": [], "pending": [], "next_cursor": None}
    first = {m.circle_id: questions.joined_on(m, user) for m, _ in rows}
    names = {c.id: c for _, c in rows}
    # Open what's due first, so the book and Today agree.
    for question in db.scalars(
        select(DayQuestion).where(DayQuestion.circle_id.in_(first), DayQuestion.revealed_at.is_(None))
    ).all():
        questions.reveal_if_due(db, question, now)
    window = (
        DayQuestion.circle_id.in_(first),
        DayQuestion.revealed_at.is_not(None),
        # A day nobody answered is never a page: don't walk them one by one.
        select(DayAnswer.question_id).where(DayAnswer.question_id == DayQuestion.id).exists(),
    )
    days: list[dict] = []
    after, finished = cursor, False
    while len(days) < limit and not finished:
        batch = db.scalars(
            select(DayQuestion)
            .where(*window, _before((DayQuestion.day, DayQuestion.id), after))
            .order_by(DayQuestion.day.desc(), DayQuestion.id.desc())
            .limit(PAGE_MAX)
        ).all()
        finished = len(batch) < PAGE_MAX
        for question in batch:
            after = _cursor(question.day, question.id)
            if question.day < first[question.circle_id]:
                continue
            words = _day_answers(db, settings, now, question, user)
            if not words:
                continue
            days.append({
                "circle": {"id": question.circle_id, "name": names[question.circle_id].name},
                "question": _day_question_payload(question),
                "answers": words,
            })
            if len(days) == limit:
                break
    more = after is not None and db.scalars(
        select(DayQuestion.id).where(*window, _before((DayQuestion.day, DayQuestion.id), after)).limit(1)
    ).first() is not None
    pending = []
    if cursor is None:
        waiting = db.execute(
            select(DayQuestion, DayAnswer)
            .join(DayAnswer, DayAnswer.question_id == DayQuestion.id)
            .where(
                DayQuestion.circle_id.in_(first), DayQuestion.revealed_at.is_(None), DayAnswer.user_id == user.id,
            )
            .order_by(DayQuestion.day.desc(), DayQuestion.id.desc())
        ).all()
        pending = [
            {
                "circle": {"id": question.circle_id, "name": names[question.circle_id].name},
                "question": _day_question_payload(question),
                "answer": _day_answer_payload(db, settings, now, answer),
            }
            for question, answer in waiting
        ]
    return {"days": days, "pending": pending, "next_cursor": after if more else None}


def readable_day_answer(db: Session, user: User, answer_id: str, now: datetime) -> DayAnswer | None:
    """A day's answer this person could have read: open, in a circle they're
    in, from a day they were there for. What a report may be about."""
    row = db.get(DayAnswer, answer_id)
    question = db.get(DayQuestion, row.question_id) if row else None
    membership = db.get(Membership, (question.circle_id, user.id)) if question else None
    if (
        membership is None
        or not questions.reveal_if_due(db, question, now)
        or question.day < questions.joined_on(membership, user)
    ):
        return None
    return row


def readable_answer(db: Session, user: User, response_id: str, now: datetime) -> PromptResponse | None:
    """An answer this person could have read: open, in a circle they're in,
    from a week they were there for. What a report may be about."""
    row = db.get(PromptResponse, response_id)
    prompt = db.get(CirclePrompt, row.prompt_id) if row else None
    membership = db.get(Membership, (prompt.circle_id, user.id)) if prompt else None
    if (
        membership is None
        or not journal.revealed(prompt.week_start, now)
        or prompt.week_start < _first_week(membership)
    ):
        return None
    return row


def delete_answers(db: Session, answers) -> None:
    """Delete answers. A report about one outlives it, so it can still be
    closed, but no longer points at words that are gone."""
    for row in answers:
        db.execute(update(Report).where(Report.response_id == row.id).values(response_id=None))
        db.delete(row)
