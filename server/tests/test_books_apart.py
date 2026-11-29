"""Build 87: your own book and a circle's shared journal are separate
books.

The phone builds your own book ("Mine") from `GET /me/journal`, leaving
out every page marked shared, and a circle's ("Ours") from `GET
/circles/{id}/journal`. These tests hold the server's half: a page kept
private is in no response anyone else is sent, and in no circle's response
its writer is sent either; a circle's page always says it's shared, so the
phone can keep it out of the private book; and paging through either a
stretch at a time never comes upon the other's pages. (`ShelfTests` holds
the phone's half.)

The suite's clock starts on Tuesday 9 June 2026, 15:00 UTC."""
from __future__ import annotations

import json
import re
from datetime import timedelta

from starlette.routing import Route

from .conftest import make_user
from .test_journal_build52 import share, write

SECRET = "Only mine: the thing I told nobody, zqxjv."


def _get_routes(app):
    for route in app.routes:
        if isinstance(route, Route) and "GET" in (route.methods or ()):
            yield route.path


def _every_response(app, reader, values, skip=lambda path: False):
    """Every GET the reader can make, each path parameter filled in from
    `values`; a route with a parameter there's no value for is left out."""
    for path in _get_routes(app):
        if skip(path) or path.startswith("/blobs"):
            continue
        params = re.findall(r"{(\w+)(?::\w+)?}", path)
        if any(p not in values for p in params):
            continue
        url = re.sub(r"{(\w+)(?::\w+)?}", lambda m: values[m.group(1)], path)
        yield url, reader.client.get(url, headers=reader.h)


def test_a_private_page_is_in_no_response_anyone_else_is_sent(app, client, circle):
    page = write(circle.ana, SECRET).json()
    assert page["shared"] is False
    # Someone outside the circle, too.
    eve = make_user(client, "eve")
    values = {
        "circle_id": circle.id, "page_id": page["id"], "user_id": circle.ana.id,
        "member_id": circle.ana.id, "owner_id": circle.ana.id,
    }
    asked = 0
    for reader in (circle.ben, circle.cam, eve):
        for url, r in _every_response(app, reader, values):
            asked += 1
            assert SECRET not in r.text and page["id"] not in r.text, (reader.id, url)
    # The walk reached the circle's book and the page's own routes.
    assert asked > 30


def test_a_private_page_is_in_no_circle_response_its_writer_is_sent(app, circle):
    page = write(circle.ana, SECRET).json()
    values = {"circle_id": circle.id, "page_id": page["id"]}
    # Her own book is hers (`/me/...`); everything else is about a circle.
    for url, r in _every_response(app, circle.ana, values, skip=lambda path: path.startswith("/me")):
        assert SECRET not in r.text and page["id"] not in r.text, url
    assert circle.ana.client.get(f"/circles/{circle.id}/journal", headers=circle.ana.h).json() == {
        "days": [], "next_after": None,
    }


def test_a_circles_page_always_says_so_in_your_own(circle):
    """The private book is your pages that aren't shared: a page in the
    circle's book, or one shared with one person in it, says it is."""
    to_circle = write(circle.ana, "For the floor.", shared=True).json()
    mine = circle.ana.client.get("/me/journal", headers=circle.ana.h).json()["pages"]
    (got,) = mine
    assert (got["id"], got["shared"], got["circle_id"]) == (to_circle["id"], True, circle.id)
    to_ben = share(circle.ana, to_circle["id"], to=circle.ben.id).json()
    assert (to_ben["shared"], to_ben["recipient"]["id"]) == (True, circle.ben.id)
    # Taken back, it's private again: in her own book, out of the circle's.
    back = share(circle.ana, to_circle["id"], shared=False).json()
    assert (back["shared"], back["circle_id"], back["recipient"]) == (False, None, None)
    assert circle.ana.client.get(f"/circles/{circle.id}/journal", headers=circle.ana.h).json()["days"] == []


