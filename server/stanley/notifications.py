"""The §10 notification policy, written as code rather than sensibility.

N1: at most one push per user per day — a single evening digest.
N2: exactly one decay-related notification exists in the entire system: the
    owner's LAST_LIGHT notice for their own photo. Fires once, never repeats,
    off by default.
N3: nothing else exists. No pushes for others' fades, for anchors, for
    comments, or for streaks — streaks do not exist.
N4: no notification may contain an engagement count, a deadline timestamp, or
    a countdown. (The digest's new-moment count is explicitly sanctioned by
    N1's wording; N4 targets urgency and judgment, not volume of moments.)
N5: (build 37, a product decision on 2026-11-07, asked for twice by the
    person who builds Stanley.) A third notice, and the one exception to N1
    and N3: "{name} shared a moment", to the people in the circle a photo was
    posted to who turned it on. The only notice that carries a name, and the
    name is all it carries: no photo, caption, place or count. Never to the
    poster, never across a block either way, never for a retake of the day
    (one notice per person per circle per day, like the photo itself), and
    never for a like, hold, story, mention, note or anything else.

N6: (build 39, a product decision on 2026-11-11 by the person who builds
    Stanley.) Two reminders a person sets for themselves, and the first
    notices that ask for something: "Leave a note for your circle today" and
    "Your circle is waiting for today's moment", each at one of four hours
    of their own day they choose (9, 14, 18 or 21). Each goes at most once
    a day, only to the person who turned it on, and only when it's still
    true: no note of theirs on any board today, or no photo of theirs in any
    circle today. They carry no name, count, deadline or image (N4), and
    nothing about what anyone else did.

N7: (build 57, a product decision on 2026-11-14; narrowed in build 59, a
    product decision the same day: "Reverse one locked rule, narrowly".)
    Written to you, and only to you: a page shared with one person sends
    "{name} wrote you a page" to that person; a sealed letter sends "{name}
    sent you a letter" to its recipient. **A page in a whole circle's shared
    journal notifies nobody** (build 57 sent "{name} wrote in {circle}" to
    the circle; the circle's journal is ambient, and that's gone), a private
    page notifies nobody, and letters to the circle, being unsigned, never
    notify. The name is all it carries: no words, no ink, no count (N4).
    Never to the writer, never across a block either way, never for a
    rewrite in place or a page made private, never while the recipient has
    quieted the circle a page was written in (a letter is from a person, not
    a circle, and no circle's quiet reaches it: build 60), and at most once
    an hour from each sender to each
    recipient, pages and letters together: a second within the hour is
    quiet, not "2 new". Beside the words, the ids the app needs to open the
    page or the letter; nothing else. Hearts still notify nobody.

N8: (build 85, a product decision on 2026-11-29: the daily question brief,
    and Ayush's answers to it.) The day's question's nudge, and the first
    notice one person sends another that asks for something. Someone who
    has answered the circle's question of the day may tap once that day;
    each member still to answer, whose own day it is, hears "{name} is
    still waiting on you". The tapper's name and nothing else: no question,
    no answer, no count of who else is waiting or who has answered (N4), no
    deadline. At most one a day for each recipient, whichever circle or
    person it's from (a second tap that day reaches them not at all, it
    doesn't stack); never to the tapper, never across a block either way,
    never at night by the recipient's own clock (not from 11pm, nor before
    8am: that tap simply doesn't reach them), and never to someone who
    turned it off. Like N7, it's on until turned off ("Nudges" in Settings
    → Quiet). Beside the words, the circle and the day, so a tap opens the
    question.

Quiet This Circle (build 89, a product decision: Ayush, 2026-11-30, "One
setting, one meaning"; it was build 57's journal mute, which reached only
N7's pages). A member who quiets a circle hears nothing from it: no N5 for
its posts, no N7 for a page written to them in it, no N8 from it, and its
posts don't make an N1 digest (another circle's still do). What isn't the
circle's is untouched: N2 is about their own photo, N6 is their own
reminder, and a letter to them is from a person, not a circle (build 60).
It's `memberships.journal_muted`, the column's old name kept.

There is deliberately no generic "send a push" endpoint anywhere else in the
codebase; everything funnels through the functions below.

All of them are off until the person turns them on (build 18; the digest used
to go to everyone, back when it was only ever logged), but N7, Written to
You, which since build 60 is on until the person turns it off (iOS's own
permission still has to be given), and N8, the nudge, which is the same. A notice reaches a
phone through APNs (`apns.py`) once its log row is committed, never before: a
pass that rolls back sends nothing, so nothing is ever sent twice.
"""
from __future__ import annotations

