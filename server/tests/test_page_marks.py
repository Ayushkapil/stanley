"""Build 91: marks on a journal page and photos placed in its words.

Marks (a heading line, bold, highlight) are ranges beside the plain `body`,
code point offsets into it; a photo's `at` is the same kind of offset. Old
pages, and old clients, are untouched."""
from __future__ import annotations

import io
import json
import zipfile

from sqlalchemy import select, text

from stanley.models import JournalPage, PagePhoto

from .conftest import NY
from .test_journal_build52 import mine, ours, share, write
from .test_page_photos import put

TEXT = "héllo 👋🏽 world"


def pieces_put(api, pieces, **extra):
    return api.client.put("/me/journal/today", json={"pieces": pieces, "tz": NY, **extra}, headers=api.h)


def pieces_patch(api, page_id, pieces):
    return api.client.patch(f"/me/journal/pages/{page_id}", json={"pieces": pieces}, headers=api.h)


def stored(db, page_id):
    with db() as s:
        row = s.get(JournalPage, page_id)
        return row.body, row.ink, row.inks, row.marks


def photo_ats(db, page_id):
    with db() as s:
        return {p.id: p.at for p in s.scalars(select(PagePhoto).where(PagePhoto.page_id == page_id)).all()}


def joined(page):
    return "".join(p["text"] for p in page["pieces"] if "text" in p)


# --- Old pages are unchanged ---------------------------------------------------------


def test_an_old_two_ink_page_reads_as_it_did(circle):
    r = circle.ana.client.put(
        "/me/journal/today",
        json={"body": "x", "runs": [{"ink": "black", "text": "Hello "}, {"ink": "violet", "text": "there"}], "tz": NY},
        headers=circle.ana.h,
    )
    page = mine(circle.ana)[0]
    assert (page["body"], page["ink"]) == ("Hello there", "black")
    assert page["runs"] == [{"ink": "black", "text": "Hello "}, {"ink": "violet", "text": "there"}]
    assert page["pieces"] == [{"ink": "black", "text": "Hello "}, {"ink": "violet", "text": "there"}]
    assert r.json()["pieces"] == page["pieces"]


def test_a_photo_put_on_from_the_menu_lands_after_the_last_word(circle):
    page = write(circle.ana, "Plain words.").json()
    out = put(circle.ana, page["id"]).json()
    photo = out["photos"][0]
    assert photo["at"] == len("Plain words.")
    assert out["pieces"] == [{"ink": "black", "text": "Plain words."}, {"photo": photo["id"]}]


def test_an_old_one_ink_page_with_a_photo_puts_it_first_unplaced(circle, db):
    page = write(circle.ana, "Plain words.").json()
    photo = put(circle.ana, page["id"]).json()["photos"][0]
    # As a page from before build 91 has it: no place.
    with db() as s:
        s.get(PagePhoto, photo["id"]).at = None
        s.commit()
    got = mine(circle.ana)[0]
    assert got["runs"] is None and got["body"] == "Plain words."
    assert got["photos"][0]["at"] is None
    assert got["pieces"] == [{"photo": photo["id"]}, {"ink": "black", "text": "Plain words."}]
    assert joined(got) == got["body"]


