from __future__ import annotations

import io
import json
import re
import zipfile
from datetime import datetime

from fastapi import APIRouter, Depends, File, HTTPException, Query, Response, UploadFile
from pydantic import BaseModel, Field
from sqlalchemy import delete, func, or_, select, update
from sqlalchemy.dialects.sqlite import insert as sqlite_insert
from sqlalchemy.orm import Session

from .. import journal as journal_rules, notifications, physics, questions, sharing, wordfilter
from ..decay import TOMBSTONE, delete_comments, enqueue_purge, owner_hash_for, scrub
from ..deps import event, get_clock, get_current_user, get_db, get_settings, get_storage, refuse_objectionable
from ..images import BadImage, Busy, process_avatar
from ..ratelimit import per_person
from ..text import clean
from ..milestones import milestone_payload, surface_due
from ..models import (
    Anchor, Block, CircleLetter, CircleNote, CirclePrompt, Comment, DayAnswer, DayMood, DayNudge, DayQuestion, JournalEntry, Like, Membership, Milestone,
    NotificationLog, PersonLetter, Photo, PhotoTag, PromptResponse, PushToken, Report, Rest,
    JournalPage, PagePhoto, ReturnedLog, User, WeeklyReflection, new_id,
)
from ..storage import delete_after_commit
from ..serialize import avatar_url, blocked_ids, circle_name, entry_extras, iso, journal_body, memory_payload, user_brief
from .journal import delete_answers

router = APIRouter(tags=["me"])


# Usernames: 3-30 chars of lowercase letters, digits, "." and "_" only, and
# never starting with a digit. No hyphens; nothing else.
USERNAME_RE = re.compile(r"^(?![0-9])[a-z0-9._]{3,30}$")


class SettingsPatch(BaseModel):
    last_light_notice_enabled: bool | None = None
    digest_enabled: bool | None = None
    circle_posts_enabled: bool | None = None
    # Build 39: the two reminders, and the hour of the day each is set for.
    note_reminder_enabled: bool | None = None
    note_reminder_hour: int | None = None
    photo_reminder_enabled: bool | None = None
    photo_reminder_hour: int | None = None
    # Build 57: a page landing in a shared journal you read (§10 N7).
    journal_posts_enabled: bool | None = None
    # Build 85: "still waiting on you" from someone in a circle.
    question_nudges_enabled: bool | None = None


def _notice_settings(user: User) -> dict:
    return {
        "last_light_notice_enabled": user.last_light_notice_enabled,
        "digest_enabled": user.digest_enabled,
        "circle_posts_enabled": user.circle_posts_enabled,
        "note_reminder_enabled": user.note_reminder_enabled,
        "note_reminder_hour": user.note_reminder_hour,
        "photo_reminder_enabled": user.photo_reminder_enabled,
        "photo_reminder_hour": user.photo_reminder_hour,
        # The field keeps its build 57 name for the phones that send it.
        "journal_posts_enabled": user.written_to_you_on,
        # Build 85: on until turned off, like Written to You.
        "question_nudges_enabled": user.question_nudges_on,
    }


# An APNs device token: hex, 32 bytes today. Room for Apple to lengthen it.
PUSH_TOKEN_RE = re.compile(r"^[0-9a-f]{64,200}$")


class PushTokenBody(BaseModel):
    token: str = Field(max_length=300)
    environment: str = Field(default="production", max_length=16)


class ProfilePatch(BaseModel):
    display_name: str | None = Field(default=None, min_length=1, max_length=80)
    username: str | None = Field(default=None, max_length=64)
    # A real bio: multi-line free text, room to write about yourself.
    bio: str | None = Field(default=None, max_length=1000)


def _profile_payload(user: User) -> dict:
    # Identity only — no counts of any kind exist on a profile.
    return {
        "id": user.id,
        "display_name": user.display_name,
        "username": user.username,
        "bio": user.bio,
    }


@router.get("/me")
def me(
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
):
    now = clock.now()
    return _profile_payload(user) | {
        "avatar_url": avatar_url(settings, user.avatar_key, now),
        # join date for "About your account" — nothing else lives there.
        "created_at": iso(user.created_at),
        "moments_shared": moments_shared(db, user.id),
    } | _notice_settings(user)


