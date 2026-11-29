"""The circle's question of the day (build 85, the brief of 2026-11-29).

One question a day per circle, answered on each person's own calendar; after
answering, only faces of who is still to answer; everyone's answers open at
once when the last person answers, or at the last midnight among those still
waited for; kept as that day's page (in the circle's book since build 87); one nudge a
tap, at most one a day for anyone, never a count.
"""
from __future__ import annotations

import json
from datetime import date, datetime, timedelta, timezone

from sqlalchemy import select

from stanley import journal, moderation, questions
from stanley.models import DayAnswer, DayNudge, DayQuestion, NotificationLog, Report

from .conftest import NY, START, make_user
from .test_production import SLUR_STORY

BLOOMINGTON = "America/Indiana/Indianapolis"  # UTC-4 in June
NAIROBI = "Africa/Nairobi"  # UTC+3
DELHI = "Asia/Kolkata"  # UTC+5:30

# START is 15:00 UTC on Tuesday 9 June 2026: 11:00 in Bloomington, 18:00 in
# Nairobi, 20:30 in Delhi. The 9th ends at these moments, in UTC:
DELHI_MIDNIGHT = datetime(2026, 6, 9, 18, 30, tzinfo=timezone.utc)
NAIROBI_MIDNIGHT = datetime(2026, 6, 9, 21, 0, tzinfo=timezone.utc)
BLOOMINGTON_MIDNIGHT = datetime(2026, 6, 10, 4, 0, tzinfo=timezone.utc)
JUNE_9, JUNE_10 = date(2026, 6, 9), date(2026, 6, 10)


def today(api, circle_id, tz=NY):
    r = api.client.get(f"/circles/{circle_id}/question", params={"tz": tz}, headers=api.h)
    assert r.status_code == 200, r.text
    return r.json()


def answer(api, circle_id, body, tz=NY):
    return api.client.post(f"/circles/{circle_id}/question/answer", json={"body": body, "tz": tz}, headers=api.h)


def nudge(api, circle_id, tz=NY):
    return api.client.post(f"/circles/{circle_id}/question/nudge", json={"tz": tz}, headers=api.h)


def book(api, **params):
    r = api.client.get("/me/questions", params=params, headers=api.h)
    assert r.status_code == 200, r.text
    return r.json()


def faces(payload):
    return [p["display_name"] for p in payload["waiting_on"]]


def said(payload):
    return [(a["author"]["display_name"], a["body"]) for a in payload["answers"]]


def names(value):
    """Every key in a JSON value: what the payload has fields for."""
    if isinstance(value, dict):
        for k, v in value.items():
            yield k
            yield from names(v)
    elif isinstance(value, list):
        for v in value:
            yield from names(v)


def counts_nobody(payload):
    keys = set(names(payload))
    return keys and not any(
        "count" in k or k.startswith("n_") or k in {"total", "remaining", "answered", "of", "progress"}
        for k in keys
    )


def nudges(db, kind="question_nudge"):
    with db() as s:
        return sorted(
            (row.user_id, row.body) for row in s.scalars(select(NotificationLog).where(NotificationLog.kind == kind))
        )


def spread(circle):
    """Ana in Bloomington, Ben in Nairobi, Cam in Delhi."""
    for api, tz in ((circle.ana, BLOOMINGTON), (circle.ben, NAIROBI), (circle.cam, DELHI)):
        today(api, circle.id, tz)


# --- the day, on each person's own calendar ----------------------------------------------


def test_one_question_a_day_the_same_for_everyone(circle, client):
    a = today(circle.ana, circle.id)
    assert a["question"]["text"] in journal.DAILY_QUESTIONS
    assert a["question"]["day"] == "2026-06-09"
    assert (a["answer"], a["open"], a["revealed"], a["answers"]) == (None, True, False, None)
    assert today(circle.ben, circle.id)["question"] == a["question"]
    outsider = make_user(client, "zed")
    other = outsider.client.post("/circles", json={"name": "elsewhere"}, headers=outsider.h).json()
    r = outsider.client.get(f"/circles/{circle.id}/question", headers=outsider.h)
    assert r.status_code == 404  # a circle you aren't in doesn't exist
    assert today(outsider, other["id"])["question"]["id"] != a["question"]["id"]


