"""The circle's question of the day (build 85, a product decision: the brief
of 2026-11-29, "Replace the weekly question with a daily one").

One question a day per circle, the same for everyone in it. Each person
answers it on their own calendar day (the zone their phone last gave), once,
and then sees only who is still to answer, as faces: never how many.

A day reveals once nobody who could still answer it is left:

- when the last person answers, everyone's answers open at once; or
- when the day has ended for every member still waiting, which is the last
  midnight among them, the same moment letters to the circle open. Whatever
  was written then opens anyway. A question never stays sealed for good.

"Everyone" is the members of the circle who joined on or before that day,
on their own calendars. A member whose day hasn't come yet is still to
answer; one whose day has ended without answering isn't any more. Blocks
hide faces and answers, but a person across a block is still waited for:
a block mustn't open someone else's day early.

Revealing is sticky (`DayQuestion.revealed_at`): it's decided by the zones
people are in now, and someone flying west, or joining from far away, must
not seal a day the circle has already read.

Answers are kept, as that day's page in the circle's book (build 87; it was
each member's own book), until their writer deletes their account. Nothing here counts anyone.
"""
from __future__ import annotations

from datetime import date, datetime, timedelta

from sqlalchemy import select, update
from sqlalchemy.dialects.sqlite import insert as sqlite_insert
from sqlalchemy.orm import Session

from . import journal
from .models import DayAnswer, DayNudge, DayQuestion, Membership, Report, User, new_id


def zone_of(user: User) -> str:
    return user.tz_last_seen or "UTC"


def today_for(user: User, now: datetime, tz: str | None = None) -> date:
    """The day it is for this person: the day whose question they answer."""
    return journal.local_day(now, tz or zone_of(user))


def joined_on(membership: Membership, user: User) -> date:
    """The first day's question a member answers and reads: the day they
    joined, on their own calendar."""
    return journal.local_day(membership.joined_at, zone_of(user))


def question_for(db: Session, circle_id: str, day: date, now: datetime) -> DayQuestion:
    """That day's question for the circle, chosen the first time anyone asks:
    one it hasn't had within as many days as there are questions. Two people
    asking at once both choose; one choice is kept and both see it."""
    found = db.scalars(
        select(DayQuestion).where(DayQuestion.circle_id == circle_id, DayQuestion.day == day)
    ).first()
    if found is not None:
        return found
    recent = db.scalars(
        select(DayQuestion.prompt)
        .where(DayQuestion.circle_id == circle_id)
        .order_by(DayQuestion.day.desc())
        .limit(len(journal.DAILY_QUESTIONS) - 1)
    ).all()
    db.execute(
        sqlite_insert(DayQuestion)
        .values(
            id=new_id(), circle_id=circle_id, day=day,
            prompt=journal.pick_daily_question(list(recent)), created_at=now,
        )
        .on_conflict_do_nothing(index_elements=["circle_id", "day"])
    )
    return db.scalars(
        select(DayQuestion).where(DayQuestion.circle_id == circle_id, DayQuestion.day == day)
    ).one()


def existing(db: Session, circle_id: str, day: date) -> DayQuestion | None:
    return db.scalars(
        select(DayQuestion).where(DayQuestion.circle_id == circle_id, DayQuestion.day == day)
    ).first()


def members_for(db: Session, question: DayQuestion) -> list[User]:
    """Who the day's question is for: the circle's members now, with a live
    account, who had joined by that day on their own calendar. In the order
    they joined."""
    rows = db.execute(
        select(Membership, User)
        .join(User, User.id == Membership.user_id)
        .where(Membership.circle_id == question.circle_id, User.deleted_at.is_(None))
        .order_by(Membership.joined_at, User.id)
    ).all()
    return [user for membership, user in rows if joined_on(membership, user) <= question.day]


def answered_ids(db: Session, question: DayQuestion) -> set[str]:
    return set(db.scalars(select(DayAnswer.user_id).where(DayAnswer.question_id == question.id)).all())


def still_to_answer(db: Session, question: DayQuestion, now: datetime) -> list[User]:
    """Everyone the day is for who hasn't answered and still can: their own
    day is that day, or hasn't reached it yet. Once a day has ended for
    someone, it's no longer theirs to answer."""
    done = answered_ids(db, question)
    return [
        user for user in members_for(db, question)
        if user.id not in done and today_for(user, now) <= question.day
    ]


def reveal_if_due(db: Session, question: DayQuestion, now: datetime) -> bool:
    """Whether the day's answers are open, opening them if nobody who could
    still answer is left. Once open, open for good."""
    if question.revealed_at is not None:
        return True
    if still_to_answer(db, question, now):
        return False
    question.revealed_at = now
    return True


def reveal_due(db: Session, now: datetime) -> int:
    """The sweep's part: open every recent day nobody can still answer, so a
    day opens at the last midnight even if nobody asks. A day more than three
    behind UTC's is over in every zone there is, and was opened by then."""
    floor = now.date() - timedelta(days=3)
    sealed = db.scalars(
        select(DayQuestion).where(DayQuestion.revealed_at.is_(None), DayQuestion.day >= floor)
    ).all()
    opened = 0
    for question in sealed:
        if reveal_if_due(db, question, now):
            opened += 1
    # Older ones that nobody asked about since: over everywhere.
    for question in db.scalars(
        select(DayQuestion).where(DayQuestion.revealed_at.is_(None), DayQuestion.day < floor)
    ).all():
        question.revealed_at = now
        opened += 1
    return opened


def answers(db: Session, question: DayQuestion) -> list[DayAnswer]:
    """Everyone's answers, in the order they were written."""
    return list(
        db.scalars(
            select(DayAnswer)
            .where(DayAnswer.question_id == question.id)
            .order_by(DayAnswer.created_at, DayAnswer.id)
        ).all()
    )


def mine(db: Session, question: DayQuestion, user: User) -> DayAnswer | None:
    return db.scalars(
        select(DayAnswer).where(DayAnswer.question_id == question.id, DayAnswer.user_id == user.id)
    ).first()


def nudged_today(db: Session, user_id: str, day: date) -> bool:
    """Whether this person has had a nudge for that day already, from any
    circle: one a day at most."""
    return db.scalars(
        select(DayNudge.user_id).where(DayNudge.user_id == user_id, DayNudge.day == day).limit(1)
    ).first() is not None


def delete_answers(db: Session, rows) -> None:
    """Delete answers. A report about one outlives it, so it can still be
    closed, but no longer points at words that are gone."""
    for row in rows:
        db.execute(update(Report).where(Report.question_answer_id == row.id).values(question_answer_id=None))
        db.delete(row)