import logging
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from sqlalchemy import event, select
from sqlalchemy.dialects.sqlite import insert as sqlite_insert
from sqlalchemy.orm import Session

from .clock import Clock
from .models import Block, Circle, CircleNote, JournalPage, Membership, NotificationLog, PersonLetter, Photo, User


def make_notifier(settings, sessionmaker) -> "Notifier":
    """A notifier for the app's sessions: pushing through APNs when the key is
    configured, and only logging when it isn't (dev, tests, and a deployment
    without a key)."""
    transport = None
    if settings.apns_configured:
        from .apns import APNs, PushDelivery

        apns = APNs(settings.apns_key, settings.apns_key_id, settings.apns_team_id, settings.apns_topic)
        transport = PushDelivery(apns, sessionmaker)
    notifier = Notifier(transport)
    notifier.attach(sessionmaker)
    return notifier


class Notifier:
    """Records every send to NotificationLog and hands the payload to a
    transport (APNs where it's configured, nothing in dev and tests) once the
    session that logged it commits. `attach` connects it to the app's
    sessions; a notice logged in a session it isn't attached to is only
    logged."""

    def __init__(self, transport=None):
        self._transport = transport
        # Where this notifier keeps a session's notices until it commits. Its
        # own key, so two notifiers on one sessionmaker never take each
        # other's.
        self._pending = f"stanley.pending_notices.{id(self)}"

    def attach(self, sessionmaker) -> None:
        event.listen(sessionmaker, "after_commit", self._deliver)
        event.listen(sessionmaker, "after_soft_rollback", self._forget)

    def send(
        self,
        session: Session,
        user_id: str,
        kind: str,
        body: str,
        now: datetime,
        later=None,
        data: dict | None = None,
        circle_id: str | None = None,
        sender_id: str | None = None,
    ) -> None:
        """`later`, a request's BackgroundTasks: deliver after the response
        rather than inside the commit, so a request never waits on Apple.
        Still only after the commit: a route's session commits before its
        response, and a request whose commit fails has no response to run
        its background tasks after.

        `data` (build 57, N7 and N8 alone): ids the app needs to open what the
        notice is about, set beside the alert, never shown. `circle_id` and
        `sender_id` are logged with the notice, for N7's one an hour."""
        session.add(
            NotificationLog(
                user_id=user_id, kind=kind, body=body, sent_at=now, circle_id=circle_id, sender_id=sender_id
            )
        )
        if self._transport is None:
            return
        if later is not None:
            later.add_task(self._deliver_one, user_id, kind, body, data)
        else:
            session.info.setdefault(self._pending, []).append((user_id, kind, body, data))

    def _hand_over(self, user_id: str, kind: str, body: str, data: dict | None) -> None:
        # Only a notice that carries ids passes them on, so every other
        # notice reaches the transport exactly as it always has.
        if data:
            self._transport(user_id, kind, body, data=data)
        else:
            self._transport(user_id, kind, body)

    def _deliver_one(self, user_id: str, kind: str, body: str, data: dict | None = None) -> None:
        try:
            self._hand_over(user_id, kind, body, data)
        except Exception:
            logging.getLogger("stanley").exception("notice delivery failed")

    def _deliver(self, session: Session) -> None:
        pending = session.info.pop(self._pending, [])
        for user_id, kind, body, data in pending:
            try:
                self._hand_over(user_id, kind, body, data)
            except Exception:
                # The notice is logged and the pass is committed; a push that
                # didn't go is a missed notice, never a failed sweep.
                logging.getLogger("stanley").exception("notice delivery failed")

    def _forget(self, session: Session, previous_transaction) -> None:
        session.info.pop(self._pending, None)


def maybe_send_last_light_notice(
    session: Session, notifier: Notifier, photo: Photo, now: datetime
) -> None:
    """§10 N2. Called only from the FADING -> LAST_LIGHT transition."""
    if photo.last_light_notified_at is not None:
        return
    photo.last_light_notified_at = now  # once, ever, regardless of settings churn
    if photo.owner_id is None:
        return
    owner = session.get(User, photo.owner_id)
    if owner is None or owner.deleted_at is not None or not owner.last_light_notice_enabled:
        return
    weekday = photo.taken_at.astimezone(ZoneInfo(photo.taken_tz)).strftime("%A")
    # No timestamp, no countdown (N4) — just which day the moment is from.
    notifier.send(session, owner.id, "last_light", f"Your moment from {weekday} is fading", now)


