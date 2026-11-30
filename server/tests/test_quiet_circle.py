"""Quiet This Circle (build 89, a product decision: "One setting, one
meaning"). It was build 57's journal mute, which quieted only the pages
written to you in a circle. Now a member who quiets a circle hears nothing
from it: not its posts (N5), not a page for them (N7), not its nudges (N8),
and its posts don't make an evening digest (N1). Another circle is
untouched, and so is what isn't the circle's: a letter to you is from a
person (build 60). The route and the field keep their old names
(`/circles/{id}/journal/mute`, `journal_muted`), so builds before 89 work.

The suite's clock starts on Tuesday 9 June 2026, 15:00 UTC."""
from __future__ import annotations

from datetime import UTC, datetime

from stanley import notifications
from stanley.models import NotificationLog

from .conftest import NY, make_user
from .test_circle_posts import _notices
from .test_daily_question_build85 import answer, nudge, nudges, today
from .test_journal_notices import letter, mute, write


def test_a_quiet_circle_sends_no_circle_posts(circle, db):
    for api in (circle.ben, circle.cam):
        api.patch_settings(circle_posts_enabled=True)
    mute(circle.ben, circle.id)
    assert circle.ana.post_photo().status_code == 201
    assert _notices(db) == [(circle.cam.id, "ana shared a moment")]


def test_a_quiet_circle_sends_no_nudge_and_spends_no_day(circle, client, db):
    for api in (circle.ana, circle.ben, circle.cam):
        today(api, circle.id)
    mute(circle.ben, circle.id)
    answer(circle.ana, circle.id, "Ana's.")
    assert nudge(circle.ana, circle.id).status_code == 200
    assert nudges(db) == [(circle.cam.id, "ana is still waiting on you")]
    # Ben's one nudge a day wasn't spent by the quiet circle: one from a
    # circle he hasn't quieted still reaches him.
    dee = make_user(client, "dee")
    other = dee.client.post("/circles", json={"name": "the band"}, headers=dee.h).json()
    circle.ben.join(other["invite_token"])
    today(circle.ben, other["id"])
    answer(dee, other["id"], "Dee's.")
    assert nudge(dee, other["id"]).status_code == 200
    assert (circle.ben.id, "dee is still waiting on you") in nudges(db)


def _digests(app, db, clock, who):
    clock.set(datetime(2026, 6, 10, 0, 0, tzinfo=UTC))  # 20:00 in New York
    with app.state.sessionmaker() as session:
        notifications.run_evening_digests(
            session, app.state.notifier, app.state.clock, app.state.settings.digest_hour
        )
        session.commit()
    with db() as s:
        return s.query(NotificationLog).filter_by(user_id=who.id, kind="digest").count()


def test_a_quiet_circles_posts_make_no_digest(circle, app, db, clock):
    circle.ana.post_photo()
    circle.ben.returned(tz=NY)
    circle.ben.patch_settings(digest_enabled=True)
    mute(circle.ben, circle.id)
    assert _digests(app, db, clock, circle.ben) == 0


def test_another_circles_posts_still_make_the_digest(circle, app, db, clock, client):
    dee = make_user(client, "dee")
    other = dee.client.post("/circles", json={"name": "climbing"}, headers=dee.h).json()
    circle.ben.join(other["invite_token"])
    circle.ana.post_photo()  # in the floor, which Ben quiets
    dee.circle_id = other["id"]
    assert dee.post_photo().status_code == 201
    circle.ben.returned(tz=NY)
    circle.ben.patch_settings(digest_enabled=True)
    mute(circle.ben, circle.id)
    assert _digests(app, db, clock, circle.ben) == 1


def test_quiet_is_everything_the_circle_sends_and_no_more(circle, db, clock):
    """One setting: the page for Ben is quiet, as before; a letter from
    Ana, a person and not the circle, still reaches him."""
    circle.ben.patch_settings(circle_posts_enabled=True)
    mute(circle.ben, circle.id)
    write(circle.cam, "For you, Ben.", shared=True, to=circle.ben.id)
    circle.ana.post_photo()
    with db() as s:
        assert s.query(NotificationLog).filter_by(user_id=circle.ben.id).count() == 0
    letter(circle.ana, circle.ben, clock)
    with db() as s:
        assert [n.kind for n in s.query(NotificationLog).filter_by(user_id=circle.ben.id)] == ["letter"]


def test_quiet_again_off_hears_the_circle_again(circle, db):
    circle.ben.patch_settings(circle_posts_enabled=True)
    mute(circle.ben, circle.id)
    mute(circle.ben, circle.id, muted=False)
    circle.ana.post_photo()
    assert _notices(db) == [(circle.ben.id, "ana shared a moment")]
