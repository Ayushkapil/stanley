from __future__ import annotations

import secrets
import uuid
from datetime import date, datetime

from sqlalchemy import Boolean, Date, false, ForeignKey, Index, Integer, JSON, String, Text, UniqueConstraint, text
from sqlalchemy.orm import Mapped, mapped_column

from .db import Base, UTCDateTime
from .physics import CIRCLE_CAP, LIVE


def new_id() -> str:
    return uuid.uuid4().hex


# No I/O/0/1 to avoid visual confusion when read aloud or hand-typed.
_INVITE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"


def new_invite_code() -> str:
    """Short human-friendly invite code in XXXX-XXXX format."""
    chars = [secrets.choice(_INVITE_CHARS) for _ in range(8)]
    return f"{''.join(chars[:4])}-{''.join(chars[4:])}"


class User(Base):
    __tablename__ = "users"
    __table_args__ = (Index("uq_users_username", "username", unique=True),)

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    apple_sub: Mapped[str | None] = mapped_column(String(255), unique=True, nullable=True)
    display_name: Mapped[str | None] = mapped_column(String(80), nullable=True)
    username: Mapped[str | None] = mapped_column(String(30), nullable=True)
    bio: Mapped[str | None] = mapped_column(Text, nullable=True)
    avatar_key: Mapped[str | None] = mapped_column(String(255), nullable=True)
    tz_last_seen: Mapped[str | None] = mapped_column(String(64), nullable=True)
    # What they call their journal (build 45), written on its cover. Null is
    # the app's own "My Journal". Theirs alone: only `/me/journal` carries it.
    journal_title: Mapped[str | None] = mapped_column(String(60), nullable=True)
    # A photo they chose for their journal's cover from their phone's
    # library (build 76), stored as its own blob: null is the automatic
    # cover (their own newest keep). Theirs alone, like the title; a chosen
    # photo is never overridden by the automatic one.
    journal_cover_key: Mapped[str | None] = mapped_column(String(255), nullable=True)
    # §10 N2: the last-light notice is off by default, offerable in settings.
    last_light_notice_enabled: Mapped[bool] = mapped_column(Boolean, default=False)
    # §10 N1: the evening digest, off by default too (build 18). Before it was
    # pushed it was only logged, for everyone; now that it reaches a phone it
    # is asked for, like the last-light notice.
    digest_enabled: Mapped[bool] = mapped_column(Boolean, default=False)
    # §10 N5 (build 37, a product decision): a notice each time someone in
    # one of your circles shares a moment. Off by default, like the others.
    # Off in the database too, as the column added to older ones is, so a
    # row written without it is off rather than refused.
    circle_posts_enabled: Mapped[bool] = mapped_column(Boolean, default=False, server_default=false())
    # §10 N6 (build 39, a product decision): two reminders a person may set
    # for themselves, each at an hour of their own day they choose. Off by
    # default, in the database too.
    note_reminder_enabled: Mapped[bool] = mapped_column(Boolean, default=False, server_default=false())
    note_reminder_hour: Mapped[int] = mapped_column(Integer, default=9, server_default=text("9"))
    photo_reminder_enabled: Mapped[bool] = mapped_column(Boolean, default=False, server_default=false())
    photo_reminder_hour: Mapped[int] = mapped_column(Integer, default=18, server_default=text("18"))
    # Build 57's switch for the shared-journal notice, off for everyone. Not
    # read since build 60: it can't tell "never chosen" from "turned off",
    # and Written to You is on until chosen otherwise (`written_to_you`).
    journal_posts_enabled: Mapped[bool] = mapped_column(Boolean, default=False, server_default=false())
    # §10 N7, Written to You (build 60, a product decision): null is never
    # chosen, which is on; true or false is the person's own choice. A new
    # column so that everyone already here starts at the default, once.
    written_to_you: Mapped[bool | None] = mapped_column(Boolean, nullable=True, default=None)

    # §10 N8, the day's question's nudge (build 85, a product decision): on
    # until turned off, like Written to You; null is never chosen.
    question_nudges: Mapped[bool | None] = mapped_column(Boolean, nullable=True, default=None)

    @property
    def written_to_you_on(self) -> bool:
        return self.written_to_you is not False

    @property
    def question_nudges_on(self) -> bool:
        return self.question_nudges is not False
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)
    deleted_at: Mapped[datetime | None] = mapped_column(UTCDateTime, nullable=True)