def test_paging_through_either_book_never_crosses_into_the_other(circle, clock):
    """Five days, private and shared in turn, and others writing too. A
    stretch of one day at a time through the circle's book comes upon only
    its pages; through her own, the pages that aren't shared are exactly
    the private ones, and every shared one says so."""
    private, shared = [], []
    for n in range(5):
        if n % 2 == 0:
            private.append(write(circle.ana, f"{SECRET} day {n}").json()["id"])
        else:
            shared.append(write(circle.ana, f"Ana's page for the floor, day {n}", shared=True).json()["id"])
        write(circle.ben, f"Ben's page, day {n}", shared=n % 2 == 0)
        clock.advance(timedelta(days=1))

    for reader in (circle.ana, circle.ben, circle.cam):
        seen, after = [], None
        for _ in range(20):
            params = {"limit": 1, **({"after": after} if after else {})}
            got = reader.client.get(f"/circles/{circle.id}/journal", params=params, headers=reader.h).json()
            seen += [
                page["id"]
                for day in got["days"]
                for spread in day["spreads"]
                for page in (spread["left"], spread["right"])
                if page
            ]
            if not (after := got["next_after"]):
                break
        assert not set(seen) & set(private)
        assert set(shared) <= set(seen)

    pages, after = [], None
    for _ in range(20):
        params = {"limit": 1, **({"after": after} if after else {})}
        got = circle.ana.client.get("/me/journal", params=params, headers=circle.ana.h).json()
        pages += got["pages"]
        if not (after := got["next_after"]):
            break
    assert [p["id"] for p in pages if not p["shared"]] == private
    assert [p["id"] for p in pages if p["shared"]] == shared
    # Ben's pages are in neither stretch of hers.
    assert all("Ben" not in p["body"] for p in pages)


# --- A page a day in each book (build 87) -----------------------------------------
#
# One page a day in each circle, as before; your own book is apart from
# that. Writing a shared page never stops you writing privately the same
# day, nor the other way round.


def test_a_shared_page_then_a_private_one_the_same_day(circle):
    """The sequence exactly: a page for the circle, then one kept to
    yourself, the same day. Both are there, each in its own book."""
    shared = write(circle.ana, "For the floor today.", shared=True)
    assert shared.status_code == 200, shared.text
    private = write(circle.ana, SECRET, shared=False)
    assert private.status_code == 200, private.text
    shared, private = shared.json(), private.json()
    assert shared["id"] != private["id"] and shared["day"] == private["day"]

    pages = circle.ana.client.get("/me/journal", headers=circle.ana.h).json()["pages"]
    assert {(p["id"], p["shared"], p["body"]) for p in pages} == {
        (shared["id"], True, "For the floor today."),
        (private["id"], False, SECRET),
    }
    (day,) = circle.ben.client.get(f"/circles/{circle.id}/journal", headers=circle.ben.h).json()["days"]
    assert [s["left"]["body"] for s in day["spreads"]] == ["For the floor today."]


def test_a_private_page_then_a_shared_one_the_same_day(circle):
    private = write(circle.ana, SECRET, shared=False).json()
    shared = write(circle.ana, "For the floor today.", shared=True).json()
    assert shared["id"] != private["id"]
    pages = circle.ana.client.get("/me/journal", headers=circle.ana.h).json()["pages"]
    assert {p["id"] for p in pages} == {private["id"], shared["id"]}


def test_writing_again_in_a_book_replaces_only_that_books_page(circle):
    shared = write(circle.ana, "For the floor.", shared=True).json()
    private = write(circle.ana, SECRET, shared=False).json()
    again = write(circle.ana, "For the floor, again.", shared=True).json()
    assert again["id"] == shared["id"] and again["body"] == "For the floor, again."
    mine_again = write(circle.ana, "Mine, again.", shared=False).json()
    assert mine_again["id"] == private["id"]
    pages = circle.ana.client.get("/me/journal", headers=circle.ana.h).json()["pages"]
    assert sorted(p["body"] for p in pages) == ["For the floor, again.", "Mine, again."]


