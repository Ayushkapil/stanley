"""A book's month as a calendar (build 90): `GET /me/month` and
`GET /circles/{id}/month`.

Each day carries the photograph the reader can still see (public life, or
held by them) and, in a circle's book, the faces of who wrote that day.
Nothing before the reader's first day, nothing across a block, no marks in
either payload, and nothing that counts."""
from __future__ import annotations

from datetime import timedelta

from .conftest import NY, make_user
from .test_journal_notices import write

JUNE = "2026-06"


def mine(api, month=JUNE):
    return api.client.get("/me/month", params={"month": month}, headers=api.h)


def ours(api, circle_id, month=JUNE):
    return api.client.get(f"/circles/{circle_id}/month", params={"month": month}, headers=api.h)


def by_day(body):
    return {d["day"]: d for d in body["days"]}


def test_my_month_has_my_photo_on_its_day(circle):
    pid = circle.ana.post_photo().json()["id"]
    circle.ben.post_photo()
    body = mine(circle.ana).json()
    assert body["month"] == JUNE
    assert body["first"] == "2026-06-09"
    days = by_day(body)
    assert list(days) == ["2026-06-09"]
    assert days["2026-06-09"]["photo_id"] == pid
    assert days["2026-06-09"]["photo_url"]


def test_another_month_is_empty(circle):
    circle.ana.post_photo()
    assert mine(circle.ana, "2026-07").json()["days"] == []


def test_a_faded_photo_nobody_kept_is_gone_and_a_held_one_stays(circle, clock, sweep):
    kept = circle.ana.post_photo().json()["id"]
    circle.ben.anchor(kept)
    circle.ben.post_photo()
    clock.advance(timedelta(hours=150))
    sweep()
    # Ana didn't keep her own: out of its public life, it's gone from her book.
    assert mine(circle.ana).json()["days"] == []
    # Ben kept hers; his own, unkept, has gone.
    days = by_day(ours(circle.ben, circle.id).json())
    assert days["2026-06-09"]["photo_id"] == kept


def test_a_deleted_photo_is_gone(circle, clock):
    pid = circle.ana.post_photo().json()["id"]
    clock.advance(timedelta(days=1))
    assert circle.ana.delete_photo(pid).status_code in (200, 204)
    assert mine(circle.ana).json()["days"] == []
    assert ours(circle.ben, circle.id).json()["days"] == []


def test_the_circles_month_has_the_newest_photo_of_the_day(circle, clock):
    circle.ana.post_photo()
    clock.advance(timedelta(minutes=5))
    later = circle.ben.post_photo().json()["id"]
    days = by_day(ours(circle.cam, circle.id).json())
    assert days["2026-06-09"]["photo_id"] == later


def test_nothing_crosses_a_block(circle, clock):
    own = circle.ana.post_photo().json()["id"]
    clock.advance(timedelta(minutes=5))
    circle.ben.post_photo()
    assert write(circle.ben, "a day", shared=True, circle=circle.id).status_code in (200, 201)
    assert circle.ana.block(circle.ben.id).status_code in (200, 201, 204)
    day = by_day(ours(circle.ana, circle.id).json())["2026-06-09"]
    assert day["photo_id"] == own
    assert day["writers"] == []
    # Nor the other way.
    day = by_day(ours(circle.ben, circle.id).json())["2026-06-09"]
    assert day["photo_id"] != own


def test_writers_are_faces_of_who_wrote_as_the_reader_can_read_it(circle, clock):
    assert write(circle.ben, "for everyone", shared=True, circle=circle.id).status_code in (200, 201)
    clock.advance(timedelta(minutes=5))
    assert write(circle.cam, "for ana", shared=True, to=circle.ana.id, circle=circle.id).status_code in (200, 201)
    assert write(circle.ana, "mine alone").status_code in (200, 201)

    def writers(api):
        day = by_day(ours(api, circle.id).json()).get("2026-06-09")
        return [w["id"] for w in day["writers"]] if day else []

    assert writers(circle.ana) == [circle.ben.id, circle.cam.id]
    assert writers(circle.cam) == [circle.ben.id, circle.cam.id]
    # A page for one person isn't Ben's to read; Ana's private page is no one's.
    assert writers(circle.ben) == [circle.ben.id]
    face = by_day(ours(circle.ana, circle.id).json())["2026-06-09"]["writers"][0]
    assert set(face) == {"id", "display_name", "avatar_url"}
    # No photo that day: a day with faces alone.
    assert by_day(ours(circle.ana, circle.id).json())["2026-06-09"]["photo_id"] is None