class Circle(Base):
    __tablename__ = "circles"

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    name: Mapped[str] = mapped_column(String(80))
    created_by: Mapped[str] = mapped_column(ForeignKey("users.id"))
    cap: Mapped[int] = mapped_column(Integer, default=CIRCLE_CAP)
    invite_token: Mapped[str] = mapped_column(String(9), unique=True, default=new_invite_code)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)
    # Build 35: something this one circle is counting toward, drawn under
    # Today's dateline (`CountdownRoute` in the app). A flag, not a feature:
    # null for every circle but the one it was set on, by hand, with
    # scripts/set_countdown.py. Nothing in the app or the API creates one.
    countdown: Mapped[dict | None] = mapped_column(JSON, nullable=True)


class Membership(Base):
    __tablename__ = "memberships"
    __table_args__ = (Index("ix_memberships_user", "user_id", "joined_at"),)

    circle_id: Mapped[str] = mapped_column(ForeignKey("circles.id"), primary_key=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"), primary_key=True)
    joined_at: Mapped[datetime] = mapped_column(UTCDateTime)
    role: Mapped[str] = mapped_column(String(16), default="member")
    # Build 57: this circle's shared journal sends this person no notices
    # (§10 N7), whatever their own switch says. Off by default.
    journal_muted: Mapped[bool] = mapped_column(Boolean, default=False, server_default=false())


class Photo(Base):
    __tablename__ = "photos"
    # The slot is per owner per circle per local calendar day, including
    # soft-deleted rows (no refunds, §8.4). Per circle since build 17, when a
    # person could be in more than one: each circle has its own day. NULL
    # owner_id rows (anonymized tombstones) don't collide. Older databases
    # had UNIQUE(owner_id, local_date); `ensure_schema` rebuilds the table.
    __table_args__ = (
        UniqueConstraint("owner_id", "circle_id", "local_date", name="uq_owner_circle_localdate"),
        Index("ix_photos_circle_state", "circle_id", "state"),  # feed query (M3)
        Index("ix_photos_state_deadline", "state", "state_deadline"),  # the decay sweep
        Index("ix_photos_owner_hash", "owner_hash", "circle_id", "local_date"),  # the day's redo
    )

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    owner_id: Mapped[str | None] = mapped_column(ForeignKey("users.id"), nullable=True)
    circle_id: Mapped[str] = mapped_column(ForeignKey("circles.id"))
    blob_key: Mapped[str | None] = mapped_column(String(255), nullable=True)
    deriv_key: Mapped[str | None] = mapped_column(String(255), nullable=True)
    thumb_key: Mapped[str | None] = mapped_column(String(255), nullable=True)
    taken_at: Mapped[datetime] = mapped_column(UTCDateTime)
    taken_tz: Mapped[str] = mapped_column(String(64))
    local_date: Mapped[date] = mapped_column(Date)
    caption: Mapped[str | None] = mapped_column(Text, nullable=True)
    # A human-written place label ("Dunn Meadow"), never coordinates. EXIF GPS
    # is stripped at ingest (§9); location is memory detail, not device data.
    location: Mapped[str | None] = mapped_column(String(120), nullable=True)
    # The name of the filter chosen at capture ("mono", "grain", "dusk",
    # "clean"), or None. A label only: the look is already baked into the
    # pixels the client uploaded, so nothing here ever re-renders the photo.
    filter: Mapped[str | None] = mapped_column(String(12), nullable=True)
    state: Mapped[str] = mapped_column(String(12), default=LIVE)
    state_deadline: Mapped[datetime | None] = mapped_column(UTCDateTime, nullable=True)
    last_light_notified_at: Mapped[datetime | None] = mapped_column(UTCDateTime, nullable=True)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)
    deleted_at: Mapped[datetime | None] = mapped_column(UTCDateTime, nullable=True)
    purge_after: Mapped[datetime | None] = mapped_column(UTCDateTime, nullable=True)
    # §13: after purge the row is reduced to an anonymous tombstone; the owner
    # survives only as a hash, for abuse audit.
    owner_hash: Mapped[str | None] = mapped_column(String(64), nullable=True)
    # Builds 52 to 64: a copy of the mark its owner left on their day.
    # Nothing writes or reads it since build 65 (the mark is `day_moods`'
    # alone), and `ensure_schema` cleared it.
    score: Mapped[int | None] = mapped_column(Integer, nullable=True)


