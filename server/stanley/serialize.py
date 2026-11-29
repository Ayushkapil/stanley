"""Response shaping. Invariant A2 is enforced structurally here: the photo
payload has no field for anchor identities or counts — only the caller's own
anchor state. Who-anchored lists exist solely on the owner-only endpoint."""
from __future__ import annotations

from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from . import physics
from .config import Settings
from .decay import owner_hash_for
from .models import Anchor, Block, Circle, CircleNote, Comment, JournalEntry, Like, Photo, PhotoImage, PhotoTag, User
from .storage import read_url

DEPARTED = "departed"
# Someone who signed in but has not told us their name yet. Apple hands over a
# name only on the first authorization, and only if the person agrees to share
# it, so this is an ordinary state for a brand-new member — not a departure.
# Conflating the two told every new member's circle that they had already left.
UNNAMED = "New member"


def iso(dt: datetime | None) -> str | None:
    return dt.isoformat() if dt else None


def avatar_url(settings: Settings | None, key: str | None, now: datetime | None) -> str | None:
    """Avatars are identity, not content — they don't decay, but reads are still
    short-TTL signed (§9). None when there's no avatar or no signing context."""
    if not settings or not key or now is None:
        return None
    return read_url(settings, key, now)


def blocked_ids(session: Session, user_id: str) -> set[str]:
    """Blocking hides content bidirectionally within the circle (§15)."""
    out = set(
        session.scalars(select(Block.blocked_id).where(Block.blocker_id == user_id)).all()
    )
    out.update(
        session.scalars(select(Block.blocker_id).where(Block.blocked_id == user_id)).all()
    )
    return out


def user_brief(
    session: Session,
    user_id: str | None,
    settings: Settings | None = None,
    now: datetime | None = None,
) -> dict:
    """A person, reduced to a face and a name — never a number. Pass settings+now
    to include a signed avatar URL."""
    user = session.get(User, user_id) if user_id else None
    # Gone is gone: no id to resolve, or the account is deleted.
    if user is None or user.deleted_at is not None:
        return {"id": user_id, "display_name": DEPARTED, "avatar_url": None}
    # Here, just nameless. Still a face, still in the circle.
    return {
        "id": user.id,
        "display_name": user.display_name or UNNAMED,
        "avatar_url": avatar_url(settings, user.avatar_key, now),
    }


def note_payload(session: Session, settings: Settings, now: datetime, note: CircleNote) -> dict:
    """One sticky note on the board: its words and whose they are. Nothing
    else: no replies, no reactions, no count of anything."""
    return {
        "id": note.id,
        "text": note.body,
        "author": user_brief(session, note.author_id, settings, now),
        "set_at": iso(note.created_at),
        "updated_at": iso(note.updated_at),
    }


def circle_notes(
    session: Session, settings: Settings, now: datetime, circle_id: str, viewer_id: str
) -> list[dict]:
    """The circle's board today (build 27): every note still up, newest
    first, without anyone a block stands between. A note stops showing at
    the end of its author's local day, whether or not the sweep has been by
    to delete it yet."""
    hidden = blocked_ids(session, viewer_id)
    notes = session.scalars(
        select(CircleNote)
        .where(CircleNote.circle_id == circle_id, CircleNote.expires_at > now)
        .order_by(CircleNote.created_at.desc(), CircleNote.id.desc())
    ).all()
    return [note_payload(session, settings, now, n) for n in notes if n.author_id not in hidden]


def weekly_mosaic(session: Session, settings: Settings, now: datetime, circle, viewer_id: str) -> dict | None:
    """The week's photos as one ephemeral artifact (Part 2). Appears only on the
    circle creator's local Sunday and Monday; None otherwise. View-only — no
    holds, likes, comments, or counts. Empty week → None (no guilt message)."""
    creator = session.get(User, circle.created_by)
    tz = ZoneInfo(creator.tz_last_seen or "UTC") if creator else ZoneInfo("UTC")
    local = now.astimezone(tz)
    weekday = local.weekday()  # Mon=0 .. Sun=6
    if weekday == 6:        # Sunday: the week ending today
        week_end = local.date()
    elif weekday == 0:      # Monday: the week that ended yesterday
        week_end = local.date() - timedelta(days=1)
    else:
        return None
    week_start = week_end - timedelta(days=6)  # the Monday

    hidden = blocked_ids(session, viewer_id)
    photos = session.scalars(
        select(Photo)
        .where(
            Photo.circle_id == circle.id,
            Photo.local_date >= week_start,
            Photo.local_date <= week_end,
            Photo.deleted_at.is_(None),
            Photo.state != physics.PURGED,
            Photo.thumb_key.is_not(None),
        )
        .order_by(Photo.taken_at)
    ).all()
    tiles = [
        {
            "thumb": read_url(settings, p.thumb_key, now),
            # A larger derivative for the swipeable carousel, plus the caption —
            # the mosaic is still view-only, this is just presentation detail.
            "image": read_url(settings, p.deriv_key, now) if p.deriv_key else None,
            # Build 84: a tile is a person's day, so it carries every photo
            # of the entry, in order (the first is `thumb`/`image` again).
            # The list is the photos; nothing says how many.
            "images": entry_images(session, settings, now, p) if p.deriv_key else None,
            "caption": p.caption,
            "owner": user_brief(session, p.owner_id, settings, now),
        }
        for p in photos
        if p.owner_id not in hidden
    ]
    if not tiles:
        return None
    return {"week_start": week_start.isoformat(), "week_end": week_end.isoformat(), "tiles": tiles}