def test_the_day_rolls_over_at_midnight_in_bloomington_nairobi_and_delhi(circle, clock):
    spread(circle)
    ninth = today(circle.ana, circle.id, BLOOMINGTON)["question"]
    for api, tz in ((circle.ben, NAIROBI), (circle.cam, DELHI)):
        assert today(api, circle.id, tz)["question"] == ninth

    # A minute before Delhi's midnight Cam's answer is the 9th's...
    clock.set(DELHI_MIDNIGHT - timedelta(minutes=1))
    assert answer(circle.cam, circle.id, "Late chai.", DELHI).json()["question"]["day"] == "2026-06-09"
    # ...and a minute after, Delhi is on the 10th, with a new question, while
    # Nairobi and Bloomington are still on the 9th.
    clock.set(DELHI_MIDNIGHT + timedelta(minutes=1))
    tenth = today(circle.cam, circle.id, DELHI)
    assert tenth["question"]["day"] == "2026-06-10" and tenth["question"]["id"] != ninth["id"]
    assert (tenth["answer"], tenth["open"]) == (None, True)
    assert answer(circle.cam, circle.id, "Morning already.", DELHI).status_code == 201
    assert today(circle.ben, circle.id, NAIROBI)["question"] == ninth
    assert today(circle.ana, circle.id, BLOOMINGTON)["question"] == ninth

    clock.set(NAIROBI_MIDNIGHT - timedelta(seconds=1))
    assert today(circle.ben, circle.id, NAIROBI)["question"]["day"] == "2026-06-09"
    clock.set(NAIROBI_MIDNIGHT)
    assert today(circle.ben, circle.id, NAIROBI)["question"] == tenth["question"]  # the same 10th as Delhi's
    assert today(circle.ana, circle.id, BLOOMINGTON)["question"] == ninth

    clock.set(BLOOMINGTON_MIDNIGHT - timedelta(seconds=1))
    assert today(circle.ana, circle.id, BLOOMINGTON)["question"] == ninth
    clock.set(BLOOMINGTON_MIDNIGHT)
    assert today(circle.ana, circle.id, BLOOMINGTON)["question"] == tenth["question"]


def test_no_question_comes_round_again_within_the_bank(circle, clock):
    seen = []
    for _ in range(len(journal.DAILY_QUESTIONS)):
        seen.append(today(circle.ana, circle.id)["question"]["text"])
        clock.advance(timedelta(days=1))
    assert len(set(seen)) == len(journal.DAILY_QUESTIONS)
    assert today(circle.ana, circle.id)["question"]["text"] != seen[-1]


def test_the_bank_is_long_enough_for_a_day_each():
    bank = journal.DAILY_QUESTIONS
    assert len(bank) >= 100 and len(set(bank)) == len(bank)
    assert all(q.strip() == q and q.endswith("?") for q in bank)
    recent = bank[:-1]
    for _ in range(20):
        assert journal.pick_daily_question(recent) == bank[-1]


# --- answering, and the faces of who is still to answer ---------------------------------------


def test_after_answering_you_see_only_faces_never_a_count(circle):
    before = today(circle.ana, circle.id)
    assert before["waiting_on"] == [] and before["can_nudge"] is False  # nothing until you've answered
    r = answer(circle.ana, circle.id, "  The quiet after the alarm.  ")
    assert r.status_code == 201, r.text
    mine = r.json()
    assert mine["answer"]["body"] == "The quiet after the alarm."
    assert (mine["open"], mine["revealed"], mine["answers"]) == (False, False, None)
    assert sorted(faces(mine)) == ["ben", "cam"]  # joined together on a still clock
    assert counts_nobody(mine)
    again = answer(circle.ana, circle.id, "Second thoughts.")
    assert again.status_code == 409 and again.json()["detail"]["code"] == "already_answered"

    assert answer(circle.ben, circle.id, "Leaving the radiator on.").status_code == 201
    # Nobody's words before the day opens, not even to someone who answered.
    seen = today(circle.ana, circle.id)
    assert faces(seen) == ["cam"]
    assert "Leaving the radiator on." not in json.dumps(seen)
    # Cam hasn't answered: Cam sees the question and nothing of anyone.
    cams = today(circle.cam, circle.id)
    assert (cams["waiting_on"], cams["answer"], cams["answers"]) == ([], None, None)
    assert "The quiet after the alarm." not in json.dumps(cams)