class PhotoImage(Base):
    """A further photo in a day's entry (build 81). The entry is the `Photo`
    row: its own three keys are the entry's first photo, and everything that
    attaches to a photo (likes, holds, stories, decay, the day's slot)
    attaches to the entry, never to one of these. Up to two of these hang off
    an entry (`physics.PHOTOS_PER_ENTRY`), in `position` order after the
    first. Their blobs live under the entry's own prefix and go wherever the
    entry's go: kept while it's held, deleted when it's scrubbed."""

    __tablename__ = "photo_images"
    __table_args__ = (Index("ix_photo_images_photo", "photo_id", "position"),)

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    photo_id: Mapped[str] = mapped_column(ForeignKey("photos.id"))
    position: Mapped[int] = mapped_column(Integer)
    blob_key: Mapped[str | None] = mapped_column(String(255), nullable=True)
    deriv_key: Mapped[str | None] = mapped_column(String(255), nullable=True)
    thumb_key: Mapped[str | None] = mapped_column(String(255), nullable=True)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)


class Anchor(Base):
    """A durable per-person reference (§8.2). Not a state of the photo."""

    __tablename__ = "anchors"

    __table_args__ = (Index("ix_anchors_photo", "photo_id"), Index("ix_anchors_user", "user_id"))

    photo_id: Mapped[str] = mapped_column(ForeignKey("photos.id"), primary_key=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"), primary_key=True)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)
    note: Mapped[str | None] = mapped_column(Text, nullable=True)
    last_viewed_at: Mapped[datetime | None] = mapped_column(UTCDateTime, nullable=True)


class Like(Base):
    """The like — a heart in the UI, but on Stanley's physics, not Instagram's.

    A like decays WITH the photo: when the photo leaves Today (EXPIRED), every
    like row for it is deleted forever — never archived, never recountable.
    Owner-only visibility (the owner sees faces, never a number); nobody else
    sees likes at all. There is no count, anywhere — the heart is cosmetic.
    """

    __tablename__ = "likes"
    __table_args__ = (Index("ix_likes_photo", "photo_id"), Index("ix_likes_user", "user_id"))

    photo_id: Mapped[str] = mapped_column(ForeignKey("photos.id"), primary_key=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"), primary_key=True)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)


class CircleNote(Base):
    """A sticky note on the circle's board (Part 4; one each since build 27,
    when the board replaced the single shared line). Everyone in a circle can
    pin one a day, and only its author can change it or take it down. It
    clears at the end of the author's local day, and the sweep deletes it
    then (`decay.clear_notes`). Not a chat: no replies, no reactions, no
    threads, and nothing counts them — by construction there's nowhere to
    put any of that. One row per person per circle: writing again the same
    day edits it, and the next day's starts afresh once yesterday's is gone."""

    __tablename__ = "circle_notes"
    __table_args__ = (
        UniqueConstraint("circle_id", "author_id", name="uq_circle_note_author"),
        Index("ix_circle_notes_author", "author_id"),
        Index("ix_circle_notes_expiry", "expires_at"),
    )

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    circle_id: Mapped[str] = mapped_column(ForeignKey("circles.id"))
    author_id: Mapped[str] = mapped_column(ForeignKey("users.id"))
    body: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)
    updated_at: Mapped[datetime] = mapped_column(UTCDateTime)
    expires_at: Mapped[datetime] = mapped_column(UTCDateTime)


class PhotoTag(Base):
    """'Who was there' (Part 3): a memory detail, not a mention. No notification,
    not a profile link. Decays/held/purged with the photo it belongs to."""

    __tablename__ = "photo_tags"
    __table_args__ = (Index("ix_phototags_photo", "photo_id"), Index("ix_phototags_user", "tagged_user_id"))

    photo_id: Mapped[str] = mapped_column(ForeignKey("photos.id"), primary_key=True)
    tagged_user_id: Mapped[str] = mapped_column(ForeignKey("users.id"), primary_key=True)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)


