# Stanley — test suite coverage

> Moved out of CLAUDE.md on 2026-11-17.

## Tests

**891 passing** (build 91) (`cd server && .venv/bin/python -m pytest`). Strong coverage of the
hard logic: physics (Hypothesis property tests across DST/timezones), full decay
lifecycle at exact boundaries, A1/A2, deletion cascades, block bidirectionality,
likes-no-count, Returned priority/dismiss/rest/tombstone, the circle's board
(a note each, newest first, edits in place, only your own to change or take
down, gone at the end of its author's day with or without the sweep, blocks
both ways, leaving takes yours, no counts, 200 characters, reporting with a
copy of its words, and the old single note moved across), shared
moments, mosaic windows, tags, milestones, auth hardening + SIWA, FK enforcement,
capture-race/orphan-blob safety, backups, nameless-vs-departed naming,
`new_account` on the first sign-in only (dev and Apple), Circle Posts
(`test_circle_posts.py`: off until asked for, the name and nothing else, never
the poster, only the circle posted to, blocks both ways, the retake quiet, a
refused post silent, a deleted account deaf, delivered after the response, a
failed push never failing the post), push (both notices
off until asked for, tokens registered, refused, moved between accounts and
removed on sign-out and deletion, delivery only after commit, a failed
delivery never failing the sweep, dead tokens dropped, the exact APNs
request and signed provider token, logging only without a key), renaming a
circle (organizer only), the Terms and Privacy pages (public, plain, the
same words as the app's, every numbered section present), account deletion
(nothing of the person left, a reported story stopping neither its photo's
deletion, its purge nor its author's account deletion), the app's safety
controls (your own blocks listed and never who blocked you, the owner alone
told whether deleting gives the day back, no reporting a story you couldn't
have read), report alerts (one fixed line after the commit, nothing without a
URL or for a refused report, a failing webhook never costing the report, the
URL never logged, and an autouse guard failing any test that would reach
ntfy), multiple circles
(the day, the gap and the redo per circle, the per-circle UNIQUE, Today and
capture follow the header and default to the first circle, a circle you're
not in refused rather than swapped, five and no more, gestures across your
circles, Held naming each circle, profiles and blocks across a shared
circle, one digest a day however many circles, and the build 16 database
rebuilt with its rows and references intact), the
World Today (PBS for the US and the unlocated, BBC elsewhere, a town's Google
feed and what isn't a town, one upserted row per edition, last-good-set on
failure, stale silence, fetch-when-due on request, the town cap and
forgetting, keyed by town not person, summaries kept or dropped per feed,
normalization, no key sent, a hostile or oversized feed refused), capture filters (the name kept, an
unknown one dropped without refusing the photo, purged on delete, exported),
commit-before-response (capture commits before the background original
store; every route's session is function-scoped), and the production audit
(`test_production.py`: rate limits per address and per person, Fly-Client-IP
trusted only on Fly, security headers everywhere, no CORS, docs hidden, a
bare 500, `/health` failing with the database, token refresh, control and
bidi characters dropped, blank stories refused, oversized fields refused,
bad time zones never kept, files judged by their bytes, decompression
bombs, the word filter on every field a circle reads and never on reports,
ordinary words passing, Today's pages adding up to the whole feed with
moments unsplit, a failing digest not undoing the sweep, an unknown zone not
stopping digests, the disk warning, VACUUM, each hot query's index, event
lines without anyone's words, Held's faces, the moderation tool, and 240
concurrent requests on a file database), and the journal (`test_journaling.py`:
an entry only its writer can reach, never in the feed beyond the owner's
flag, bounded, cleaned and filtered, fading with the photo unless its owner
held it, gone with a delete, a purge or a let-go; a reflection filed under
its writer's week, Sunday after midnight included, one a week, paged,
private, never fading, with only the writer's own surviving photos; the
the weekly question's routes gone since build 85 and its weeks still read
in the circle journal from the week you joined, nothing counted, blocks both
ways, reporting an old answer and taking it down, account deletion and
export, the writing rate limit, no notification, and the older database's
report column), the question of the day (`test_daily_question_build85.py`,
build 85: one a day the same for everyone; the day rolling over at each
person's own midnight in Bloomington, Nairobi and Delhi; no repeat within
the 120; faces only after answering, never a count, nobody's words before
the day opens; everything revealed at once on the last answer; partial
answers revealed at the last midnight, by the sweep and by any read; a
revealed day staying open and closed to late answers; who is waited for
(joined by that day, leaving, deleted accounts, blocks); each day kept as a
page in every member's book, paged, out of it once you leave; the nudge:
answer first, one tap a day, one a day for anyone across circles, never at
night, across a block or with the switch off, the switch on until turned
off, the words a name and nothing else; answering notifying nobody; bounds,
cleaning and the word filter; report and takedown), and letters to the circle (`test_circle_letters.py`: written, read
back and rewritten as one letter a month; what a member is told about the
month the same to the byte whoever else has written; cleaned, bounded and
filtered; sealed to the second and then open to everyone who was there,
whether they wrote or not; nothing in the payload but ids and words, no
name, id or time of anyone's; shown in id order, not the order written;
closed once open, the traveller's late letter refused; the reveal waiting
for the last midnight in the circle; the sweep opening them unasked, stamped
with the moment they opened; joining afterwards reads nothing; a block
hiding no letter; seven days and then deleted, a sealed one never; taking
your own back before and after; leaving taking a sealed letter and leaving
an opened one; account deletion; the export; a report only once readable,
keeping the words and the writer and telling the reporter nothing; the
operator's takedown; no notification; the months, and the older database's
column), and the journal as a book (`test_journal_book.py`: a page written
and read back; one a day, written again in place; the day the writer's own,
the zone remembered and a bad one refused; the book oldest first, a stretch
at a time; three inks and no others; cleaned, its lines kept; a blank page
refused; ten thousand characters kept and one past the guard refused; not
run past the word filter; an edit keeping its day, an ink changed alone, no
edit to blank; a page torn out and the day free again; nobody else reading,
changing or removing one; in nothing anyone else is sent; no sign-in, no
book; no notification; no field that counts; the journal named, renamed,
cleaned and bounded; the writing pace; account deletion; the export; the
older database's column; the day; and, build 50, a page in more than one
ink: each stretch kept where it was written and read back as text, one ink
meaning no stretches, stretches cleaned with only the page's ends trimmed
and same-ink neighbours joined, only the three inks, never blank, never
longer than any page, the day written again in one ink forgetting them, an
edit ink by ink, a change of ink or new words making it one ink, stretches
that don't fit the words let go, the export, and the older database's
column), and the shared journal (`test_shared_journal.py`: a private page
only in its writer's book; a shared one in the circle's and still in its
writer's; private to shared and back; only the writer shares; writing
again leaving a page where it was unless told; inks kept; sharing needing
a circle you're in, and the one on screen; the word filter on shared pages
and rewrites and not on private ones; two writers facing each other and
every member sent the same spreads; an odd one out alone and last, and no
day nobody wrote; pairing as a pure function that gives each writer every
other in turn; days a stretch at a time; reading from the day you joined;
a block hiding a page both ways and changing nobody else's book; a heart
shown to the writer as a face and to nobody else; one each, taken back by
a second tap; none on your own page or a private one; no field that
counts; taking a page back taking its hearts; leaving and being removed;
tearing a shared page out; account deletion; reporting, with the report
keeping how the page began; the operator's takedown leaving the page in
its writer's journal; no notification; no fading; the export; no sign-in,
no book; and the older database's columns).
The filter looks themselves are checked in a macOS harness, not in pytest.
The phone has unit tests since build 61 (`StanleyTests`: when to offer to
ask about notifications, six; since build 63 the suggestion over a new
page, six more; since build 64 the capture's daily prompt turning at
local midnight, four more; and a day written out and read back on the
phone's calendar, four more; since build 65 the answer sheet's rules,
eight more; since build 66 what VoiceOver says and taking a mark back,
five more; since build 69 the title's ink on a journal's field, six more;
since build 70 a crash report leaving with no identifier, one, and the
policy's notice, five; since build 72 the sheet's months, four;
since build 73 the link's words, one; since build 74 the countdown's
flight path, eleven; since build 76 the opened cover's words, four, and the
cover colours' inks, one; since build 77 the offline queue's owner, three, and the heart and
bookmark's rollback, five; since build 79 the photos kept on the phone,
six; eighty in all; since build 87 the two books, `ShelfTests` (the
books apart, a page a day in each, question days in Ours and a pending
day with only your answer), the placing of a page's photos,
`PagePlacementTests`, seven, and a page's weight, `PageWeightTests`,
six; since build 90 a book's month as a calendar, `MonthGridTests`,
eleven: weeks from the locale's first weekday, what a cell holds, nothing
before the first day or ahead of today, the months clamped to the first,
and what VoiceOver reads, the date and what the day holds, names never a
count, and that every day with something in it opens something, the
entry for a photograph with no page, the row for a mark alone); since
build 93 the shapes a blank page can begin in, `PageShapeTests`, six:
offered in the brief's order with the blank page last, a shape as
headings and the breaks under them and nothing else, nothing kept that
says which shape (the JSON holds `ink`, `text` and `h` alone), read back
from the editor as laid, and the cursor where the writing starts; since
build 95, in `WritingPromptTests`, two more: every suggestion fits its
one line at the default size, at its full size, on the narrowest iPhone
(measured with the hand, the arrow and the gap the page draws), and the
measure refuses a suggestion that wouldn't fit); since build 103 the
landing's page sized to what's on it, `PageFitTests`, eleven (the empty
day's four lines, a line more for a line more, never taller than the
room, scrolling only past it, two pages sharing the Duo's room, and
numbers that aren't numbers), and the flat dock's place, `DockRulesTests`,
eleven (its frame and each tab's slot from the system bar's, which way
it runs, where the names go, and nothing drawn when the bar isn't
found); 171 in all).
`tests/test_month_build90.py` (build 90, sixteen): each day's
photograph as the reader can still see it (public life or held, never
deleted, never across a block), a circle's newest, writers as faces as
the reader can read them, a month starting at the account or the day you
joined, members only, `bad_month`, no payload carrying a mark or a
count, and `GET /photos/{id}` opening a day's entry by the same rule
(held once faded, nothing across a block, deleted or outside the circle). `tests/test_page_marks.py` (build 91, fifteen) holds a page's
marks and where its photos sit: an old page (two inks, one ink, with
a photo) reads exactly as it did, its body, runs and photos untouched
and its photos unplaced; an older database gaining the columns with
its pages kept; marks stored as code-point ranges in their canonical form (a
heading widened to whole lines, empty ranges gone, offsets shifted by
trimming); photo markers placing photos, the rest unplaced; pieces
round-tripping; pieces winning over body, an empty page or a bad ink
refused; an old build leaving marks and placements alone when its
words stand, and clearing the marks when its rewrite changes them; a
photo put on from the menu landing after the last word; the circle
reading a shared page's marks, and a private page's in nothing it's
sent; the export carrying marks and `photo_at`.
The phone's `NoticeTapTests` (build 92, five) tap each kind of notice
from a background thread, as iOS may call the delegate: a page written to
you opens that page, a letter that letter, a nudge the question's circle,
and Circle Posts (like every notice with no data) opens Stanley as it was;
each opens and then calls iOS's completion on the main thread, in that
order (the crash of builds 57 to 91), and data that isn't whole opens
nothing in particular.
`tests/test_page_format.py` (build 91, twelve: three for each of four
pages) and the phone's `PageFormatTests` (six) read the same pages,
`ios/StanleyTests/PageFormatCases.json`: an emoji with its variation
selector, a combining accent written decomposed and one that stays two
scalars, a family of five scalars joined, and a mark or a photo starting
or ending right after each. On the phone, the editor's attributed words
(counted in UTF-16) save as exactly the fixture's pieces, scalar by
scalar, composed and with alike neighbours joined; counted in scalars
they put every mark and photo over the characters the server keeps them
over; and the server's pieces, opened and saved untouched, twice, change
nothing. On the server, those pieces store as the fixture's body, marks
and photo offsets, over the same characters; pieces cut mid-word and left
decomposed store the same; and saving what came back changes nothing.
`tests/test_rapid_logging.py` (build 96, nine) holds the three
marks of rapid logging: each kind stored as a whole line's range and
read back, a mark on part of a line taking the whole line, one to a line
and each line its own, a mark beside a heading and a highlight, an
unknown kind refused, no state stored or carried (a stray "done" is
ignored), an old phone's rewrite dropping them, the circle reading a
shared page's marks, and a range starting on a line break marking the
line after it. The shared fixture gained a logged page, read the same
by the phone's `PageFormatTests`.
`tests/test_books_apart.py` (build 87) holds the books apart: no
private page in any response anyone else is sent, nor in a circle
response its writer is sent; paging through either book never crossing;
a page a day in each book (a shared page then a private one the same
day, and the other way), a move into a book that has that day's page
refused, a page handed back never lost, a phone before 87, a build 86
database migrated; and an answered day waiting in the circle's book
with only your answer. `tests/test_page_photos.py` (build 87) holds a
page's photos: two and no third, no EXIF, the writer's alone to put on
or take off, read only by whoever reads the page, never in Today, never
kept, never a cover, never fading, gone with the page, the photo or the
account, in the export, counted by the R2 move. `tests/test_entries_build81.py` (build 81) holds the day's entry: a second entry refused, a third photo taken and a fourth refused, adding and removing within the day and both refused the next, the only photo not removable, the first's removal moving the next up, nobody else adding, `editable_today` the owner's alone, an old-shaped response still one photo in `urls`, no count on an entry, hearts and keeps on the entry and not a photo, every photo kept through purge or gone with the entry, the redo untouched by a removal, and the R2 reconcile naming every photo. `tests/test_day_photos_build84.py` (build 84) holds the mosaic's tile as the whole day: every photo of the entry in `images`, in order, the first again `thumb`/`image`, and no key on a tile that counts anything. `tests/test_moods.py` (build 65) holds
the mark on a day: today only, the person's own, in no shared response. `tests/test_local_days.py`
(build 64) holds every day a person lives as theirs in Bloomington, Delhi
and across a clock change. (`tests/test_writing_prompts.py`, build 63,
held the app's suggestions to the circle's questions word for word until
build 95 shortened them; it's deleted, and `WritingPromptTests` holds
them now.)
Untested by nature: real-device SIWA,
live APNs, concurrency under real load.