def test_an_old_database_gains_the_columns_and_keeps_its_pages(tmp_path):
    from datetime import datetime, timezone

    from sqlalchemy.orm import Session

    from stanley.db import Base, ensure_schema, make_engine
    from stanley.models import Circle, PagePhoto, User
    from stanley.routes.journal import page_pieces

    engine = make_engine(f"sqlite:///{tmp_path / 'old.db'}")
    Base.metadata.create_all(engine)
    with engine.begin() as conn:
        conn.execute(text("DROP TABLE page_photos"))
        conn.execute(text("ALTER TABLE journal_pages DROP COLUMN marks"))
        conn.execute(text("""
            CREATE TABLE page_photos (
                id VARCHAR(32) NOT NULL, page_id VARCHAR(32) NOT NULL, owner_id VARCHAR(32) NOT NULL,
                place INTEGER NOT NULL, turn INTEGER NOT NULL, blob_key VARCHAR(200) NOT NULL,
                width INTEGER NOT NULL, height INTEGER NOT NULL, created_at DATETIME NOT NULL,
                PRIMARY KEY (id), CONSTRAINT uq_page_photo_place UNIQUE (page_id, place)
            )"""))
    now = datetime(2026, 6, 9, 15, tzinfo=timezone.utc)
    body = f"{TEXT}\nline two"
    inks = json.dumps([["black", 6], ["violet", len(body) - 6]])
    with Session(engine) as s:
        s.add(User(id="u1", display_name="ana", created_at=now))
        s.commit()
    with engine.begin() as conn:
        conn.execute(text(
            "INSERT INTO journal_pages (id, owner_id, day, body, ink, inks, shared, slot, created_at, updated_at)"
            " VALUES ('p1', 'u1', '2026-06-09', :b, 'black', :i, 0, '', :t, :t)"
        ), {"b": body, "i": inks, "t": now})
        conn.execute(text(
            "INSERT INTO page_photos (id, page_id, owner_id, place, turn, blob_key, width, height, created_at)"
            " VALUES ('ph1', 'p1', 'u1', 0, 5, 'k', 10, 10, :t)"
        ), {"t": now})
    ensure_schema(engine)
    with Session(engine) as s:
        row = s.get(JournalPage, "p1")
        assert (row.body, row.ink, row.inks, row.marks) == (body, "black", inks, None)
        assert s.get(PagePhoto, "ph1").at is None
        out = page_pieces(s, row)
    assert out[0] == {"photo": "ph1"}
    assert "".join(p["text"] for p in out if "text" in p) == body
    assert not any(k in p for p in out for k in ("b", "hl", "h"))
    assert ensure_schema(engine) == []


# --- Pieces in -------------------------------------------------------------------------


def test_marks_are_stored_as_code_point_ranges_in_their_canonical_form(circle, db):
    # "héllo 👋🏽 world": the wave and its skin tone are two code points each one, UTF-16 would say 2+2.
    assert len(TEXT) == 14
    r = pieces_put(circle.ana, [
        {"ink": "black", "text": "héllo ", "b": True},
        {"ink": "black", "text": "👋🏽", "b": True, "hl": True},
        {"ink": "violet", "text": " world", "hl": True},
    ])
    assert r.status_code == 200, r.text
    page = r.json()
    assert page["body"] == TEXT and page["ink"] == "black"
    assert page["runs"] == [{"ink": "black", "text": "héllo 👋🏽"}, {"ink": "violet", "text": " world"}]
    body, ink, inks, marks = stored(db, page["id"])
    assert json.loads(inks) == [["black", 8], ["violet", 6]]
    # bold pieces touch and merge; highlight runs from the wave to the end.
    assert json.loads(marks) == [["b", 0, 8], ["hl", 6, 14]]
    assert TEXT[6:8] == "👋🏽" and TEXT[6:] == "👋🏽 world"
    assert joined(page) == TEXT
    assert page["pieces"] == [
        {"ink": "black", "text": "héllo ", "b": True},
        {"ink": "black", "text": "👋🏽", "b": True, "hl": True},
        {"ink": "violet", "text": " world", "hl": True},
    ]


def test_a_heading_is_taken_out_to_whole_lines_and_empty_ranges_go(circle, db):
    r = pieces_put(circle.ana, [
        {"ink": "black", "text": "one "},
        {"ink": "black", "text": "two", "h": True},
        {"ink": "black", "text": " three\nfour "},
        {"ink": "black", "text": "", "b": True},
    ])
    page = r.json()
    assert page["body"] == "one two three\nfour"
    assert json.loads(stored(db, page["id"])[3]) == [["h", 0, 13]]
    assert page["pieces"][0] == {"ink": "black", "text": "one two three", "h": True}
    assert joined(page) == page["body"]