class Milestone(Base):
    """Quiet, private reflections (Part 4). Surfaced at most one per week, shown
    once, dismissable. (kind, mkey) makes each milestone fire exactly once."""

    __tablename__ = "milestones"
    __table_args__ = (
        UniqueConstraint("user_id", "kind", "mkey", name="uq_milestone_once"),
        Index("ix_milestones_user", "user_id"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"))
    kind: Mapped[str] = mapped_column(String(24))
    mkey: Mapped[str] = mapped_column(String(64))
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)
    dismissed: Mapped[bool] = mapped_column(Boolean, default=False)


class Comment(Base):
    """Story additions (§8.3): flat, chronological, part of the artifact."""

    __tablename__ = "comments"
    __table_args__ = (Index("ix_comments_photo", "photo_id"), Index("ix_comments_author", "author_id"))

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    photo_id: Mapped[str] = mapped_column(ForeignKey("photos.id"))
    author_id: Mapped[str] = mapped_column(ForeignKey("users.id"))
    body: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)
    deleted_at: Mapped[datetime | None] = mapped_column(UTCDateTime, nullable=True)


class Rest(Base):
    """'Rest a memory' (§14): retired from resurfacing, kept in the archive."""

    __tablename__ = "rests"

    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"), primary_key=True)
    photo_id: Mapped[str] = mapped_column(ForeignKey("photos.id"), primary_key=True)
    rested_at: Mapped[datetime] = mapped_column(UTCDateTime)


class Report(Base):
    __tablename__ = "reports"
    __table_args__ = (
        Index("ix_reports_comment", "comment_id"),
        Index("ix_reports_photo", "photo_id"),
        Index("ix_reports_response", "response_id"),
        Index("ix_reports_letter", "letter_id"),
        Index("ix_reports_question_answer", "question_answer_id"),
    )

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    reporter_id: Mapped[str] = mapped_column(ForeignKey("users.id"))
    photo_id: Mapped[str | None] = mapped_column(ForeignKey("photos.id"), nullable=True)
    comment_id: Mapped[str | None] = mapped_column(ForeignKey("comments.id"), nullable=True)
    # An answer to the circle's question of the week (build 26), which the
    # whole circle reads once the answers open.
    response_id: Mapped[str | None] = mapped_column(ForeignKey("prompt_responses.id"), nullable=True)
    # A note on the circle's board (build 27). Not a foreign key: a note
    # clears at the end of its day, sooner than a report may be read, so the
    # report keeps a copy of its words in `reason` and names it here.
    note_id: Mapped[str | None] = mapped_column(String(32), nullable=True)
    # An anonymous letter to the circle (build 42). Not a foreign key either:
    # a letter is deleted a week after it opens, and its writer can delete it
    # sooner. The report keeps its words in `reason`, with who wrote it, which
    # is the one place besides the letter's own row that says so.
    circle_letter_id: Mapped[str | None] = mapped_column(String(32), nullable=True)
    # A sealed or opened letter (build 42). Only the recipient, and only once
    # it's open, can report one — a sealed letter has no words to object to
    # yet. A foreign key: a letter outlives the circle it was written in,
    # and the report follows the letter if it's deleted (set null, like
    # photo_id and response_id).
    letter_id: Mapped[str | None] = mapped_column(ForeignKey("person_letters.id"), nullable=True)
    # A page in a circle's shared journal (build 51). Not a foreign key: its
    # writer can take it back or tear it out at any time, so the report
    # keeps who wrote it and the start of its words in `reason`.
    page_id: Mapped[str | None] = mapped_column(String(32), nullable=True)
    # An answer to the circle's question of the day (build 85), once the
    # day has revealed. Set null when the answer is deleted, like response_id.
    question_answer_id: Mapped[str | None] = mapped_column(ForeignKey("day_answers.id"), nullable=True)
    reason: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)
    resolved_at: Mapped[datetime | None] = mapped_column(UTCDateTime, nullable=True)


class Block(Base):
    __tablename__ = "blocks"
    __table_args__ = (Index("ix_blocks_blocked", "blocked_id"),)

    blocker_id: Mapped[str] = mapped_column(ForeignKey("users.id"), primary_key=True)
    blocked_id: Mapped[str] = mapped_column(ForeignKey("users.id"), primary_key=True)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)