DIGEST_BODY = "Something new from your circle today."


def run_evening_digests(
    session: Session, notifier: Notifier, clock: Clock, digest_hour: int = 20
) -> int:
    """§10 N1. Sends the single daily digest to users whose local time is in
    the digest hour and who haven't received one today. Returns sends."""
    now = clock.now()
    sent = 0
    # Only people who asked for it (off by default).
    users = session.scalars(
        select(User).where(User.deleted_at.is_(None), User.digest_enabled.is_(True))
    ).all()
    for user in users:
        try:
            tz = ZoneInfo(user.tz_last_seen or "UTC")
        except (ZoneInfoNotFoundError, ValueError):
            # A zone this server doesn't know (kept before zones were
            # checked, or dropped from tzdata): this person's evening is
            # UTC's, and nobody else's digest waits on it.
            tz = ZoneInfo("UTC")
        local_now = now.astimezone(tz)
        if local_now.hour != digest_hour:
            continue
        # Every circle the person is in and hasn't quieted (build 89), and
        # still one digest a day: a second circle never means a second push.
        circle_ids = session.scalars(
            select(Membership.circle_id).where(
                Membership.user_id == user.id, Membership.journal_muted.is_not(True)
            )
        ).all()
        if not circle_ids:
            continue
        day_start = local_now.replace(hour=0, minute=0, second=0, microsecond=0).astimezone(
            ZoneInfo("UTC")
        )
        already = session.scalars(
            select(NotificationLog).where(
                NotificationLog.user_id == user.id,
                NotificationLog.kind == "digest",
                NotificationLog.sent_at >= day_start,
            )
        ).first()
        if already is not None:
            continue
        anyone = session.scalars(
            select(Photo.id).where(
                Photo.circle_id.in_(circle_ids),
                Photo.owner_id.is_not(None),
                Photo.owner_id != user.id,
                Photo.deleted_at.is_(None),
                Photo.taken_at >= day_start,
                Photo.taken_at <= now,
            ).limit(1)
        ).first()
        if anyone is None:
            continue
        # Whether anyone posted decides if there is a digest at all; how many
        # never reaches the words. A notification carries no count (N4).
        notifier.send(session, user.id, "digest", DIGEST_BODY, now)
        sent += 1
    return sent


CIRCLE_POST_KIND = "circle_post"


def circle_post_body(poster: User) -> str:
    """The poster's name and that they shared a moment: nothing about the
    photo, and no number (N4, N5)."""
    name = (poster.display_name or "").strip()
    return f"{name} shared a moment" if name else "Someone in your circle shared a moment"


def send_circle_post_notices(
    session: Session,
    notifier: Notifier,
    photo: Photo,
    poster: User,
    now: datetime,
    later=None,
    retake: bool = False,
) -> int:
    """§10 N5. Called only from a photo's capture, once its row is in the
    session. Everyone else in the photo's circle who turned the notice on,
    hasn't quieted the circle (build 89) and isn't on either side of a
    block with the poster. A retake of the
    day (the redo) is not news a second time. Returns sends."""
    if retake:
        return 0
    recipients = session.scalars(
        select(User)
        .join(Membership, Membership.user_id == User.id)
        .where(
            Membership.circle_id == photo.circle_id,
            Membership.journal_muted.is_not(True),
            User.id != poster.id,
            User.deleted_at.is_(None),
            User.circle_posts_enabled.is_(True),
        )
    ).all()
    # Both ways, as everywhere a block reaches (§15). Asked here rather than
    # through serialize.blocked_ids, which would import this module back.
    blocked = set(
        session.scalars(select(Block.blocked_id).where(Block.blocker_id == poster.id)).all()
    ) | set(session.scalars(select(Block.blocker_id).where(Block.blocked_id == poster.id)).all())
    body = circle_post_body(poster)
    sent = 0
    for user in recipients:
        if user.id in blocked:
            continue
        notifier.send(session, user.id, CIRCLE_POST_KIND, body, now, later=later)
        sent += 1
    return sent


# --- §10 N7: written to you (a page for you, a letter to you) ---------------

JOURNAL_POST_KIND = "journal_page"
LETTER_KIND = "letter"
WRITTEN_KINDS = (JOURNAL_POST_KIND, LETTER_KIND)
# At most one of these from any one sender to any one recipient in this long.
JOURNAL_POST_QUIET = timedelta(minutes=60)


def _first_name_or_someone(writer: User) -> str:
    return (writer.display_name or "").strip() or "Someone"