def test_trimming_the_pages_ends_shifts_every_offset(circle, db):
    page = write(circle.ana, "Words").json()
    photo = put(circle.ana, page["id"]).json()["photos"][0]
    r = pieces_put(circle.ana, [
        {"ink": "black", "text": "  \n"},
        {"photo": photo["id"]},
        {"ink": "black", "text": "bo", "b": True},
        {"ink": "black", "text": "ld  ", "hl": True},
        {"ink": "black", "text": "  "},
    ])
    out = r.json()
    assert out["body"] == "bold"
    body, _, inks, marks = stored(db, out["id"])
    assert inks is None
    assert json.loads(marks) == [["b", 0, 2], ["hl", 2, 4]]
    assert photo_ats(db, out["id"]) == {photo["id"]: 0}
    assert out["pieces"] == [
        {"photo": photo["id"]},
        {"ink": "black", "text": "bo", "b": True},
        {"ink": "black", "text": "ld", "hl": True},
    ]


def test_photo_markers_place_photos_and_the_rest_come_unplaced(circle, db):
    page = write(circle.ana, "x").json()
    first = put(circle.ana, page["id"]).json()["photos"][0]
    second = put(circle.ana, page["id"]).json()["photos"][1]
    r = pieces_patch(circle.ana, page["id"], [
        {"ink": "black", "text": "héllo "},
        {"photo": first["id"]},
        {"photo": first["id"]},
        {"photo": "nope"},
        {"ink": "black", "text": "👋🏽"},
        {"photo": second["id"]},
    ])
    out = r.json()
    assert photo_ats(db, page["id"]) == {first["id"]: 6, second["id"]: 8}
    assert [p.get("photo") or p["text"] for p in out["pieces"]] == ["héllo ", first["id"], "👋🏽", second["id"]]
    assert {p["id"]: p["at"] for p in out["photos"]} == {first["id"]: 6, second["id"]: 8}
    # A request that names only one leaves the other unplaced.
    r = pieces_patch(circle.ana, page["id"], [{"ink": "black", "text": "héllo"}, {"photo": second["id"]}])
    assert photo_ats(db, page["id"]) == {first["id"]: None, second["id"]: 5}
    assert r.json()["pieces"][0] == {"photo": first["id"]}
    # A page's photo ids belong to the page: another page's are ignored.
    other = write(circle.ana, "other", shared=True).json()
    pieces_patch(circle.ana, other["id"], [{"ink": "black", "text": "other"}, {"photo": second["id"]}])
    assert photo_ats(db, page["id"])[second["id"]] == 5


def test_pieces_round_trip(circle):
    pieces = [
        {"ink": "violet", "text": "Title", "h": True},
        {"ink": "violet", "text": "\nsome "},
        {"ink": "black", "text": "bold", "b": True},
        {"ink": "black", "text": " and "},
        {"ink": "black", "text": "lit", "hl": True},
    ]
    page = pieces_put(circle.ana, pieces).json()
    assert page["pieces"] == pieces
    again = pieces_put(circle.ana, page["pieces"]).json()
    assert again["pieces"] == pieces and again["id"] == page["id"]


def test_pieces_take_precedence_and_an_empty_page_or_bad_ink_is_refused(circle):
    r = pieces_put(circle.ana, [{"ink": "black", "text": "from pieces"}], body="from body", ink="violet")
    assert r.json()["body"] == "from pieces" and r.json()["ink"] == "black"
    r = pieces_put(circle.ana, [{"ink": "black", "text": " \n "}])
    assert r.status_code == 400 and r.json()["detail"]["code"] == "empty_page"
    r = pieces_put(circle.ana, [{"ink": "mauve", "text": "x"}])
    assert r.status_code == 400 and r.json()["detail"]["code"] == "bad_ink"


# --- Old clients ------------------------------------------------------------------------