def test_one_page_a_day_in_each_circle(circle):
    """A page for one person in the circle is the circle's page that day:
    writing to the whole circle after it moves it, it doesn't add one."""
    to_ben = write(circle.ana, "Ben, this one's yours.", shared=True, to=circle.ben.id).json()
    to_all = write(circle.ana, "For the floor.", shared=True).json()
    assert to_all["id"] == to_ben["id"] and to_all["recipient"] is None


def test_a_page_cant_be_moved_into_a_book_that_has_one_that_day(circle):
    shared = write(circle.ana, "For the floor.", shared=True).json()
    private = write(circle.ana, SECRET, shared=False).json()
    for page_id, to in ((shared["id"], False), (private["id"], True)):
        r = share(circle.ana, page_id, shared=to)
        assert r.status_code == 409 and r.json()["detail"]["code"] == "page_there", r.text
    # Nothing moved.
    pages = {p["id"]: p["shared"] for p in circle.ana.client.get("/me/journal", headers=circle.ana.h).json()["pages"]}
    assert pages == {shared["id"]: True, private["id"]: False}
    # With the private page gone, the shared one can come home.
    circle.ana.client.delete(f"/me/journal/pages/{private['id']}", headers=circle.ana.h)
    assert share(circle.ana, shared["id"], shared=False).json()["shared"] is False


def test_a_page_handed_back_isnt_lost_to_a_private_one(circle):
    """Ana leaves the circle with a page in its book and one kept to
    herself that day: both stay in her own book."""
    shared = write(circle.ana, "For the floor.", shared=True).json()
    private = write(circle.ana, SECRET, shared=False).json()
    r = circle.ana.client.post(f"/circles/{circle.id}/leave", headers=circle.ana.h)
    assert r.status_code in (200, 204), r.text
    pages = circle.ana.client.get("/me/journal", headers=circle.ana.h).json()["pages"]
    assert {(p["id"], p["shared"]) for p in pages} == {(shared["id"], False), (private["id"], False)}
    # Writing privately again that day rewrites the one that was hers all along.
    assert write(circle.ana, "Mine, again.", shared=False).json()["id"] == private["id"]


def test_a_phone_before_build_87_rewrites_the_page_it_knows(circle):
    """Builds before 87 send no `shared` for a rewrite: today's private
    page is the one rewritten, or else the one shared today."""
    shared = write(circle.ana, "For the floor.", shared=True).json()
    assert write(circle.ana, "For the floor, again.").json()["id"] == shared["id"]
    private = write(circle.ana, SECRET, shared=False).json()
    assert write(circle.ana, "Mine, again.").json()["id"] == private["id"]