def journal_post_body(writer: User) -> str:
    """Who wrote, and that it's for you: nothing of the page, no number,
    not even which circle (N4, N7)."""
    return f"{_first_name_or_someone(writer)} wrote you a page"


def letter_body(sender: User) -> str:
    """Who sent it: nothing of the words, the occasion or the day."""
    return f"{_first_name_or_someone(sender)} sent you a letter"


def _blocked_either_way(session: Session, a: str, b: str) -> bool:
    return session.scalars(
        select(Block.blocker_id).where(
            ((Block.blocker_id == a) & (Block.blocked_id == b))
            | ((Block.blocker_id == b) & (Block.blocked_id == a))
        ).limit(1)
    ).first() is not None


def _heard_within_the_hour(session: Session, recipient_id: str, sender_id: str, now: datetime) -> bool:
    return session.scalars(
        select(NotificationLog.id).where(
            NotificationLog.user_id == recipient_id,
            NotificationLog.sender_id == sender_id,
            NotificationLog.kind.in_(WRITTEN_KINDS),
            NotificationLog.sent_at > now - JOURNAL_POST_QUIET,
        ).limit(1)
    ).first() is not None


def _wants_it(session: Session, recipient_id: str, sender: User) -> User | None:
    """The recipient, if a notice from this sender may reach them at all:
    a live account that hasn't turned Written to You off, someone other than the sender, and
    no block between them either way."""
    if recipient_id == sender.id:
        return None
    recipient = session.get(User, recipient_id)
    if recipient is None or recipient.deleted_at is not None or not recipient.written_to_you_on:
        return None
    if _blocked_either_way(session, recipient.id, sender.id):
        return None
    return recipient


def _quiet(session: Session, user_id: str, circle_id: str) -> bool:
    """Whether this person has quieted this circle (build 89)."""
    return bool(session.scalars(
        select(Membership.journal_muted).where(
            Membership.circle_id == circle_id, Membership.user_id == user_id
        )
    ).first())


def send_journal_page_notices(
    session: Session,
    notifier: Notifier,
    page: JournalPage,
    writer: User,
    now: datetime,
    later=None,
) -> int:
    """§10 N7. Called only when a page has just landed somewhere shared
    (never for a rewrite where it already was, nor a private page). Only a
    page for one person tells anyone: that person, unless they turned it
    off (on until they choose, build 60), haven't
    quieted the circle, have no block with the writer, and haven't heard from
    this writer within the hour. **A page in the whole circle's journal
    tells nobody.** Returns sends."""
    if not page.shared or page.circle_id is None or page.recipient_id is None:
        return 0
    recipient = _wants_it(session, page.recipient_id, writer)
    if recipient is None:
        return 0
    if _quiet(session, recipient.id, page.circle_id):
        return 0
    if _heard_within_the_hour(session, recipient.id, writer.id, now):
        # No stacking: the page is there when they open the journal.
        return 0
    notifier.send(
        session, recipient.id, JOURNAL_POST_KIND, journal_post_body(writer), now, later=later,
        data={"journal_page": page.id, "circle_id": page.circle_id},
        circle_id=page.circle_id, sender_id=writer.id,
    )
    return 1


def send_letter_notice(
    session: Session,
    notifier: Notifier,
    letter: PersonLetter,
    sender: User,
    now: datetime,
    later=None,
) -> int:
    """§10 N7. Called only when a sealed letter to a person has just been
    written. Its recipient, unless they turned Written to You off, have no
    block with the sender, and haven't heard from this sender within the
    hour. A letter is from a person, not a circle: no circle's mute reaches
    it (build 60). Letters to the circle never come here. Returns sends."""
    recipient = _wants_it(session, letter.recipient_id, sender)
    if recipient is None:
        return 0
    if _heard_within_the_hour(session, recipient.id, sender.id, now):
        return 0
    notifier.send(
        session, recipient.id, LETTER_KIND, letter_body(sender), now, later=later,
        data={"letter": letter.id}, sender_id=sender.id,
    )
    return 1


# --- §10 N8: the day's question's nudge (build 85) ----------------------------

QUESTION_NUDGE_KIND = "question_nudge"


def question_nudge_body(sender: User) -> str:
    """Who is waiting: nothing of the question, no count, no deadline (N4)."""
    return f"{_first_name_or_someone(sender)} is still waiting on you"