def test_an_old_client_leaves_marks_and_photos_alone_when_the_words_stand(circle, db):
    page = pieces_put(circle.ana, [{"ink": "black", "text": "Hello ", "b": True}, {"ink": "black", "text": "you"}]).json()
    photo = put(circle.ana, page["id"]).json()["photos"][0]
    pieces_patch(circle.ana, page["id"], [
        {"ink": "black", "text": "Hello ", "b": True}, {"photo": photo["id"]}, {"ink": "black", "text": "you"},
    ])
    marks = stored(db, page["id"])[3]
    assert json.loads(marks) == [["b", 0, 6]] and photo_ats(db, page["id"]) == {photo["id"]: 6}
    # Change Ink: only `ink`.
    r = circle.ana.client.patch(f"/me/journal/pages/{page['id']}", json={"ink": "violet"}, headers=circle.ana.h)
    assert r.status_code == 200
    assert stored(db, page["id"])[3] == marks and photo_ats(db, page["id"]) == {photo["id"]: 6}
    # The same words rewritten by PUT.
    write(circle.ana, "Hello you")
    assert stored(db, page["id"])[3] == marks and photo_ats(db, page["id"]) == {photo["id"]: 6}
    # New words: the marks have nothing to stand on; the photo goes back to the top.
    r = circle.ana.client.patch(f"/me/journal/pages/{page['id']}", json={"body": "Different"}, headers=circle.ana.h)
    assert stored(db, page["id"])[3] is None and photo_ats(db, page["id"]) == {photo["id"]: None}
    assert r.json()["pieces"] == [{"photo": photo["id"]}, {"ink": "black", "text": "Different"}]


def test_an_old_client_rewriting_by_put_clears_marks_when_the_words_change(circle, db):
    page = pieces_put(circle.ana, [{"ink": "black", "text": "Marked", "hl": True}]).json()
    write(circle.ana, "Other words")
    assert stored(db, page["id"])[3] is None


# --- Shared and exported -----------------------------------------------------------------


def test_the_circle_reads_marks_and_photo_markers(circle):
    page = pieces_put(circle.ana, [{"ink": "black", "text": "Hi ", "b": True}, {"ink": "violet", "text": "all"}], shared=True).json()
    photo = put(circle.ana, page["id"]).json()["photos"][0]
    pieces_patch(circle.ana, page["id"], [
        {"ink": "black", "text": "Hi ", "b": True}, {"photo": photo["id"]}, {"ink": "violet", "text": "all"},
    ])
    share(circle.ana, page["id"], shared=True)
    expected = [
        {"ink": "black", "text": "Hi ", "b": True}, {"photo": photo["id"]}, {"ink": "violet", "text": "all"},
    ]
    for reader in (circle.ana, circle.ben, circle.cam):
        (day,) = ours(reader, circle.id).json()["days"]
        pages = [s["left"] for s in day["spreads"]] + [s.get("right") for s in day["spreads"]] + day["singles"]
        (theirs,) = [p for p in pages if p and p["id"] == page["id"]]
        assert theirs["pieces"] == expected and theirs["body"] == "Hi all"
        assert theirs["photos"][0]["at"] == 3


def test_a_private_pages_marks_are_in_nothing_the_circle_is_sent(circle):
    pieces_put(circle.ana, [{"ink": "black", "text": "secret words", "b": True}])
    assert "secret" not in ours(circle.ben, circle.id).text


def test_the_export_carries_marks_and_where_photos_sit(circle):
    page = write(circle.ana, "In the archive.").json()
    photo = put(circle.ana, page["id"]).json()["photos"][0]
    pieces_patch(circle.ana, page["id"], [
        {"ink": "black", "text": "In ", "hl": True}, {"photo": photo["id"]}, {"ink": "black", "text": "the archive."},
    ])
    r = circle.ana.client.get("/me/export", headers=circle.ana.h)
    manifest = json.loads(zipfile.ZipFile(io.BytesIO(r.content)).read("memories.json"))
    (entry,) = [p for p in manifest["journal"] if p["page"] == "In the archive."]
    assert entry["marks"] == [["hl", 0, 3]]
    (name,) = entry["photos"]
    assert entry["photo_at"] == {name: 3}
    assert "code point" in manifest["journal_note"]
    # A page with none keeps its old shape.
    write(circle.ana, "Plain.", shared=True)
    manifest = json.loads(zipfile.ZipFile(io.BytesIO(circle.ana.client.get("/me/export", headers=circle.ana.h).content)).read("memories.json"))
    (plain,) = [p for p in manifest["journal"] if p["page"] == "Plain."]
    assert "marks" not in plain and "photo_at" not in plain
