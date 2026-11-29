"""Build 87: photos on a journal page.

A writer may put up to two photos on a page of their journal, as
illustrations. They're a different thing from the day's entry photos: they
belong to the page alone, never appear in Today, are never kept, never
fade, and are never a journal's cover. Whoever reads the page reads them
(its writer alone, or the circle, or the one person it's shared with), and
they go with the page. Stored as every photo is, with no EXIF.

The suite's clock starts on Tuesday 9 June 2026, 15:00 UTC."""
from __future__ import annotations

import io
import json
import sqlite3
import zipfile
from datetime import timedelta

from PIL import Image
from sqlalchemy import select

from stanley.models import PagePhoto

from .conftest import jpeg_bytes, make_user
from .test_books_apart import _every_response
from .test_journal_build52 import mine, ours, share, write


def put(api, page_id, image=None):
    return api.client.post(
        f"/me/journal/pages/{page_id}/photos",
        files={"file": ("p.jpg", image or jpeg_bytes(), "image/jpeg")},
        headers=api.h,
    )


def take_off(api, page_id, photo_id):
    return api.client.delete(f"/me/journal/pages/{page_id}/photos/{photo_id}", headers=api.h)


def keys(db):
    with db() as s:
        return {p.id: p.blob_key for p in s.scalars(select(PagePhoto)).all()}


def test_a_photo_goes_on_a_page_upright_with_no_exif(circle, client):
    page = write(circle.ana, "A good day.").json()
    r = put(circle.ana, page["id"], jpeg_bytes(with_exif=True))
    assert r.status_code == 201, r.text
    (photo,) = r.json()["photos"]
    assert "sig=" in photo["url"]
    assert (photo["width"], photo["height"]) == (640, 480)
    # A slight lean, never none and never much.
    assert 0.4 <= abs(photo["turn"]) <= 1.4
    got = client.get(photo["url"])
    assert got.status_code == 200
    img = Image.open(io.BytesIO(got.content))
    assert img.format == "JPEG" and len(img.getexif()) == 0
    # The page in the writer's own book carries it.
    assert mine(circle.ana)[0]["photos"][0]["id"] == photo["id"]


def test_a_page_takes_two_photos_and_refuses_a_third(circle):
    page = write(circle.ana, "Two pictures.").json()
    first = put(circle.ana, page["id"]).json()["photos"][0]
    assert len(put(circle.ana, page["id"]).json()["photos"]) == 2
    r = put(circle.ana, page["id"])
    assert r.status_code == 409 and r.json()["detail"]["code"] == "page_full"
    # Taking one off makes room again, in the place it left.
    after = take_off(circle.ana, page["id"], first["id"])
    assert after.status_code == 200 and len(after.json()["photos"]) == 1
    assert len(put(circle.ana, page["id"]).json()["photos"]) == 2


def test_only_the_writer_puts_photos_on_a_page_or_takes_them_off(circle):
    page = write(circle.ana, "Mine to illustrate.", shared=True).json()
    assert put(circle.ben, page["id"]).status_code == 404
    photo = put(circle.ana, page["id"]).json()["photos"][0]
    assert take_off(circle.ben, page["id"], photo["id"]).status_code == 404
    # And not through another of her pages, either.
    other = write(circle.ana, "Kept to myself.", shared=False).json()
    assert other["id"] != page["id"]
    assert take_off(circle.ana, other["id"], photo["id"]).status_code == 404


def test_a_private_pages_photo_is_in_no_response_anyone_else_is_sent(app, client, circle, db):
    page = write(circle.ana, "Only mine.").json()
    photo = put(circle.ana, page["id"]).json()["photos"][0]
    key = keys(db)[photo["id"]]
    eve = make_user(client, "eve")
    values = {
        "circle_id": circle.id, "page_id": page["id"], "user_id": circle.ana.id,
        "member_id": circle.ana.id, "owner_id": circle.ana.id, "photo_id": photo["id"],
    }
    for reader in (circle.ben, circle.cam, eve):
        for url, r in _every_response(app, reader, values):
            assert photo["id"] not in r.text and key not in r.text, (reader.id, url)


def test_a_shared_pages_photos_are_read_by_the_circle(circle):
    page = write(circle.ana, "For the floor.", shared=True).json()
    photo = put(circle.ana, page["id"]).json()["photos"][0]
    for reader in (circle.ben, circle.cam):
        (day,) = ours(reader, circle.id).json()["days"]
        pages = [s["left"] for s in day["spreads"]] + [s.get("right") for s in day["spreads"]] + day["singles"]
        (theirs,) = [p for p in pages if p and p["id"] == page["id"]]
        assert [p["id"] for p in theirs["photos"]] == [photo["id"]]
        assert "sig=" in theirs["photos"][0]["url"]
    # Taken back, they're hers alone again.
    share(circle.ana, page["id"], shared=False)
    assert photo["id"] not in ours(circle.ben, circle.id).text