def send_question_nudges(
    session: Session,
    notifier: Notifier,
    question,
    sender: User,
    recipients: list[User],
    now: datetime,
    later=None,
) -> int:
    """§10 N8. `recipients` are those still to answer whose own day it is.
    Each hears it unless they turned Nudges off, quieted this circle (build
    89; it doesn't spend their one a day), a block stands between them
    either way, it's night where they are, or they've had one today from
    anyone. Returns sends (for tests; never shown to anyone)."""
    from . import journal
    from .models import DayNudge
    from .questions import nudged_today, zone_of

    sent = 0
    for recipient in recipients:
        if recipient.id == sender.id or recipient.deleted_at is not None or not recipient.question_nudges_on:
            continue
        if _blocked_either_way(session, recipient.id, sender.id):
            continue
        if _quiet(session, recipient.id, question.circle_id):
            continue
        if journal.night_for(now, zone_of(recipient)):
            continue
        if nudged_today(session, recipient.id, question.day):
            continue
        # The table's own once a day: of two taps at the same moment, from
        # this circle or another, one is kept and the other sends nothing.
        kept = session.execute(
            sqlite_insert(DayNudge)
            .values(
                question_id=question.id, user_id=recipient.id, sender_id=sender.id,
                day=question.day, created_at=now,
            )
            .on_conflict_do_nothing()
        )
        if not kept.rowcount:
            continue
        notifier.send(
            session, recipient.id, QUESTION_NUDGE_KIND, question_nudge_body(sender), now, later=later,
            data={"circle_id": question.circle_id, "question_day": question.day.isoformat()},
            circle_id=question.circle_id, sender_id=sender.id,
        )
        sent += 1
    return sent


# --- §10 N6: the two reminders a person sets for themselves -------------------

# The hours a reminder may be set for: morning, afternoon, evening, night.
REMINDER_HOURS = (9, 14, 18, 21)
NOTE_REMINDER_KIND = "note_reminder"
PHOTO_REMINDER_KIND = "photo_reminder"
NOTE_REMINDER_BODY = "Leave a note for your circle today"
PHOTO_REMINDER_BODY = "Your circle is waiting for today's moment"


def _zone(user: User) -> ZoneInfo:
    try:
        return ZoneInfo(user.tz_last_seen or "UTC")
    except (ZoneInfoNotFoundError, ValueError):
        return ZoneInfo("UTC")


def run_reminders(session: Session, notifier: Notifier, clock: Clock) -> int:
    """§10 N6. For everyone who set a reminder and whose own clock is in the
    hour they chose: one push, if they haven't had today's and it's still
    true (no note of theirs on a board today; no photo of theirs today).
    Someone in no circle has nothing to be reminded of. Returns sends."""
    now = clock.now()
    sent = 0
    users = session.scalars(
        select(User).where(
            User.deleted_at.is_(None),
            User.note_reminder_enabled.is_(True) | User.photo_reminder_enabled.is_(True),
        )
    ).all()
    for user in users:
        local_now = now.astimezone(_zone(user))
        wanted = [
            (kind, body)
            for on, hour, kind, body in (
                (user.note_reminder_enabled, user.note_reminder_hour, NOTE_REMINDER_KIND, NOTE_REMINDER_BODY),
                (user.photo_reminder_enabled, user.photo_reminder_hour, PHOTO_REMINDER_KIND, PHOTO_REMINDER_BODY),
            )
            if on and local_now.hour == hour
        ]
        if not wanted:
            continue
        circle_ids = session.scalars(
            select(Membership.circle_id).where(Membership.user_id == user.id)
        ).all()
        if not circle_ids:
            continue
        day_start = local_now.replace(hour=0, minute=0, second=0, microsecond=0).astimezone(
            ZoneInfo("UTC")
        )
        for kind, body in wanted:
            already = session.scalars(
                select(NotificationLog.id).where(
                    NotificationLog.user_id == user.id,
                    NotificationLog.kind == kind,
                    NotificationLog.sent_at >= day_start,
                ).limit(1)
            ).first()
            if already is not None:
                continue
            if kind == NOTE_REMINDER_KIND:
                # A note lives until the end of its author's day, so one
                # that's still up is today's.
                done = session.scalars(
                    select(CircleNote.id).where(
                        CircleNote.author_id == user.id, CircleNote.expires_at > now
                    ).limit(1)
                ).first()
            else:
                done = session.scalars(
                    select(Photo.id).where(
                        Photo.owner_id == user.id,
                        Photo.local_date == local_now.date(),
                        Photo.deleted_at.is_(None),
                    ).limit(1)
                ).first()
            if done is not None:
                continue
            notifier.send(session, user.id, kind, body, now)
            sent += 1
    return sent
