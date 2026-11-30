"""Build 91: the pages in `ios/StanleyTests/PageFormatCases.json`, the same
ones the phone's `PageFormatTests` read, saved and read back here.

Each case has text an editor counts differently from Python: an emoji with
its variation selector, a combining accent (sent decomposed, as a keyboard
can), a family joined by zero-width joiners, and a mark or a photo starting
or ending right after each. A page the phone saves must come back with its
marks and its photos over exactly the same characters, and saving what came
back must change nothing."""
from __future__ import annotations

import json
from pathlib import Path

import pytest

from stanley.models import JournalPage

from .conftest import NY
from .test_journal_build52 import mine, write
from .test_page_photos import put

CASES = json.loads(
    (Path(__file__).resolve().parents[2] / "ios" / "StanleyTests" / "PageFormatCases.json").read_text("utf-8")
)["cases"]


def _named(pieces, ids):
    return [{"photo": ids[p["photo"]]} if "photo" in p else p for p in pieces]


def _page_with_photos(api, case):
    page = write(api, "x").json()
    names = sorted({p["photo"] for p in case["written"] if "photo" in p})
    ids = {name: put(api, page["id"]).json()["photos"][-1]["id"] for name in names}
    return page["id"], ids


def _scalars(pieces):
    """Pieces compared scalar by scalar: Python's == on str already is,
    but a list of code points says so in a failure."""
    return [{**p, "text": [hex(ord(c)) for c in p["text"]]} if "text" in p else p for p in pieces]


def _held_to(case, page, ids, db):
    body = case["body"]
    assert page["body"] == body
    assert [ord(c) for c in page["body"]] == [ord(c) for c in body]
    with db() as s:
        row = s.get(JournalPage, page["id"])
        marks = json.loads(row.marks) if row.marks else []
    assert marks == [m[:3] for m in case["marks"]]
    for kind, start, end, covered in case["marks"]:
        assert body[start:end] == covered, kind
    at = {p["id"]: p["at"] for p in page["photos"]}
    for name, (offset, before) in case["photos"].items():
        assert at[ids[name]] == offset, name
        assert body[:offset].endswith(before), name
    assert _scalars(page["pieces"]) == _scalars(_named(case["pieces"], ids))


@pytest.mark.parametrize("case", CASES, ids=[c["name"] for c in CASES])
def test_a_page_the_phone_saves_reads_back_over_the_same_characters(circle, db, case):
    api = circle.ana
    page_id, ids = _page_with_photos(api, case)
    r = api.client.patch(f"/me/journal/pages/{page_id}", json={"pieces": _named(case["pieces"], ids)}, headers=api.h)
    assert r.status_code == 200, r.text
    _held_to(case, r.json(), ids, db)
    _held_to(case, mine(api)[0], ids, db)


@pytest.mark.parametrize("case", CASES, ids=[c["name"] for c in CASES])
def test_the_server_reads_pieces_as_written_as_the_phone_makes_them_canonical(circle, db, case):
    """Pieces not yet made one (split where nothing changes, an accent
    still decomposed) come out as the phone's canonical form does."""
    api = circle.ana
    page_id, ids = _page_with_photos(api, case)
    written = []
    for p in _named(case["written"], ids):
        if "text" in p and len(p["text"]) > 1:  # a cut that marks nothing, mid-word
            cut = len(p["text"]) // 2
            written += [{**p, "text": p["text"][:cut]}, {**p, "text": p["text"][cut:]}]
        else:
            written.append(p)
    r = api.client.put("/me/journal/today", json={"pieces": written, "tz": NY}, headers=api.h)
    assert r.status_code == 200, r.text
    assert r.json()["id"] == page_id
    _held_to(case, r.json(), ids, db)


@pytest.mark.parametrize("case", CASES, ids=[c["name"] for c in CASES])
def test_saving_what_came_back_changes_nothing(circle, db, case):
    api = circle.ana
    page_id, ids = _page_with_photos(api, case)
    first = api.client.patch(f"/me/journal/pages/{page_id}", json={"pieces": _named(case["pieces"], ids)}, headers=api.h).json()
    with db() as s:
        row = s.get(JournalPage, page_id)
        kept = (row.body, row.ink, row.inks, row.marks)
    for _ in range(2):
        again = api.client.patch(f"/me/journal/pages/{page_id}", json={"pieces": first["pieces"]}, headers=api.h).json()
        assert _scalars(again["pieces"]) == _scalars(first["pieces"])
        assert [(p["id"], p["at"]) for p in again["photos"]] == [(p["id"], p["at"]) for p in first["photos"]]
        with db() as s:
            row = s.get(JournalPage, page_id)
            assert (row.body, row.ink, row.inks, row.marks) == kept
