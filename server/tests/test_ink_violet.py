"""Build 98: the second ink is "violet", not "blue". "blue" is still read
(old builds send it) and builds before 98, which only know "blue", are
sent "blue" wherever the page would say "violet"."""
from __future__ import annotations

import io
import json
import zipfile

from sqlalchemy import text

from stanley.db import ensure_schema, make_engine
from stanley.models import JournalPage

from .conftest import NY
from .test_journal_book import inked, write

OLD = {"User-Agent": "Stanley/97 CFNetwork/1 Darwin/1"}
NEW = {"User-Agent": "Stanley/98 CFNetwork/1 Darwin/1"}


def get_page(api, headers):
    r = api.client.get("/me/journal", headers={**api.h, **headers})
    assert r.status_code == 200, r.text
    return r.json()["pages"][0]


def test_blue_from_a_client_is_stored_and_read_as_violet(circle, db):
    page = write(circle.ana, "Rain.", ink="blue").json()
    assert page["ink"] == "violet"
    with db() as s:
        assert s.get(JournalPage, page["id"]).ink == "violet"
    page = inked(circle.ana, [("black", "Two "), ("blue", "inks.")]).json()
    assert page["runs"][1]["ink"] == "violet"
    with db() as s:
        assert json.loads(s.get(JournalPage, page["id"]).inks) == [["black", 4], ["violet", 5]]


def test_an_unknown_ink_is_still_refused(circle):
    r = write(circle.ana, "Rain.", ink="green")
    assert r.status_code == 400 and r.json()["detail"]["code"] == "bad_ink"


def test_a_build_before_98_reads_blue(circle):
    r = circle.ana.client.put(
        "/me/journal/today",
        json={"body": "Two inks.", "ink": "violet", "tz": NY,
              "runs": [{"ink": "black", "text": "Two "}, {"ink": "violet", "text": "inks."}]},
        headers={**circle.ana.h, **OLD},
    )
    assert r.status_code == 200, r.text
    # The response itself, read by the old build, is in its own word.
    assert r.json()["runs"] == [{"ink": "black", "text": "Two "}, {"ink": "blue", "text": "inks."}]
    old = get_page(circle.ana, OLD)
    assert old["runs"][1]["ink"] == "blue"
    assert old["pieces"][1]["ink"] == "blue"
    new = get_page(circle.ana, NEW)
    assert new["runs"][1]["ink"] == "violet" and new["pieces"][1]["ink"] == "violet"
    assert get_page(circle.ana, {})["runs"][1]["ink"] == "violet"


def test_a_build_before_98_reads_blue_for_one_ink_and_in_the_export(circle):
    write(circle.ana, "Plain.", ink="violet")
    assert get_page(circle.ana, OLD)["ink"] == "blue"
    assert get_page(circle.ana, OLD)["pieces"] == [{"ink": "blue", "text": "Plain."}]
    for headers, ink in ((OLD, "blue"), ({}, "violet")):
        r = circle.ana.client.get("/me/export", headers={**circle.ana.h, **headers})
        manifest = json.loads(zipfile.ZipFile(io.BytesIO(r.content)).read("memories.json"))
        assert manifest["journal"][0]["ink"] == ink


def test_the_export_inks_follow_the_asking_build(circle):
    inked(circle.ana, [("black", "Two "), ("violet", "inks.")])
    for headers, ink in ((OLD, "blue"), ({}, "violet")):
        r = circle.ana.client.get("/me/export", headers={**circle.ana.h, **headers})
        manifest = json.loads(zipfile.ZipFile(io.BytesIO(r.content)).read("memories.json"))
        assert manifest["journal"][0]["inks"] == [["black", 4], [ink, 5]]


def test_the_migration_renames_blue_once():
    engine = make_engine("sqlite://")
    with engine.begin() as conn:
        conn.execute(text(
            "CREATE TABLE journal_pages (id VARCHAR(32) PRIMARY KEY, owner_id VARCHAR(32), day DATE, "
            "body TEXT, ink VARCHAR(8), inks TEXT, created_at DATETIME, updated_at DATETIME)"
        ))
        conn.execute(text("INSERT INTO journal_pages (id, ink, inks) VALUES ('a', 'blue', '[[\"black\",3],[\"blue\",5]]')"))
        conn.execute(text("INSERT INTO journal_pages (id, ink, inks) VALUES ('b', 'black', NULL)"))
        conn.execute(text("INSERT INTO journal_pages (id, ink, inks) VALUES ('c', 'red', '[[\"red\",2],[\"black\",1]]')"))

    def rows():
        with engine.begin() as conn:
            return conn.execute(text("SELECT id, ink, inks FROM journal_pages ORDER BY id")).all()

    ensure_schema(engine)
    once = rows()
    assert once[0][1] == "violet" and json.loads(once[0][2]) == [["black", 3], ["violet", 5]]
    assert once[1] == ("b", "black", None)
    assert json.loads(once[2][2]) == [["red", 2], ["black", 1]]
    ensure_schema(engine)
    assert rows() == once