def comment_payload(
    session: Session, comment: Comment, settings: Settings | None = None, now: datetime | None = None
) -> dict:
    return {
        "id": comment.id,
        "author": user_brief(session, comment.author_id, settings, now),
        "body": comment.body,
        "created_at": iso(comment.created_at),
    }


def visible_comments(
    session: Session,
    photo_id: str,
    viewer_id: str,
    settings: Settings | None = None,
    now: datetime | None = None,
    hidden: set[str] | None = None,
) -> list[dict]:
    if hidden is None:
        hidden = blocked_ids(session, viewer_id)
    comments = session.scalars(
        select(Comment)
        .where(Comment.photo_id == photo_id, Comment.deleted_at.is_(None))
        .order_by(Comment.created_at)  # flat, chronological (§8.3)
    ).all()
    return [comment_payload(session, c, settings, now) for c in comments if c.author_id not in hidden]


def tagged_faces(
    session: Session,
    photo_id: str,
    viewer_id: str,
    settings: Settings | None,
    now: datetime | None,
    hidden: set[str] | None = None,
) -> list[dict]:
    """'Who was there' faces (Part 3) — a memory detail. Blocked pairs are
    hidden, like everything else."""
    if hidden is None:
        hidden = blocked_ids(session, viewer_id)
    rows = session.scalars(
        select(PhotoTag).where(PhotoTag.photo_id == photo_id).order_by(PhotoTag.created_at)
    ).all()
    return [
        user_brief(session, t.tagged_user_id, settings, now)
        for t in rows
        if t.tagged_user_id not in hidden
    ]


def photo_payload(
    session: Session,
    settings: Settings,
    now: datetime,
    photo: Photo,
    viewer: User,
    hidden: set[str] | None = None,
) -> dict:
    """A photo as the viewer sees it. `hidden` is the viewer's blocked
    pairs (`blocked_ids`); a page of photos passes it in so it's read once
    for the page, not twice for every photo on it."""
    if hidden is None:
        hidden = blocked_ids(session, viewer.id)
    urls = None
    if photo.deriv_key and photo.thumb_key:
        urls = {
            "image": read_url(settings, photo.deriv_key, now),
            "thumb": read_url(settings, photo.thumb_key, now),
        }
    my_anchor = session.get(Anchor, (photo.id, viewer.id))
    my_like = session.get(Like, (photo.id, viewer.id))
    return {
        "id": photo.id,
        "owner": user_brief(session, photo.owner_id, settings, now),
        "taken_at": iso(photo.taken_at),
        "caption": photo.caption,
        # A typed place label, part of the memory like the caption. Never
        # coordinates, never a map link (§9: EXIF GPS is stripped at ingest).
        "location": photo.location,
        # Which capture filter, by name, or None. Display only: the look is
        # baked into the image itself.
        "filter": photo.filter,
        "state": photo.state,
        "decay_progress": physics.decay_progress(photo.taken_at, now),
        # §13: clients interpolate the fade between syncs from this deadline.
        "state_deadline": iso(photo.state_deadline),
        # The entry's first photo, in the shape every build has read since
        # the start (build 81 keeps it so builds back to 17 still work).
        "urls": urls,
        # Build 81: the day's entry is up to three photos, in order, the
        # first being `urls` again (its id is the entry's). Never a count of
        # anything: the list is the photos, nothing says how many.
        "images": entry_images(session, settings, now, photo) if urls else None,
        "editable_today": editable_today(session, photo, viewer, now),
        "comments": visible_comments(session, photo.id, viewer.id, settings, now, hidden),
        "anchored_by_me": my_anchor is not None,
        "my_anchor_note": my_anchor.note if my_anchor else None,
        # The caller's own like state only — never a count, never who else.
        "liked_by_me": my_like is not None,
        # 'Who was there' (Part 3): part of the artifact, not a mention.
        "tagged": tagged_faces(session, photo.id, viewer.id, settings, now, hidden),
        "retake_on_delete": retake_on_delete(session, photo, viewer, now),
        # Yours only (build 26): whether you've written a journal entry on
        # it, for the small book on your print. Never the words, which only
        # their own request fetches, and None on anyone else's photo.
        "has_journal": journal_body(session, photo, viewer) is not None if photo.owner_id == viewer.id else None,
        # No mark on a day (build 52) rides on a photo, the owner's own
        # included (build 65): a photo goes to a circle, and the mark is in
        # `day_moods` alone, read by `GET /moods`.
    }