def test_everything_reveals_at_once_when_the_last_person_answers(circle, clock):
    answer(circle.ana, circle.id, "The quiet after the alarm.")
    clock.advance(timedelta(minutes=1))
    answer(circle.ben, circle.id, "Leaving the radiator on.")
    clock.advance(timedelta(minutes=1))
    last = answer(circle.cam, circle.id, "Rain on the bike shed.").json()
    assert last["revealed"] is True and last["waiting_on"] == []
    expected = [
        ("ana", "The quiet after the alarm."),
        ("ben", "Leaving the radiator on."),
        ("cam", "Rain on the bike shed."),
    ]
    assert said(last) == expected
    for api in (circle.ana, circle.ben, circle.cam):
        seen = today(api, circle.id)
        assert seen["revealed"] is True and said(seen) == expected and seen["can_nudge"] is False
        assert counts_nobody(seen)


def test_an_answer_is_bounded_cleaned_and_filtered(circle):
    assert answer(circle.ana, circle.id, "x" * (journal.ANSWER_MAX + 1)).status_code == 422
    r = answer(circle.ana, circle.id, "\n\n")
    assert r.status_code == 400 and r.json()["detail"]["code"] == "empty_answer"
    r = answer(circle.ana, circle.id, SLUR_STORY)
    assert r.status_code == 400 and r.json()["detail"]["code"] == "words_not_allowed"
    assert answer(circle.ana, circle.id, "x" * journal.ANSWER_MAX).status_code == 201


def test_a_block_hides_faces_and_answers_but_the_day_still_waits(circle):
    circle.ana.block(circle.ben.id)
    answer(circle.ana, circle.id, "Ana's.")
    # Ben isn't shown to Ana, but the day still waits for Ben: a block
    # mustn't open someone else's day early.
    after_cam = answer(circle.cam, circle.id, "Cam's.").json()
    assert faces(after_cam) == ["ben"] and after_cam["revealed"] is False
    anas = today(circle.ana, circle.id)
    assert faces(anas) == [] and anas["revealed"] is False
    answer(circle.ben, circle.id, "Ben's.")
    # Written on a still clock, so in no particular order here.
    assert sorted(b for _, b in said(today(circle.ana, circle.id))) == ["Ana's.", "Cam's."]
    assert sorted(b for _, b in said(today(circle.ben, circle.id))) == ["Ben's.", "Cam's."]
    assert sorted(b for _, b in said(today(circle.cam, circle.id))) == ["Ana's.", "Ben's.", "Cam's."]


# --- the circle's midnight: a day never stays sealed ---------------------------------------


def test_partial_answers_reveal_at_the_last_midnight(circle, clock, app, db):
    # Cam, the last to answer, is in Bloomington, the last of the three to
    # reach midnight; Ana in Delhi and Ben in Nairobi answer and Cam doesn't.
    for api, tz in ((circle.ana, DELHI), (circle.ben, NAIROBI), (circle.cam, BLOOMINGTON)):
        today(api, circle.id, tz)
    answer(circle.ana, circle.id, "Delhi's answer.", DELHI)
    clock.advance(timedelta(minutes=1))
    answer(circle.ben, circle.id, "Nairobi's answer.", NAIROBI)

    # Delhi and Nairobi are on the 10th; Bloomington is still on the 9th, and
    # the 9th waits for it.
    clock.set(BLOOMINGTON_MIDNIGHT - timedelta(seconds=1))
    assert today(circle.ana, circle.id, DELHI)["previous"] is None
    assert book(circle.ana)["days"] == []
    nine = today(circle.cam, circle.id, BLOOMINGTON)
    assert nine["question"]["day"] == "2026-06-09" and nine["open"] is True

    # Bloomington's midnight: the sweep opens it, with nobody asking.
    clock.set(BLOOMINGTON_MIDNIGHT)
    with app.state.sessionmaker() as s:
        assert questions.reveal_due(s, clock.now()) == 1
        s.commit()
    with db() as s:
        assert s.scalars(select(DayQuestion.revealed_at).where(DayQuestion.day == JUNE_9)).one() is not None
    expected = [("ana", "Delhi's answer."), ("ben", "Nairobi's answer.")]
    for api, tz in ((circle.ana, DELHI), (circle.ben, NAIROBI), (circle.cam, BLOOMINGTON)):
        prev = today(api, circle.id, tz)["previous"]
        assert prev["question"]["day"] == "2026-06-09" and said(prev) == expected
    # Cam's day is the 10th now: an answer goes to the 10th, never the 9th.
    late = answer(circle.cam, circle.id, "Too late for the 9th.", BLOOMINGTON).json()
    assert late["question"]["day"] == "2026-06-10"
    with db() as s:
        nine_q = s.scalars(select(DayQuestion).where(DayQuestion.day == JUNE_9)).one()
        assert sorted(a.body for a in questions.answers(s, nine_q)) == ["Delhi's answer.", "Nairobi's answer."]