class PurgeQueueItem(Base):
    __tablename__ = "purge_queue"
    __table_args__ = (Index("ix_purge_queue_due", "done", "purge_after"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    photo_id: Mapped[str] = mapped_column(ForeignKey("photos.id"))
    purge_after: Mapped[datetime] = mapped_column(UTCDateTime)
    attempted_at: Mapped[datetime | None] = mapped_column(UTCDateTime, nullable=True)
    done: Mapped[bool] = mapped_column(Boolean, default=False)


class DecayAudit(Base):
    """Append-only (§13). Decay bugs are trust bugs; 'my photo vanished early'
    must be answerable."""

    __tablename__ = "decay_audit"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    photo_id: Mapped[str] = mapped_column(String(32))
    from_state: Mapped[str] = mapped_column(String(12))
    to_state: Mapped[str] = mapped_column(String(12))
    at: Mapped[datetime] = mapped_column(UTCDateTime)


class ReturnedLog(Base):
    """§14: max one resurfaced item per user per local day; repeat calls the
    same day get the same item."""

    __tablename__ = "returned_log"

    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"), primary_key=True)
    local_date: Mapped[date] = mapped_column(Date, primary_key=True)
    photo_id: Mapped[str] = mapped_column(ForeignKey("photos.id"))
    source: Mapped[str] = mapped_column(String(16))
    # "Not now" for today (distinct from rest, which is forever). Cleared with
    # the day, since the row is keyed by local_date.
    dismissed: Mapped[bool] = mapped_column(Boolean, default=False)


class NotificationLog(Base):
    """Every push the system ever sends, for §10 policy enforcement and audit."""

    __tablename__ = "notification_log"
    __table_args__ = (Index("ix_notification_log_user", "user_id", "kind", "sent_at"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"))
    kind: Mapped[str] = mapped_column(String(24))
    body: Mapped[str] = mapped_column(Text)
    sent_at: Mapped[datetime] = mapped_column(UTCDateTime)
    # Build 57: the circle a shared-journal notice was about (§10 N7), so
    # there's at most one an hour per journal per person. Null for every
    # other kind. Not a foreign key: a log row outlives nothing it names.
    circle_id: Mapped[str | None] = mapped_column(String(32), nullable=True)
    # Build 59: who a "written to you" notice was from (§10 N7), so there's
    # at most one an hour from each sender to each recipient. Null for every
    # other kind; not a foreign key, for the same reason.
    sender_id: Mapped[str | None] = mapped_column(String(32), nullable=True)


class PushToken(Base):
    """Where a person's notices go: an APNs device token for one of their
    phones (build 18). Kept only to deliver the three notices that exist,
    and only what was asked for: the last-light notice, the evening digest
    and the circle-post notice (build 37).
    A token belongs to one account at a time (a phone changes hands when
    someone else signs in on it), goes when they sign out on that phone or
    delete the account, and goes when Apple says it's no longer valid."""

    __tablename__ = "push_tokens"
    __table_args__ = (Index("ix_push_tokens_user", "user_id"),)

    token: Mapped[str] = mapped_column(String(200), primary_key=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"))
    # "production" (TestFlight and the App Store) or "sandbox" (a build run
    # from Xcode): which APNs host the token belongs to.
    environment: Mapped[str] = mapped_column(String(12))
    updated_at: Mapped[datetime] = mapped_column(UTCDateTime)


class NewsEdition(Base):
    """The World Today: the last good set of stories for each edition, one row
    apiece, keyed by what the edition is ("national:us", or a town's
    "nearby:US:bloomington, in"). A town's row is keyed by the town, never by
    who asked for it. Every client reads these rows rather than calling a
    feed. No user's data is involved, so nothing in deletion, export or Held
    ever looks here."""

    __tablename__ = "news_editions"

    key: Mapped[str] = mapped_column(String(120), primary_key=True)
    fetched_at: Mapped[datetime] = mapped_column(UTCDateTime)
    articles: Mapped[str] = mapped_column(Text)  # JSON list, already normalized


class JournalEntry(Base):
    """What happened today, in the photo's owner's own words (build 26): a
    private entry on their own photo. Nobody else reads it, anywhere: the
    feed never carries it, and only the owner's own requests reach it. It
    lives as long as the photo does for its owner (`journal.py`): it goes
    when the photo is deleted or purged, and when the photo fades unless its
    owner held it, or later lets go of it. One per photo."""

    __tablename__ = "journal_entries"
    __table_args__ = (Index("ix_journal_entries_owner", "owner_id"),)

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    photo_id: Mapped[str] = mapped_column(ForeignKey("photos.id"), unique=True)
    owner_id: Mapped[str] = mapped_column(ForeignKey("users.id"))
    body: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)
    updated_at: Mapped[datetime] = mapped_column(UTCDateTime)


class WeeklyReflection(Base):
    """How the week was (build 26), written on a Sunday evening and read by
    no one but its writer. It doesn't fade: kept until they delete it or
    their account. One per person per week, the week being the Monday it
    began, in their own time zone."""

    __tablename__ = "weekly_reflections"
    __table_args__ = (UniqueConstraint("owner_id", "week_start", name="uq_reflection_week"),)

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    owner_id: Mapped[str] = mapped_column(ForeignKey("users.id"))
    week_start: Mapped[date] = mapped_column(Date)
    body: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)


class JournalPage(Base):
    """A day's page in someone's journal (build 45): what they wrote, in the
    ink they wrote it in. Read by no one but its writer, anywhere, until
    they share it. It doesn't fade: kept until they delete it or their
    account.

    One a day in each book (build 87; until then one a day in all): one
    kept to yourself, and one in each circle you're in, whether it's for
    the whole circle or one person in it. Writing again in the same book
    that day replaces that book's page; a page in a circle's book never
    stops you writing privately the same day. `slot` is the book: '' for
    your own, the circle's id for a circle's. A page handed back to its
    writer (they left the circle, or the person it was for did, or the
    operator took it down) takes the private slot if it's free that day,
    and otherwise its own id, so it's never lost to a page already there."""

    __tablename__ = "journal_pages"
    __table_args__ = (
        UniqueConstraint("owner_id", "day", "slot", name="uq_journal_page_slot"),
        Index("ix_journal_pages_circle_day", "circle_id", "day"),
    )

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    owner_id: Mapped[str] = mapped_column(ForeignKey("users.id"))
    day: Mapped[date] = mapped_column(Date)
    body: Mapped[str] = mapped_column(Text)
    # The ink the page begins in; the whole page's, when it's all one ink.
    ink: Mapped[str] = mapped_column(String(8), default="black")
    # Build 50: a page written in more than one ink. JSON, each ink and how
    # many characters of `body` are in it, in order: [["black", 40],
    # ["blue", 12]]. Null for a page that's all in `ink`.
    inks: Mapped[str | None] = mapped_column(Text, nullable=True)
    # Build 91: marks on the words, kept beside the plain `body` and never
    # in it. JSON, [[kind, start, end], ...]: kind "h" (a heading line), "b"
    # (bold) or "hl" (highlight); offsets are code points into `body`,
    # half-open. Null for a page with none. Build 96 adds the rapid-logging
    # line marks "dot" (a task), "ring" (an event) and "dash" (a note), one
    # range to a line, with no state beyond the mark.
    marks: Mapped[str | None] = mapped_column(Text, nullable=True)
    # Build 51: a page its writer has put in a circle's shared journal, and
    # which circle's. Until then (and again if they take it back) nobody
    # else reads it. It's still the day's one page, and still in their own
    # book.
    shared: Mapped[bool] = mapped_column(Boolean, default=False, server_default=false())
    circle_id: Mapped[str | None] = mapped_column(ForeignKey("circles.id"), nullable=True)
    # Build 52: a page shared with one person in that circle rather than
    # the whole of it. Read by its writer and that person, nobody else, and
    # never paired on a spread. Null for a private page and for a page in
    # the circle's book.
    recipient_id: Mapped[str | None] = mapped_column(ForeignKey("users.id"), nullable=True)
    # Build 87: which book's page it is that day (above).
    slot: Mapped[str] = mapped_column(String(32), default="", server_default="")
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)
    updated_at: Mapped[datetime] = mapped_column(UTCDateTime)


class PagePhoto(Base):
    """A photo its writer put on a page of their journal (build 87): an
    illustration, at most two to a page (`physics.PHOTOS_PER_PAGE`). It
    belongs to the page and nothing else: it's never in Today, never kept,
    never fades, never a cover, and goes when the page does. Read by
    whoever reads the page: its writer alone, or the circle (or the one
    person) it's shared with. `place` is which of the page's two it is,
    0 or 1; `turn` the slight lean it's set down at, in tenths of a
    degree, chosen when it's placed. No EXIF at all."""

    __tablename__ = "page_photos"
    __table_args__ = (UniqueConstraint("page_id", "place", name="uq_page_photo_place"),)

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    page_id: Mapped[str] = mapped_column(ForeignKey("journal_pages.id"), index=True)
    owner_id: Mapped[str] = mapped_column(ForeignKey("users.id"), index=True)
    place: Mapped[int] = mapped_column(Integer)
    turn: Mapped[int] = mapped_column(Integer, default=0)
    # Build 91: where in the page's words it sits, a code point offset into
    # `body` (0..len). Null: not placed, drawn at the top of the page.
    at: Mapped[int | None] = mapped_column(Integer, nullable=True)
    blob_key: Mapped[str] = mapped_column(String(128))
    width: Mapped[int] = mapped_column(Integer)
    height: Mapped[int] = mapped_column(Integer)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)


class DayMood(Base):
    """The mark someone left on their day (build 52), one of five, kept for
    them alone: the one place a mark lives (build 65, the answer sheet;
    `photos.score` held a copy until then). Set only on the day itself, the
    owner's own today (`routes/moods.py`); a day gone by is never filled in.
    It doesn't fade, and stays when a photo from that day is deleted or
    purged; it goes when its owner takes it back that day, or deletes their
    account. Never sent to anyone else. `score` is the API's `level`;
    `photo_id` is what builds 52 to 64 set it on, null since."""

    __tablename__ = "day_moods"
    # A photo deleted or purged finds its mark by photo.
    __table_args__ = (Index("ix_day_moods_photo", "photo_id"),)

    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"), primary_key=True)
    day: Mapped[date] = mapped_column(Date, primary_key=True)
    score: Mapped[int] = mapped_column(Integer)
    photo_id: Mapped[str | None] = mapped_column(String(32), nullable=True)
    updated_at: Mapped[datetime] = mapped_column(UTCDateTime)


class DayQuestion(Base):
    """The circle's question of the day (build 85): one a day per circle, the
    same for everyone in it, made the first time anyone asks for that day's.
    Each person answers it on their own calendar day. `revealed_at` is set
    once, when nobody who could still answer is left (the last answer, or
    the last member's midnight), and never unset: a member who moves zones
    or joins later can't seal a day that's open."""

    __tablename__ = "day_questions"
    __table_args__ = (UniqueConstraint("circle_id", "day", name="uq_day_question"),)

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    circle_id: Mapped[str] = mapped_column(ForeignKey("circles.id"))
    day: Mapped[date] = mapped_column(Date)
    prompt: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)
    revealed_at: Mapped[datetime | None] = mapped_column(UTCDateTime, nullable=True)