def moments_shared(db: Session, user_id: str) -> int:
    """How many moments this person has shared, ever (build 19): faded and
    purged ones too, not the ones they deleted. Theirs alone, for the quiet
    line on their own You tab. It is only ever on `/me`: never on a member
    profile, a photo or any surface someone else sees, so it can't become a
    score. A purged photo keeps its owner only as a hash (decay §13), and so
    does a released redo, which `deleted_at` leaves out."""
    return db.scalar(
        select(func.count())
        .select_from(Photo)
        .where(
            (Photo.owner_id == user_id) | (Photo.owner_hash == owner_hash_for(user_id)),
            Photo.deleted_at.is_(None),
        )
    ) or 0


@router.post("/me/avatar", dependencies=[per_person("avatar")])
def upload_avatar(
    file: UploadFile = File(...),
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
    storage=Depends(get_storage),
):
    """Avatar is identity, not content: a soft square, never decays, EXIF
    dropped entirely. The client crops; the server guarantees the square."""
    data = file.file.read(settings.max_upload_bytes + 1)
    if len(data) > settings.max_upload_bytes:
        raise HTTPException(413, {"code": "too_large"})
    try:
        jpeg = process_avatar(data)
    except BadImage:
        raise HTTPException(400, {"code": "bad_image"})
    except Busy:
        raise HTTPException(503, {"code": "busy"})
    # A new name each time (build 79), so the phone can keep a face by its
    # name and never show an old one: a changed face is a new path. The old
    # file goes once this commits.
    old = user.avatar_key
    key = f"avatars/{user.id}-{new_id()}.jpg"
    storage.put(key, jpeg)
    user.avatar_key = key
    if old and old != key:
        delete_after_commit(db, storage, old)
    return {"avatar_url": avatar_url(settings, key, clock.now())}


@router.patch("/me/profile")
def patch_profile(
    body: ProfilePatch,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
):
    if body.display_name is not None:
        name = clean(body.display_name)
        if not name:
            raise HTTPException(400, {"code": "bad_display_name"})
        refuse_objectionable(name)
        user.display_name = name
    if body.username is not None:
        username = clean(body.username).lower()
        if not USERNAME_RE.match(username):
            raise HTTPException(400, {"code": "bad_username"})
        refuse_objectionable(username)
        taken = db.scalars(
            select(User).where(User.username == username, User.id != user.id)
        ).first()
        if taken is not None:
            raise HTTPException(409, {"code": "username_taken"})
        user.username = username
    if body.bio is not None:
        bio = clean(body.bio, multiline=True)  # newlines kept
        refuse_objectionable(bio)
        user.bio = bio
    return _profile_payload(user)


@router.get("/me/username_check")
def username_check(
    u: str = Query(max_length=64),
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
):
    """Real-time availability for the edit-profile sheet. Mirrors the PATCH
    validation exactly (same regex, same taken-check) so the answer here is
    the answer there. Your own current username reads as available."""
    candidate = clean(u).lower()
    if not USERNAME_RE.match(candidate) or wordfilter.is_objectionable(candidate):
        return {"valid": False, "available": False}
    taken = db.scalars(
        select(User).where(User.username == candidate, User.id != user.id)
    ).first()
    return {"valid": True, "available": taken is None}


@router.patch("/me/settings")
def patch_settings(
    body: SettingsPatch,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
):
    if body.last_light_notice_enabled is not None:
        user.last_light_notice_enabled = body.last_light_notice_enabled
    if body.digest_enabled is not None:
        user.digest_enabled = body.digest_enabled
    if body.circle_posts_enabled is not None:
        user.circle_posts_enabled = body.circle_posts_enabled
    # A reminder's hour is one of the four on offer, nothing in between.
    for hour in (body.note_reminder_hour, body.photo_reminder_hour):
        if hour is not None and hour not in notifications.REMINDER_HOURS:
            raise HTTPException(400, {"code": "bad_reminder_hour"})
    if body.note_reminder_enabled is not None:
        user.note_reminder_enabled = body.note_reminder_enabled
    if body.note_reminder_hour is not None:
        user.note_reminder_hour = body.note_reminder_hour
    if body.photo_reminder_enabled is not None:
        user.photo_reminder_enabled = body.photo_reminder_enabled
    if body.photo_reminder_hour is not None:
        user.photo_reminder_hour = body.photo_reminder_hour
    if body.journal_posts_enabled is not None:
        user.written_to_you = body.journal_posts_enabled
    if body.question_nudges_enabled is not None:
        user.question_nudges = body.question_nudges_enabled
    return _notice_settings(user)