def test_a_day_nobody_finished_reveals_at_midnight_even_if_nobody_asks(circle, clock, app):
    """No sweep and no request about that day: asking for anything later
    opens it, because who's left to wait for is worked out each time."""
    answer(circle.ana, circle.id, "Only me.")
    clock.set(datetime(2026, 6, 10, 4, 0, 1, tzinfo=timezone.utc))  # just past New York's midnight
    prev = today(circle.ben, circle.id)["previous"]
    assert said(prev) == [("ana", "Only me.")]


def test_the_oldest_days_open_whatever_anyone_s_zone(circle, clock, app, db):
    answer(circle.ana, circle.id, "Ten days ago.")
    clock.set(START + timedelta(days=10))
    with app.state.sessionmaker() as s:
        questions.reveal_due(s, clock.now())
        s.commit()
    with db() as s:
        assert all(q.revealed_at is not None for q in s.scalars(select(DayQuestion)).all())


def test_a_revealed_day_stays_revealed(circle, clock, db):
    """Someone flying west may be back on a day the circle has already read:
    it stays open, and they can't add to it now."""
    for api, tz in ((circle.ana, DELHI), (circle.ben, NAIROBI), (circle.cam, BLOOMINGTON)):
        today(api, circle.id, tz)
    answer(circle.ana, circle.id, "Delhi.", DELHI)
    answer(circle.ben, circle.id, "Nairobi.", NAIROBI)
    clock.set(BLOOMINGTON_MIDNIGHT + timedelta(minutes=1))
    assert today(circle.ana, circle.id, DELHI)["previous"] is not None  # opened
    # Cam lands in Honolulu (UTC-10): it's the evening of the 9th there.
    nine = today(circle.cam, circle.id, "Pacific/Honolulu")
    assert nine["question"]["day"] == "2026-06-09"
    assert nine["revealed"] is True and nine["open"] is False
    r = answer(circle.cam, circle.id, "Back on the 9th.", "Pacific/Honolulu")
    assert r.status_code == 409 and r.json()["detail"]["code"] == "question_closed"


def test_the_people_waited_for_are_those_here_by_that_day(circle, client, clock):
    answer(circle.ana, circle.id, "Ana's.")
    answer(circle.ben, circle.id, "Ben's.")
    # Cam leaves: no longer waited for, so the day opens.
    assert circle.cam.leave(circle.id).status_code in (200, 204)
    assert today(circle.ana, circle.id)["revealed"] is True
    # Dee joins the next day: not waited for on the 9th, and reads from the
    # day they joined.
    clock.set(START + timedelta(days=1))
    dee = make_user(client, "dee")
    dee.join(circle.invite_token)
    assert today(dee, circle.id)["previous"] is None
    assert book(dee)["days"] == []


