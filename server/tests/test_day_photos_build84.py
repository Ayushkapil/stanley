"""Build 84: every surface that shows a day shows all of it. The mosaic's
tile is a person's day and carries every photo of the entry, in order;
Held's kept entries already did (build 81). Nothing says how many."""
from __future__ import annotations

from datetime import datetime, timezone

from .conftest import NY, jpeg_bytes

UTC = timezone.utc
SUNDAY = datetime(2026, 6, 14, 12, 0, tzinfo=UTC)  # START's week (Tue 9 June)


def add(api, pid):
    files = {"file": ("photo.jpg", jpeg_bytes(), "image/jpeg")}
    r = api.client.post(f"/photos/{pid}/images", files=files, data={"tz": NY}, headers=api.h)
    assert r.status_code == 201, r.text
    return r.json()


def test_a_mosaic_tile_is_the_whole_day(circle, clock):
    pid = circle.ben.post_photo(caption="ben").json()["id"]
    add(circle.ben, pid)
    entry = add(circle.ben, pid)
    circle.cam.post_photo(caption="cam")
    clock.set(SUNDAY)
    tiles = circle.ana.feed().json()["mosaic"]["tiles"]
    # One tile per person's day, however many photos it holds.
    assert sorted(t["owner"]["display_name"] for t in tiles) == ["ben", "cam"]
    ben = next(t for t in tiles if t["owner"]["display_name"] == "ben")
    assert [i["id"] for i in ben["images"]] == [i["id"] for i in entry["images"]]
    assert ben["images"][0]["id"] == pid
    for image in ben["images"]:
        for link in (image["image"], image["thumb"]):
            got = circle.ana.client.get(link)
            assert got.status_code == 200
            assert got.content[:2] == b"\xff\xd8"
    cam = next(t for t in tiles if t["owner"]["display_name"] == "cam")
    assert len(cam["images"]) == 1


def test_a_mosaic_tile_counts_nothing(circle, clock):
    pid = circle.ben.post_photo().json()["id"]
    add(circle.ben, pid)
    clock.set(SUNDAY)
    tile = circle.ana.feed().json()["mosaic"]["tiles"][0]
    assert set(tile.keys()) == {"thumb", "image", "images", "caption", "owner"}
    for image in tile["images"]:
        assert set(image.keys()) == {"id", "image", "thumb"}