def test_a_page_for_one_persons_photos_are_theirs_and_nobody_elses(circle):
    page = write(circle.ana, "For you, Ben.", shared=True, to=circle.ben.id).json()
    photo = put(circle.ana, page["id"]).json()["photos"][0]
    assert photo["id"] in ours(circle.ben, circle.id).text
    assert photo["id"] not in ours(circle.cam, circle.id).text


def test_a_page_photo_is_never_in_today_never_kept_and_never_a_cover(circle, db):
    page = write(circle.ana, "An illustration.", shared=True).json()
    photo = put(circle.ana, page["id"]).json()["photos"][0]
    key = keys(db)[photo["id"]]
    for reader in (circle.ana, circle.ben):
        for path in ("/feed/today", "/circles", "/me/anchored"):
            text = reader.client.get(path, headers=reader.h).text
            assert photo["id"] not in text and key not in text, (reader.id, path)
            assert "page-photos/" not in text, (reader.id, path)
        # Her own book carries the page, photo and all; its cover is never it.
        book = reader.client.get("/me/journal", headers=reader.h).json()
        assert book["cover_photo_id"] != photo["id"]
        assert "page-photos/" not in (book.get("cover_url") or "")
    # It has no id anything can keep, like or tell a story on.
    assert circle.ben.anchor(photo["id"]).status_code == 404
    r = circle.ben.client.post(f"/photos/{photo['id']}/like", headers=circle.ben.h)
    assert r.status_code == 404


def test_a_page_photo_never_fades(circle, clock, sweep):
    page = write(circle.ana, "Still here a month on.").json()
    photo = put(circle.ana, page["id"]).json()["photos"][0]
    for _ in range(30):
        clock.advance(timedelta(days=1))
        sweep()
    (kept,) = [p for p in mine(circle.ana) if p["id"] == page["id"]]
    assert [p["id"] for p in kept["photos"]] == [photo["id"]]


def test_a_page_torn_out_takes_its_photos_with_it(circle, app, db):
    page = write(circle.ana, "Torn out.").json()
    put(circle.ana, page["id"])
    put(circle.ana, page["id"])
    gone = keys(db)
    assert len(gone) == 2 and all(app.state.storage.exists(k) for k in gone.values())
    r = circle.ana.client.delete(f"/me/journal/pages/{page['id']}", headers=circle.ana.h)
    assert r.status_code == 204
    assert keys(db) == {}
    assert not any(app.state.storage.exists(k) for k in gone.values())


def test_taking_a_photo_off_deletes_its_file(circle, app, db):
    page = write(circle.ana, "Changed my mind.").json()
    photo = put(circle.ana, page["id"]).json()["photos"][0]
    key = keys(db)[photo["id"]]
    take_off(circle.ana, page["id"], photo["id"])
    assert not app.state.storage.exists(key)


def test_deleting_the_account_deletes_its_page_photos(circle, app, db):
    page = write(circle.ana, "Mine.", shared=True).json()
    put(circle.ana, page["id"])
    gone = keys(db)
    assert circle.ana.delete_me().status_code in (200, 204)
    assert keys(db) == {}
    assert not any(app.state.storage.exists(k) for k in gone.values())


def test_the_export_carries_a_pages_photos(circle):
    page = write(circle.ana, "In the archive.").json()
    put(circle.ana, page["id"])
    r = circle.ana.client.get("/me/export", headers=circle.ana.h)
    zf = zipfile.ZipFile(io.BytesIO(r.content))
    manifest = json.loads(zf.read("memories.json"))
    (entry,) = [p for p in manifest["journal"] if p["page"] == "In the archive."]
    (name,) = entry["photos"]
    assert name in zf.namelist() and name.endswith(".jpg")


def test_the_move_to_r2_counts_page_photos_as_wanted(circle, db, tmp_path):
    """Reconcile deletes from R2 what the database doesn't name; a page's
    photos must be named, or they'd go."""
    from scripts import move_photos_to_r2 as move

    page = write(circle.ana, "Named.").json()
    put(circle.ana, page["id"])
    wanted = set(keys(db).values())
    path = tmp_path / "copy.db"
    with db() as s:
        raw = s.connection().connection.driver_connection
        out = sqlite3.connect(path)
        raw.backup(out)
        out.close()
    assert wanted <= move.referenced_keys(path)