def test_a_deleted_account_is_not_waited_for_and_its_answers_go(circle, db):
    answer(circle.ana, circle.id, "Ana's.")
    answer(circle.cam, circle.id, "Cam's.")
    assert circle.cam.delete_me().status_code == 204
    assert today(circle.ana, circle.id)["revealed"] is False  # still Ben
    answer(circle.ben, circle.id, "Ben's.")
    assert sorted(b for _, b in said(today(circle.ana, circle.id))) == ["Ana's.", "Ben's."]
    with db() as s:
        assert sorted(s.scalars(select(DayAnswer.body)).all()) == ["Ana's.", "Ben's."]


# --- kept in the book -------------------------------------------------------------------------


def test_each_day_is_kept_as_a_page_in_every_member_s_own_book(circle, clock, client):
    texts = []
    for day in range(3):
        q = today(circle.ana, circle.id)["question"]
        texts.append(q["text"])
        if day != 1:  # nobody answered the second day
            for api in (circle.ana, circle.ben, circle.cam):
                answer(api, circle.id, f"{api.name} day {day}.")
        clock.advance(timedelta(days=1))
    # Today's, sealed, isn't a page yet.
    answer(circle.ana, circle.id, "Still sealed.")
    for api in (circle.ana, circle.ben, circle.cam):
        page = book(api, limit=1)
        got = page["days"]
        while page["next_cursor"]:
            page = book(api, limit=1, cursor=page["next_cursor"])
            got += page["days"]
        assert [d["question"]["text"] for d in got] == [texts[2], texts[0]]
        assert [d["question"]["day"] for d in got] == ["2026-06-11", "2026-06-09"]
        assert all(d["circle"] == {"id": circle.id, "name": "floor 3"} for d in got)
        assert len(got[0]["answers"]) == 3
        assert "Still sealed." not in json.dumps(got)
        assert counts_nobody(got)
    # Leaving the circle takes its days out of your book.
    circle.cam.leave(circle.id)
    assert book(circle.cam)["days"] == []


# --- the nudge ----------------------------------------------------------------------------------


def test_a_nudge_needs_your_own_answer_first(circle):
    r = nudge(circle.cam, circle.id)
    assert r.status_code == 409 and r.json()["detail"]["code"] == "answer_first"


def test_one_tap_once_a_day_says_who_is_waiting_and_nothing_else(circle, db):
    mine = answer(circle.ana, circle.id, "Ana's.").json()
    assert mine["can_nudge"] is True and mine["nudged"] is False
    r = nudge(circle.ana, circle.id)
    assert r.status_code == 200, r.text
    assert r.json()["can_nudge"] is False and r.json()["nudged"] is True and counts_nobody(r.json())
    # Whether you nudged is yours: nobody else is told someone has.
    assert today(circle.ben, circle.id)["nudged"] is False
    assert nudges(db) == sorted([
        (circle.ben.id, "ana is still waiting on you"),
        (circle.cam.id, "ana is still waiting on you"),
    ])
    again = nudge(circle.ana, circle.id)
    assert again.status_code == 409 and again.json()["detail"]["code"] == "already_nudged"
    with db() as s:
        log = s.scalars(select(NotificationLog).where(NotificationLog.kind == "question_nudge")).first()
        assert log.circle_id == circle.id
        for word in ("Ana's.", "?"):
            assert word not in log.body


def test_nobody_hears_more_than_one_nudge_a_day_from_any_circle(circle, client, db):
    answer(circle.ana, circle.id, "Ana's.")
    answer(circle.ben, circle.id, "Ben's.")
    nudge(circle.ana, circle.id)
    assert nudges(db) == [(circle.cam.id, "ana is still waiting on you")]
    # Ben's tap, the same day: Cam has had today's.
    assert nudge(circle.ben, circle.id).status_code == 200
    assert nudges(db) == [(circle.cam.id, "ana is still waiting on you")]
    # Another circle Cam is in, the same day: still none.
    dee = make_user(client, "dee")
    other = dee.client.post("/circles", json={"name": "the band"}, headers=dee.h).json()
    circle.cam.join(other["invite_token"])
    answer(dee, other["id"], "Dee's.")
    assert nudge(dee, other["id"]).status_code == 200
    assert nudges(db) == [(circle.cam.id, "ana is still waiting on you")]
    with db() as s:
        assert [n.user_id for n in s.scalars(select(DayNudge)).all()] == [circle.cam.id]