class DayAnswer(Base):
    """One person's answer to the day's question: once, never edited,
    sealed until the day reveals, then read by the circle on one page and
    kept in each member's book until its writer deletes their account.
    `nudged_at`: when its writer used the day's one nudge (§10 N8)."""

    __tablename__ = "day_answers"
    __table_args__ = (
        UniqueConstraint("question_id", "user_id", name="uq_day_answer_once"),
        Index("ix_day_answers_user", "user_id"),
    )

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    question_id: Mapped[str] = mapped_column(ForeignKey("day_questions.id"))
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"))
    body: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)
    nudged_at: Mapped[datetime | None] = mapped_column(UTCDateTime, nullable=True)


class DayNudge(Base):
    """A nudge someone was sent about a day's question (§10 N8): at most one
    a day for each person, whichever circle it's from. Kept so it isn't sent
    twice; nothing reads or shows it otherwise. One a day for each person is
    the table's own rule, so two taps at once can't both be sent."""

    __tablename__ = "day_nudges"
    __table_args__ = (UniqueConstraint("user_id", "day", name="uq_day_nudge_once_a_day"),)

    question_id: Mapped[str] = mapped_column(ForeignKey("day_questions.id"), primary_key=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"), primary_key=True)
    sender_id: Mapped[str] = mapped_column(ForeignKey("users.id"))
    day: Mapped[date] = mapped_column(Date)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)