def _push_token(body: PushTokenBody) -> str:
    token = body.token.strip().lower()
    if not PUSH_TOKEN_RE.match(token) or body.environment not in ("production", "sandbox"):
        raise HTTPException(400, {"code": "bad_push_token"})
    return token


@router.post("/me/push-token", status_code=204)
def register_push_token(
    body: PushTokenBody,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
):
    """This phone can be reached, for whichever notices this person has turned
    on. A token belongs to one account at a time: when someone else signs in
    on the phone, it becomes theirs, so a notice never reaches a phone its
    owner has signed out of."""
    token = _push_token(body)
    now = clock.now()
    # One statement: two launches registering the same token at once can't
    # collide.
    db.execute(
        sqlite_insert(PushToken)
        .values(token=token, user_id=user.id, environment=body.environment, updated_at=now)
        .on_conflict_do_update(
            index_elements=["token"],
            set_={"user_id": user.id, "environment": body.environment, "updated_at": now},
        )
    )


@router.delete("/me/push-token", status_code=204)
def remove_push_token(
    body: PushTokenBody,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
):
    """Signing out on a phone: nothing more reaches it for this account."""
    row = db.get(PushToken, _push_token(body))
    if row is not None and row.user_id == user.id:
        db.delete(row)


@router.get("/me/anchored")
def my_memories(
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
):
    """Memory threads, grouped per friend (§12). Browsing the archive counts
    as viewing for the near-forgotten heuristic."""
    now = clock.now()
    rows = db.execute(
        select(Anchor, Photo)
        .join(Photo, Photo.id == Anchor.photo_id)
        .where(Anchor.user_id == user.id)
        .order_by(Photo.taken_at)
    ).all()
    # A block hides content in both directions, and the archive is no
    # exception: while it stands, that person's photos are not shown back to
    # you. Nothing is deleted — unblocking restores the thread intact.
    hidden = blocked_ids(db, user.id)
    threads: dict[str | None, dict] = {}
    for anchor, photo in rows:
        if photo.owner_id is not None and photo.owner_id in hidden:
            continue
        anchor.last_viewed_at = now
        key = photo.owner_id or f"tombstone:{photo.owner_hash}"
        if key not in threads:
            # With a signed link to their face: the album heads each friend's
            # page with it (it was left unsigned, so Held only ever showed
            # initials).
            threads[key] = {"friend": user_brief(db, photo.owner_id, settings, now), "memories": []}
        threads[key]["memories"].append(
            memory_payload(db, settings, now, photo, anchor, user)
        )
    return {"threads": list(threads.values())}


@router.get("/me/moods")
def my_moods(
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
):
    """The marks you've left on your days (build 52), oldest first: one of
    five each, for you alone. They don't fade with the photos they were
    set on."""
    rows = db.scalars(select(DayMood).where(DayMood.user_id == user.id).order_by(DayMood.day)).all()
    return {"moods": [{"day": row.day.isoformat(), "score": row.score} for row in rows]}


@router.get("/me/milestones")
def my_milestones(
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    settings=Depends(get_settings),
):
    """Private milestones (Part 4). Surfaces at most one new one per week on
    fetch, then returns all undismissed ones. No counts framed as scores."""
    surface_due(db, clock, user)
    now = clock.now()
    rows = db.scalars(
        select(Milestone)
        .where(Milestone.user_id == user.id, Milestone.dismissed.is_(False))
        .order_by(Milestone.created_at.desc())
    ).all()
    return {"milestones": [milestone_payload(db, settings, now, user, m) for m in rows]}


@router.delete("/me/milestones/{milestone_id}", status_code=204)
def dismiss_milestone(
    milestone_id: int,
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
):
    """Dismissed milestones don't reappear (Part 4)."""
    m = db.get(Milestone, milestone_id)
    if m is not None and m.user_id == user.id:
        m.dismissed = True