def test_a_sender_deleting_their_account_doesn_t_free_the_day_for_another_nudge(circle, db):
    answer(circle.ana, circle.id, "Ana's.")
    answer(circle.ben, circle.id, "Ben's.")
    nudge(circle.ana, circle.id)
    assert circle.ana.delete_me().status_code == 204
    with db() as s:
        rows = s.scalars(select(DayNudge)).all()
        assert [(n.user_id, n.sender_id) for n in rows] == [(circle.cam.id, circle.cam.id)]  # Ana's name is gone
    assert nudge(circle.ben, circle.id).status_code == 200
    assert nudges(db) == [(circle.cam.id, "ana is still waiting on you")]  # Cam has had today's


def test_a_nudge_never_goes_at_night_across_a_block_or_to_someone_who_turned_it_off(circle, clock, client, db):
    dee = make_user(client, "dee")
    dee.join(circle.invite_token)
    eve = make_user(client, "eve")
    eve.join(circle.invite_token)
    today(dee, circle.id, "Asia/Tokyo")  # 00:00 on the 10th in Tokyo at START: their day isn't the 9th
    circle.cam.block(circle.ana.id)
    assert circle.ben.patch_settings(question_nudges_enabled=False).json()["question_nudges_enabled"] is False
    assert today(eve, circle.id)["question"]["day"] == "2026-06-09"
    answer(circle.ana, circle.id, "Ana's.")
    nudge(circle.ana, circle.id)
    assert nudges(db) == [(eve.id, "ana is still waiting on you")]


def test_a_nudge_at_night_is_never_sent_and_spends_nobody_s_day(circle, clock, db):
    clock.set(datetime(2026, 6, 10, 3, 30, tzinfo=timezone.utc))  # 23:30 in New York, still the 9th
    for api in (circle.ana, circle.ben, circle.cam):
        today(api, circle.id)
    answer(circle.ana, circle.id, "Late.")
    assert nudge(circle.ana, circle.id).status_code == 200
    assert nudges(db) == []
    with db() as s:
        assert s.scalars(select(DayNudge)).all() == []  # nobody's day was spent


def test_the_nudge_switch_is_on_until_turned_off(circle, client):
    me = circle.ana.client.get("/me", headers=circle.ana.h).json()
    assert me["question_nudges_enabled"] is True
    assert circle.ana.patch_settings(question_nudges_enabled=False).json()["question_nudges_enabled"] is False
    assert circle.ana.client.get("/me", headers=circle.ana.h).json()["question_nudges_enabled"] is False
    assert circle.ana.patch_settings(question_nudges_enabled=True).json()["question_nudges_enabled"] is True


def test_answering_and_reading_notify_nobody(circle, db):
    for api in (circle.ana, circle.ben, circle.cam):
        answer(api, circle.id, "quiet")
    today(circle.ana, circle.id)
    book(circle.ana)
    with db() as s:
        assert s.scalars(select(NotificationLog)).all() == []


# --- reports, the export, the database -----------------------------------------------------------


def test_a_day_s_answer_can_be_reported_once_it_can_be_read_and_taken_down(circle, db):
    answer(circle.ben, circle.id, "Something cruel.")
    with db() as s:
        aid = s.scalars(select(DayAnswer.id)).one()
    assert circle.ana.report(question_answer_id=aid, reason="cruel").status_code == 404  # sealed
    answer(circle.ana, circle.id, "Ana's.")
    answer(circle.cam, circle.id, "Cam's.")
    assert circle.ben.report(question_answer_id=aid, reason="mine").status_code == 404  # never your own
    r = circle.ana.report(question_answer_id=aid, reason="cruel")
    assert r.status_code == 201, r.text
    with db() as s:
        assert "Something cruel." in s.get(Report, r.json()["id"]).reason
        assert moderation.take_down_answer(s, aid, datetime.now(timezone.utc))
        s.commit()
    assert sorted(b for _, b in said(today(circle.cam, circle.id))) == ["Ana's.", "Cam's."]
    with db() as s:
        report = s.get(Report, r.json()["id"])
        assert report.resolved_at is not None and report.question_answer_id is None