class PageHeart(Base):
    """One reader's heart on a shared journal page (build 51): one each, left
    or taken back by a tap. Only the page's writer is ever told who, as
    faces; nobody is told how many. It goes when the page leaves the
    circle's book."""

    __tablename__ = "page_hearts"

    page_id: Mapped[str] = mapped_column(ForeignKey("journal_pages.id"), primary_key=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"), primary_key=True)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)


class CirclePrompt(Base):
    """The circle's question of the week (build 26), one of forty, never the
    same twice within forty weeks. Made the first time anyone in the circle
    asks for this week's. The week is Monday to Monday in UTC."""

    __tablename__ = "circle_prompts"
    __table_args__ = (UniqueConstraint("circle_id", "week_start", name="uq_circle_prompt_week"),)

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    circle_id: Mapped[str] = mapped_column(ForeignKey("circles.id"))
    prompt: Mapped[str] = mapped_column(Text)
    week_start: Mapped[date] = mapped_column(Date)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)


class PromptResponse(Base):
    """One person's answer to their circle's question, sealed until the
    answers open on Saturday and then read by the circle together. One each,
    never edited, and kept as part of the circle's journal until its writer
    deletes their account."""

    __tablename__ = "prompt_responses"
    __table_args__ = (
        UniqueConstraint("prompt_id", "user_id", name="uq_prompt_response_once"),
        Index("ix_prompt_responses_user", "user_id"),
    )

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    prompt_id: Mapped[str] = mapped_column(ForeignKey("circle_prompts.id"))
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"))
    body: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)