def _page_photo_files(db: Session, storage, zf, page: JournalPage, at: dict | None = None) -> list[str]:
    """A page's photos written into an export, and their names there."""
    names = []
    for p in db.scalars(select(PagePhoto).where(PagePhoto.page_id == page.id).order_by(PagePhoto.place)).all():
        if storage.exists(p.blob_key):
            name = f"journal/{page.day.isoformat()}-{page.id[:8]}-{p.place + 1}.jpg"
            zf.writestr(name, storage.get(p.blob_key))
            names.append(name)
            if at is not None:
                at[name] = p.at
    return names

@router.get("/me/export")
def export_memories(
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    storage=Depends(get_storage),
):
    """Bundle the user's Held photos + captions into a zip (§15 data export).
    Held only — there is no 'all my posts' archive. Tombstones appear in the
    manifest as an honest note, with no image. With them, what the person
    wrote down for themselves (build 26): journal entries on their own held
    photos, their reflections, and their answers to their circles' questions."""
    now = clock.now()
    rows = db.execute(
        select(Anchor, Photo)
        .join(Photo, Photo.id == Anchor.photo_id)
        .where(Anchor.user_id == user.id)
        .order_by(Photo.taken_at)
    ).all()

    manifest = {
        "exported_at": iso(now),
        "display_name": user.display_name,
        "held": [],
    }
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as zf:
        for i, (anchor, photo) in enumerate(rows, start=1):
            entry = {
                "date": photo.local_date.isoformat(),
                "caption": photo.caption,
                "location": photo.location,
                "filter": photo.filter,
                "note": anchor.note,
                "from": user_brief(db, photo.owner_id)["display_name"],
            }
            # Your own held photo: the journal entry you wrote on it.
            journal = journal_body(db, photo, user)
            if journal is not None:
                entry["journal"] = journal
            if photo.state != physics.PURGED and photo.deriv_key and storage.exists(photo.deriv_key):
                name = f"held/{i:03d}_{photo.local_date.isoformat()}.jpg"
                zf.writestr(name, storage.get(photo.deriv_key))
                entry["image"] = name
                # The day's further photos (build 81), beside the first.
                more = []
                for n, extra in enumerate(entry_extras(db, photo.id), start=2):
                    if extra.deriv_key and storage.exists(extra.deriv_key):
                        extra_name = f"held/{i:03d}_{photo.local_date.isoformat()}_{n}.jpg"
                        zf.writestr(extra_name, storage.get(extra.deriv_key))
                        more.append(extra_name)
                if more:
                    entry["more_images"] = more
            else:
                entry["image"] = None
                entry["tombstone"] = True
            manifest["held"].append(entry)
        # Build 26: your reflections, every week of them, and your answers
        # to your circles' questions. Nobody else's answers: those are theirs.
        manifest["reflections"] = [
            {"week_start": r.week_start.isoformat(), "reflection": r.body}
            for r in db.scalars(
                select(WeeklyReflection)
                .where(WeeklyReflection.owner_id == user.id)
                .order_by(WeeklyReflection.week_start)
            ).all()
        ]
        # Build 45: the journal's own pages, a day each, and what it's called.
        manifest["journal_title"] = user.journal_title
        manifest["journal_note"] = (
            "In journal, a page's marks and each photo's photo_at are Unicode code point offsets into that page's text."
        )
        # Build 76: the photo you chose for its cover, if you chose one.
        manifest["journal_cover"] = None
        if user.journal_cover_key and storage.exists(user.journal_cover_key):
            zf.writestr("journal-cover.jpg", storage.get(user.journal_cover_key))
            manifest["journal_cover"] = "journal-cover.jpg"
        manifest["journal"] = [
            # (`inks`, build 50: a page in more than one ink, each ink and
            # how many characters of the page are in it.)
            {"day": page.day.isoformat(), "ink": journal_rules.ink_out(page.ink), "page": page.body}
            | ({"inks": [[journal_rules.ink_out(i), n] for i, n in json.loads(page.inks)]} if page.inks else {})
            # (`marks`, build 91: [kind, start, end] for a heading line "h", bold
            # "b" or highlight "hl"; offsets are Unicode code points into `page`.
            # Build 96: a line's mark "dot", "ring" or "dash".)
            | ({"marks": json.loads(page.marks)} if page.marks else {})
            # (`photos`, build 87: the photos you put on the page, as files
            # in the archive.)
            | ({"photos": photos} if (photos := _page_photo_files(db, storage, zf, page, at := {})) else {})
            # (`photo_at`, build 91: where each photo sits in `page`, a code
            # point offset, or null for one at the top.)
            | ({"photo_at": at} if photos else {})
            # (`shared_with`, build 51: the circle whose shared journal the
            # page is in; `shared_with_person`, build 52, the one person it
            # was shared with instead.)
            | (
                ({"shared_with_person": user_brief(db, page.recipient_id)["display_name"]} if page.recipient_id
                 else {"shared_with": circle_name(db, page.circle_id)})
                if page.shared else {}
            )
            for page in db.scalars(
                select(JournalPage).where(JournalPage.owner_id == user.id).order_by(JournalPage.day)
            ).all()
        ]
        # Build 52: the marks you left on your days.
        manifest["moods"] = [
            {"day": row.day.isoformat(), "score": row.score}
            for row in db.scalars(select(DayMood).where(DayMood.user_id == user.id).order_by(DayMood.day)).all()
        ]
        manifest["answers"] = [
            {
                "week_start": prompt.week_start.isoformat(),
                "circle": circle_name(db, prompt.circle_id),
                "question": prompt.prompt,
                "answer": row.body,
            }
            for row, prompt in db.execute(
                select(PromptResponse, CirclePrompt)
                .join(CirclePrompt, CirclePrompt.id == PromptResponse.prompt_id)
                .where(PromptResponse.user_id == user.id)
                .order_by(CirclePrompt.week_start)
            ).all()
        ]
        # Build 85: your answers to your circles' questions of the day. Only
        # yours: the others' were written for the circle, not for an export.
        manifest["day_answers"] = [
            {
                "day": question.day.isoformat(),
                "circle": circle_name(db, question.circle_id),
                "question": question.prompt,
                "answer": row.body,
            }
            for row, question in db.execute(
                select(DayAnswer, DayQuestion)
                .join(DayQuestion, DayQuestion.id == DayAnswer.question_id)
                .where(DayAnswer.user_id == user.id)
                .order_by(DayQuestion.day)
            ).all()
        ]
        # Build 42: the letters you've written to your circles that are
        # still there (this month's, and one opened in the last week).
        # Only yours: the rest are nobody's to name.
        manifest["letters"] = [
            {"month": f"{row.month:%Y-%m}", "circle": circle_name(db, row.circle_id), "letter": row.body}
            for row in db.scalars(
                select(CircleLetter).where(CircleLetter.author_id == user.id).order_by(CircleLetter.month)
            ).all()
        ]
        zf.writestr("memories.json", json.dumps(manifest, indent=2))

    return Response(
        content=buf.getvalue(),
        media_type="application/zip",
        headers={"Content-Disposition": 'attachment; filename="stanley-memories.zip"'},
    )