def test_a_circles_month_starts_the_day_you_joined(client, circle, clock):
    circle.ana.post_photo()
    assert write(circle.ana, "before you", shared=True, circle=circle.id).status_code in (200, 201)
    clock.advance(timedelta(days=2))
    dan = make_user(client, "dan")
    assert dan.join(circle.invite_token).status_code == 201
    body = ours(dan, circle.id).json()
    assert body["first"] == "2026-06-11"
    assert body["days"] == []
    assert ours(dan, circle.id, "2026-05").json()["days"] == []
    dan.post_photo(tz=NY)
    assert list(by_day(ours(dan, circle.id).json())) == ["2026-06-11"]


def test_your_own_month_starts_the_day_your_account_was_made(client, clock):
    clock.advance(timedelta(days=3))
    eve = make_user(client, "eve")
    assert mine(eve).json()["first"] == "2026-06-12"


def test_only_members_read_a_circles_month(client, circle):
    stranger = make_user(client, "stranger")
    assert stranger.client.post("/circles", json={"name": "elsewhere"}, headers=stranger.h).status_code == 201
    assert ours(stranger, circle.id).status_code == 404


def test_a_month_that_isnt_one_is_refused(circle):
    for bad in ("2026-13", "2026-6", "June", "2026-00", "1999-01"):
        assert mine(circle.ana, bad).status_code == 400, bad
        assert ours(circle.ana, circle.id, bad).status_code == 400, bad


def test_signed_out_is_refused(client, circle):
    assert client.get("/me/month", params={"month": JUNE}).status_code == 401


FORBIDDEN = ("count", "total", "number", "level", "mood", "score", "mark", "streak", "average", "author")


def _keys(node):
    if isinstance(node, dict):
        for key, value in node.items():
            yield key
            yield from _keys(value)
    elif isinstance(node, list):
        for value in node:
            yield from _keys(value)


def test_no_payload_counts_anything_or_carries_a_mark(circle):
    circle.ana.post_photo()
    circle.ana.client.put("/moods/2026-06-09", json={"level": 3, "tz": NY}, headers=circle.ana.h)
    write(circle.ben, "for everyone", shared=True, circle=circle.id)
    for body in (mine(circle.ana).json(), ours(circle.ana, circle.id).json(), ours(circle.ben, circle.id).json()):
        for key in _keys(body):
            assert not any(word in key for word in FORBIDDEN), key
        # The mark's number appears nowhere, not even as a value.
        for day in body["days"]:
            assert 3 not in day.values()


# A day with a photograph and no page opens that day's entry (build 90's
# follow-up: no day with something in it is inert).


def entry(api, photo_id):
    return api.client.get(f"/photos/{photo_id}", headers=api.h)


def test_a_days_entry_opens_for_whoever_the_calendar_showed_it_to(circle):
    pid = circle.ana.post_photo().json()["id"]
    for reader in (circle.ana, circle.ben):
        res = entry(reader, pid)
        assert res.status_code == 200
        body = res.json()
        assert body["id"] == pid
        assert body["urls"]["image"]
        # The feed's own payload: no count, nobody else's hold or heart.
        assert not any(k in body for k in ("anchors", "likes", "anchor_count", "like_count", "score"))


def test_a_faded_entry_opens_only_for_who_holds_it(circle, clock, sweep):
    pid = circle.ana.post_photo().json()["id"]
    circle.ben.anchor(pid)
    clock.advance(timedelta(hours=150))
    sweep()
    assert entry(circle.ben, pid).status_code == 200
    assert entry(circle.ana, pid).status_code == 404
    assert entry(circle.cam, pid).status_code == 404


def test_an_entry_is_out_of_reach_across_a_block_deleted_or_outside_the_circle(client, circle, clock):
    pid = circle.ana.post_photo().json()["id"]
    assert circle.ben.block(circle.ana.id).status_code in (200, 201, 204)
    assert entry(circle.ben, pid).status_code == 404
    stranger = make_user(client, "stranger")
    assert stranger.client.post("/circles", json={"name": "elsewhere"}, headers=stranger.h).status_code == 201
    assert entry(stranger, pid).status_code == 404
    clock.advance(timedelta(days=1))
    assert circle.ana.delete_photo(pid).status_code in (200, 204)
    assert entry(circle.cam, pid).status_code == 404