class CircleLetter(Base):
    """One person's letter to their whole circle for a month (build 42):
    unsigned, sealed until the month is over for everyone in the circle,
    then read together for seven days and deleted (`circle_letters.py`).

    `author_id` is here so the writer can change or delete their letter and
    so a reported one can be acted on. It is never sent to any phone: every
    payload a letter goes out in is built from `id` and `body` alone
    (`routes/circle_letters.py`). `id` is random, and is the order letters
    are shown in, so nothing about when one was written leaves the server.
    `revealed_at` is stamped on a month's letters together when they open,
    and nothing about them changes after except their deletion."""

    __tablename__ = "circle_letters"
    __table_args__ = (
        UniqueConstraint("circle_id", "author_id", "month", name="uq_circle_letter_month"),
        Index("ix_circle_letters_author", "author_id"),
        Index("ix_circle_letters_revealed", "revealed_at"),
    )

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    circle_id: Mapped[str] = mapped_column(ForeignKey("circles.id"))
    author_id: Mapped[str] = mapped_column(ForeignKey("users.id"))
    body: Mapped[str] = mapped_column(Text)
    # The first day of the month it was written for, in its writer's zone.
    month: Mapped[date] = mapped_column(Date)
    revealed_at: Mapped[datetime | None] = mapped_column(UTCDateTime, nullable=True)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)
    updated_at: Mapped[datetime] = mapped_column(UTCDateTime)


class PersonLetter(Base):
    """A sealed letter from one person in a circle to another, held closed
    until a day the sender chose. Written to the person: it survives either
    of them leaving the circle, and only an account ending takes it. The
    sender gives up their words at the seal — they can take back a letter
    still sealed, but not reread it. The recipient can't refuse one before
    the date, and can delete it only once they've opened it: it's a gift.
    Since build 59 its sealing notifies the recipient, if they asked
    (§10 N7: "{name} sent you a letter", nothing of the words)."""

    __tablename__ = "person_letters"
    __table_args__ = (
        Index("ix_person_letters_recipient", "recipient_id", "deliver_at"),
        Index("ix_person_letters_sender", "sender_id"),
    )

    id: Mapped[str] = mapped_column(String(32), primary_key=True, default=new_id)
    sender_id: Mapped[str] = mapped_column(ForeignKey("users.id"))
    recipient_id: Mapped[str] = mapped_column(ForeignKey("users.id"))
    body: Mapped[str] = mapped_column(Text)
    # A line in the sender's own words, for the front of the envelope: "Open
    # on graduation day", or nothing. The date alone is shown with no label.
    occasion: Mapped[str | None] = mapped_column(String(120), nullable=True)
    # The day the seal may be broken, in UTC. A letter's day is the same for
    # everyone: no local-time dance, because the two people may be anywhere
    # by the time it opens. The app compares against the phone's own day.
    deliver_at: Mapped[date] = mapped_column(Date)
    opened_at: Mapped[datetime | None] = mapped_column(UTCDateTime, nullable=True)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime)


class ClientBuild(Base):
    """A build of the app that has connected (build 77): its number, from
    the User-Agent, and when it was first and last seen. Nothing about who
    (`builds.py`). Evidence for retiring code kept for old builds."""

    __tablename__ = "client_builds"

    build: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=False)
    first_seen: Mapped[datetime] = mapped_column(UTCDateTime)
    last_seen: Mapped[datetime] = mapped_column(UTCDateTime)