@router.delete("/me", status_code=204)
def delete_account(
    db: Session = Depends(get_db, scope="function"),
    user: User = Depends(get_current_user),
    clock=Depends(get_clock),
    storage=Depends(get_storage),
):
    """§15: account deletion cascades, including anchored copies of my photos
    (tombstones excepted). My own gestures on others' content are withdrawn."""
    now = clock.now()
    event("account_deleted", user=user.id)

    for photo in db.scalars(select(Photo).where(Photo.owner_id == user.id)).all():
        if photo.state != physics.PURGED:
            scrub(db, storage, photo, now, owner_requested=True)

    for anchor in db.scalars(select(Anchor).where(Anchor.user_id == user.id)).all():
        photo = db.get(Photo, anchor.photo_id)
        db.delete(anchor)
        db.flush()
        if photo is not None and photo.state == physics.EXPIRED:
            remaining = db.scalar(
                select(func.count()).select_from(Anchor).where(Anchor.photo_id == photo.id)
            )
            if remaining == 0:
                enqueue_purge(db, photo, now + TOMBSTONE)

    delete_comments(db, db.scalars(select(Comment).where(Comment.author_id == user.id)).all())
    # Likes the user gave on others' photos are withdrawn — their face must not
    # linger on anyone's owner-view once they're gone (it's ephemeral anyway).
    db.execute(delete(Like).where(Like.user_id == user.id))
    # Their 'who was there' tags on others' photos go too, and their milestones.
    db.execute(delete(PhotoTag).where(PhotoTag.tagged_user_id == user.id))
    db.execute(delete(Milestone).where(Milestone.user_id == user.id))
    for rest in db.scalars(select(Rest).where(Rest.user_id == user.id)).all():
        db.delete(rest)
    for block in db.scalars(
        select(Block).where((Block.blocker_id == user.id) | (Block.blocked_id == user.id))
    ).all():
        db.delete(block)
    for membership in db.scalars(
        select(Membership).where(Membership.user_id == user.id)
    ).all():
        db.delete(membership)
    # Nothing reaches their phones again.
    db.execute(delete(PushToken).where(PushToken.user_id == user.id))
    # The note they left, what Stanley sent them and what it handed back.
    db.execute(delete(CircleNote).where(CircleNote.author_id == user.id))
    db.execute(delete(NotificationLog).where(NotificationLog.user_id == user.id))
    db.execute(delete(ReturnedLog).where(ReturnedLog.user_id == user.id))
    # What they wrote down (build 26): their reflections, their answers to
    # their circles' questions, and any journal entry their photos' scrub
    # above didn't already take.
    db.execute(delete(WeeklyReflection).where(WeeklyReflection.owner_id == user.id))
    db.execute(delete(JournalEntry).where(JournalEntry.owner_id == user.id))
    # The pages of their journal (build 45), and what they called it; the
    # hearts on any they'd shared, and the hearts they left (build 51).
    sharing.forget_person(db, user.id)
    # The photos they put on their pages (build 87), files and all.
    for p in db.scalars(select(PagePhoto).where(PagePhoto.owner_id == user.id)).all():
        delete_after_commit(db, storage, p.blob_key)
        db.delete(p)
    db.flush()
    db.execute(delete(JournalPage).where(JournalPage.owner_id == user.id))
    user.journal_title = None
    # The marks they left on their days (build 52).
    db.execute(delete(DayMood).where(DayMood.user_id == user.id))
    delete_answers(db, db.scalars(select(PromptResponse).where(PromptResponse.user_id == user.id)).all())
    # Build 85: their answers to the questions of the day, gone from every
    # book they were in, and the nudges they sent or were sent.
    questions.delete_answers(db, db.scalars(select(DayAnswer).where(DayAnswer.user_id == user.id)).all())
    # Nudges to them go; nudges from them stay, but no longer name them (the
    # row is only the recipient's once-a-day guard, which must outlive the
    # sender's account or the recipient could hear twice that day).
    db.execute(delete(DayNudge).where(DayNudge.user_id == user.id))
    db.execute(update(DayNudge).where(DayNudge.sender_id == user.id).values(sender_id=DayNudge.user_id))
    # Their letters to their circles (build 42), sealed or opened. An opened
    # one going now may tell the circle whose it was; deleting an account
    # deletes what the person wrote, and that comes first.
    db.execute(delete(CircleLetter).where(CircleLetter.author_id == user.id))
    # Build 42: letters either way. A letter was written to a person, so
    # either ending takes it — the words were for them, not for anyone else
    # who might inherit a half of the thread. Reports about one detach
    # (set null), so an opened report can still be closed.
    letters_gone = db.scalars(
        select(PersonLetter).where(
            or_(PersonLetter.sender_id == user.id, PersonLetter.recipient_id == user.id)
        )
    ).all()
    for letter in letters_gone:
        db.execute(update(Report).where(Report.letter_id == letter.id).values(letter_id=None))
        db.delete(letter)

    # The files go once this commits (D3).
    delete_after_commit(db, storage, user.avatar_key)
    # Build 76: a cover photo chosen for the journal.
    delete_after_commit(db, storage, user.journal_cover_key)
    user.journal_cover_key = None
    # What's left is a bare row for tombstones and reports to point at:
    # nothing that says who it was (the Privacy Policy, build 18).
    user.display_name = None
    user.username = None
    user.bio = None
    user.apple_sub = None
    user.avatar_key = None
    user.tz_last_seen = None
    user.last_light_notice_enabled = False
    user.digest_enabled = False
    user.circle_posts_enabled = False
    user.note_reminder_enabled = False
    user.photo_reminder_enabled = False
    user.journal_posts_enabled = False
    user.written_to_you = False
    user.question_nudges = False
    user.deleted_at = now