def entry_extras(session: Session, photo_id: str) -> list[PhotoImage]:
    """The entry's further photos (build 81), in their order."""
    return list(
        session.scalars(
            select(PhotoImage).where(PhotoImage.photo_id == photo_id).order_by(PhotoImage.position)
        ).all()
    )


def entry_images(session: Session, settings: Settings, now: datetime, photo: Photo) -> list[dict]:
    """Every photo in the day's entry, first the entry's own, then the
    further ones; each a signed image and thumb with an id to remove it by."""
    out = [{
        "id": photo.id,
        "image": read_url(settings, photo.deriv_key, now),
        "thumb": read_url(settings, photo.thumb_key, now),
    }]
    for extra in entry_extras(session, photo.id):
        if extra.deriv_key and extra.thumb_key:
            out.append({
                "id": extra.id,
                "image": read_url(settings, extra.deriv_key, now),
                "thumb": read_url(settings, extra.thumb_key, now),
            })
    return out


def editable_today(session: Session, photo: Photo, viewer: User, now: datetime) -> bool | None:
    """For the owner only (build 81): whether the entry is still their
    today's, so a photo may be added to it or taken out. The day is the one
    their phone last told us (`tz_last_seen`), falling back to the zone it
    was taken in. None for everyone else."""
    if photo.owner_id is None or photo.owner_id != viewer.id:
        return None
    if photo.deleted_at is not None or not photo.deriv_key:
        return False
    tz = viewer.tz_last_seen or photo.taken_tz
    try:
        return photo.local_date == physics.local_capture_date(now, tz)
    except Exception:
        return photo.local_date == physics.local_capture_date(now, photo.taken_tz)


def journal_body(session: Session, photo: Photo, viewer: User) -> str | None:
    """The owner's private journal entry on their own photo, for the owner
    alone (build 26). None for anyone else, whatever is written."""
    if photo.owner_id is None or photo.owner_id != viewer.id:
        return None
    return session.scalar(select(JournalEntry.body).where(JournalEntry.photo_id == photo.id))


def retake_on_delete(session: Session, photo: Photo, viewer: User, now: datetime) -> bool | None:
    """For the owner only (build 18): whether deleting this photo gives them
    the day back, so the delete can say so before it happens. True only for
    today's photo while the day's one redo is unspent (8.4), counted the way
    `delete_photo` counts it. None for everyone else."""
    if photo.owner_id is None or photo.owner_id != viewer.id:
        return None
    if photo.local_date != physics.local_capture_date(now, photo.taken_tz):
        return False
    used = session.scalar(
        select(func.count())
        .select_from(Photo)
        .where(
            Photo.owner_hash == owner_hash_for(viewer.id),
            Photo.circle_id == photo.circle_id,
            Photo.local_date == photo.local_date,
        )
    ) or 0
    return used < physics.REDOS_PER_DAY


def circle_name(session: Session, circle_id: str | None) -> str | None:
    circle = session.get(Circle, circle_id) if circle_id else None
    return circle.name if circle else None


def memory_payload(
    session: Session,
    settings: Settings,
    now: datetime,
    photo: Photo,
    anchor: Anchor,
    viewer: User,
) -> dict:
    """A held memory. Held gathers every circle a person is in (build 17),
    so each memory says which circle it's from, by name."""
    circle = circle_name(session, photo.circle_id)
    if photo.state == physics.PURGED:
        # §8.2 deletion override: an honest tombstone plus the viewer's own
        # comment text only. The loss is acknowledged, not hidden.
        own_comments = session.scalars(
            select(Comment)
            .where(
                Comment.photo_id == photo.id,
                Comment.author_id == viewer.id,
                Comment.deleted_at.is_(None),
            )
            .order_by(Comment.created_at)
        ).all()
        return {
            "tombstone": True,
            "photo_id": photo.id,
            "date": photo.local_date.isoformat(),
            "note": anchor.note,
            "anchored_at": iso(anchor.created_at),
            "comments": [comment_payload(session, c) for c in own_comments],
            "circle_name": circle,
        }
    payload = photo_payload(session, settings, now, photo, viewer)
    payload.update(
        {
            "tombstone": False,
            "note": anchor.note,
            "anchored_at": iso(anchor.created_at),
            "circle_name": circle,
            # Your own held photo carries the entry you wrote on it, below it
            # in the album (build 26). Held is your own archive, not the
            # feed, and nobody else's memory of your photo ever has it.
            "journal": journal_body(session, photo, viewer),
        }
    )
    return payload