def test_a_build_86_database_gets_a_page_a_day_in_each_book(tmp_path):
    """journal_pages as build 86 left it, one page a day in all (no `slot`,
    UNIQUE(owner_id, day)): rebuilt on startup, every page kept, a shared
    page in its circle's place and a private one in its writer's own."""
    from datetime import date, datetime, timezone

    import pytest
    from sqlalchemy import inspect, text
    from sqlalchemy.exc import IntegrityError
    from sqlalchemy.orm import Session

    from stanley.db import Base, ensure_schema, make_engine
    from stanley.models import Circle, JournalPage, PageHeart, User

    engine = make_engine(f"sqlite:///{tmp_path / 'old.db'}")
    Base.metadata.create_all(engine)
    with engine.begin() as conn:
        conn.execute(text("DROP TABLE page_hearts"))
        conn.execute(text("DROP TABLE journal_pages"))
        conn.execute(text("""
            CREATE TABLE journal_pages (
                id VARCHAR(32) NOT NULL, owner_id VARCHAR(32) NOT NULL, day DATE NOT NULL,
                body TEXT NOT NULL, ink VARCHAR(8) NOT NULL, inks TEXT, shared BOOLEAN DEFAULT 0 NOT NULL,
                circle_id VARCHAR(32), recipient_id VARCHAR(32),
                created_at DATETIME NOT NULL, updated_at DATETIME NOT NULL,
                PRIMARY KEY (id),
                CONSTRAINT uq_journal_page_day UNIQUE (owner_id, day),
                FOREIGN KEY(owner_id) REFERENCES users (id),
                FOREIGN KEY(circle_id) REFERENCES circles (id),
                FOREIGN KEY(recipient_id) REFERENCES users (id)
            )"""))
        conn.execute(text("CREATE INDEX ix_journal_pages_circle_day ON journal_pages (circle_id, day)"))
    Base.metadata.tables["page_hearts"].create(engine)

    now = datetime(2026, 6, 9, 15, tzinfo=timezone.utc)
    with Session(engine) as s:
        s.add_all([User(id="u1", display_name="ana", created_at=now), User(id="u2", display_name="ben", created_at=now)])
        s.flush()
        s.add(Circle(id="c1", name="floor", created_by="u1", created_at=now))
        s.commit()
    with engine.begin() as conn:
        for pid, day, shared, circle in (("p1", "2026-06-08", 1, "c1"), ("p2", "2026-06-09", 0, None)):
            conn.execute(text(
                "INSERT INTO journal_pages (id, owner_id, day, body, ink, shared, circle_id, created_at, updated_at)"
                " VALUES (:id, 'u1', :day, 'words', 'black', :shared, :circle, :t, :t)"
            ), {"id": pid, "day": day, "shared": shared, "circle": circle, "t": now})
        conn.execute(text("INSERT INTO page_hearts (page_id, user_id, created_at) VALUES ('p1', 'u2', :t)"), {"t": now})

    ensure_schema(engine)

    slots = [set(uc["column_names"]) for uc in inspect(engine).get_unique_constraints("journal_pages")]
    assert {"owner_id", "day", "slot"} in slots and {"owner_id", "day"} not in slots
    with Session(engine) as s:
        assert {(p.id, p.slot) for p in s.query(JournalPage)} == {("p1", "c1"), ("p2", "")}
        assert s.get(PageHeart, ("p1", "u2")) is not None
        # A circle's page beside the private one that day: allowed now.
        s.add(JournalPage(
            id="p3", owner_id="u1", day=date(2026, 6, 9), body="for the floor", ink="black",
            shared=True, circle_id="c1", slot="c1", created_at=now, updated_at=now,
        ))
        s.commit()
        # A second private one: still once.
        s.add(JournalPage(id="p4", owner_id="u1", day=date(2026, 6, 9), body="again", ink="black",
                          created_at=now, updated_at=now))
        with pytest.raises(IntegrityError):
            s.commit()
    # Startup again: nothing left to change.
    ensure_schema(engine)
    with Session(engine) as s:
        assert {p.id for p in s.query(JournalPage)} == {"p1", "p2", "p3"}


# --- The question's days are the circle's (build 87) -------------------------------


def test_a_day_youve_answered_waits_in_the_circles_book_with_only_your_answer(circle):
    """Before the day opens, `/me/questions` gives Ana her own answer, as a
    page waiting in the circle's book, and nothing of anyone else's: not
    their words, not their faces, not whether they've answered. Once it
    opens it's a day like any other, everyone's words in it."""
    from .test_daily_question_build85 import answer, book

    assert answer(circle.ana, circle.id, "Ana's answer, zqxjv.").status_code == 201
    assert answer(circle.ben, circle.id, "Ben's answer.").status_code == 201
    got = book(circle.ana)
    assert got["days"] == []
    (waiting,) = got["pending"]
    assert waiting["circle"]["id"] == circle.id
    assert waiting["answer"]["body"] == "Ana's answer, zqxjv."
    assert set(waiting) == {"circle", "question", "answer"}
    assert "Ben" not in json.dumps(got) and circle.ben.id not in json.dumps(got)
    # Nobody else is sent hers while it waits; Cam, who hasn't answered,
    # has nothing waiting.
    assert "zqxjv" not in json.dumps(book(circle.ben)) and book(circle.cam)["pending"] == []

    assert answer(circle.cam, circle.id, "Cam's answer.").status_code == 201
    got = book(circle.ana)
    assert got["pending"] == []
    (day,) = got["days"]
    assert sorted(a["body"] for a in day["answers"]) == ["Ana's answer, zqxjv.", "Ben's answer.", "Cam's answer."]
