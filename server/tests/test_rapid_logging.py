"""Build 96: rapid logging. Three marks at the start of a line (a filled
dot for a task, an open ring for an event, a dash for a note), stored in
the same ranges as a page's other marks. They're writing, not a system:
a line's mark is the only thing kept, nothing carries it to another day,
and nothing counts them."""
from __future__ import annotations

import json

from stanley.models import JournalPage

from .conftest import NY
from .test_journal_build52 import mine, ours, share, write


def put(api, pieces):
    return api.client.put("/me/journal/today", json={"pieces": pieces, "tz": NY}, headers=api.h)


def marks(db, page_id):
    with db() as s:
        raw = s.get(JournalPage, page_id).marks
        return json.loads(raw) if raw else None


def test_each_mark_is_a_whole_line_range_and_round_trips(circle, db):
    pieces = [
        {"ink": "black", "text": "Call Mum", "log": "dot"},
        {"ink": "black", "text": "\n"},
        {"ink": "violet", "text": "Rowing at six", "log": "ring"},
        {"ink": "violet", "text": "\n"},
        {"ink": "black", "text": "The light was low", "log": "dash"},
    ]
    r = put(circle.ana, pieces)
    assert r.status_code == 200, r.text
    page = r.json()
    assert page["body"] == "Call Mum\nRowing at six\nThe light was low"
    assert marks(db, page["id"]) == [["dot", 0, 8], ["ring", 9, 22], ["dash", 23, 40]]
    assert page["pieces"] == pieces
    assert put(circle.ana, page["pieces"]).json()["pieces"] == pieces


def test_a_mark_on_part_of_a_line_takes_the_whole_line(circle, db):
    page = put(circle.ana, [
        {"ink": "black", "text": "Buy "},
        {"ink": "black", "text": "milk", "log": "dot", "b": True},
        {"ink": "black", "text": " today\nnext"},
    ]).json()
    assert marks(db, page["id"]) == [["dot", 0, 14], ["b", 4, 8]]
    assert page["pieces"][0] == {"ink": "black", "text": "Buy ", "log": "dot"}


def test_one_mark_to_a_line_and_each_line_its_own(circle, db):
    # A range over two lines marks each; a second kind on a line wins.
    page = put(circle.ana, [
        {"ink": "black", "text": "one\ntwo", "log": "dash"},
        {"ink": "black", "text": " more", "log": "ring"},
        {"ink": "black", "text": "\n\nthree"},
    ]).json()
    assert page["body"] == "one\ntwo more\n\nthree"
    assert marks(db, page["id"]) == [["dash", 0, 3], ["ring", 4, 12]]


def test_a_mark_with_a_heading_and_a_highlight_on_one_line(circle, db):
    page = put(circle.ana, [
        {"ink": "black", "text": "Plans", "h": True, "log": "ring", "hl": True},
    ]).json()
    assert marks(db, page["id"]) == [["h", 0, 5], ["hl", 0, 5], ["ring", 0, 5]]
    assert page["pieces"] == [{"ink": "black", "text": "Plans", "h": True, "hl": True, "log": "ring"}]


def test_an_unknown_mark_is_refused(circle):
    r = put(circle.ana, [{"ink": "black", "text": "x", "log": "checkbox"}])
    assert r.status_code == 422


def test_a_mark_has_no_state_and_nothing_carries_it(circle, db):
    # The only thing stored is the range: no done, no due, no count, and a
    # stored mark is ignored if the words no longer reach it.
    page = put(circle.ana, [{"ink": "black", "text": "Task", "log": "dot"}]).json()
    with db() as s:
        row = s.get(JournalPage, page["id"])
        assert json.loads(row.marks) == [["dot", 0, 4]]
        row.marks = json.dumps([["dot", 0, 4], ["done", 0, 4], ["dot", 2, 99]])
        s.commit()
    assert mine(circle.ana)[0]["pieces"] == [{"ink": "black", "text": "Task", "log": "dot"}]


def test_an_old_client_rewriting_the_words_drops_the_marks(circle, db):
    page = put(circle.ana, [{"ink": "black", "text": "Task", "log": "dot"}]).json()
    write(circle.ana, "Task, rewritten")
    assert marks(db, page["id"]) is None


def test_the_circle_reads_a_shared_pages_marks(circle):
    page = put(circle.ana, [{"ink": "black", "text": "Dinner at Ruby's", "log": "ring"}]).json()
    share(circle.ana, page["id"], shared=True)
    (day,) = ours(circle.ben, circle.id).json()["days"]
    pages = [s["left"] for s in day["spreads"]] + [s.get("right") for s in day["spreads"]] + day["singles"]
    (theirs,) = [p for p in pages if p and p["id"] == page["id"]]
    assert theirs["pieces"] == [{"ink": "black", "text": "Dinner at Ruby's", "log": "ring"}]


def test_a_range_starting_on_a_line_break_marks_the_line_after_it(circle, db):
    # "\nthe light" carries a dash: the dash is the second line's, and the
    # first line keeps its own ring.
    page = put(circle.ana, [
        {"ink": "black", "text": "Rowing at six", "log": "ring"},
        {"ink": "black", "text": "\nthe light", "log": "dash"},
    ]).json()
    assert marks(db, page["id"]) == [["ring", 0, 13], ["dash", 14, 23]]
    assert page["pieces"] == [
        {"ink": "black", "text": "Rowing at six", "log": "ring"},
        {"ink": "black", "text": "\n"},
        {"ink": "black", "text": "the light", "log": "dash"},
    ]
