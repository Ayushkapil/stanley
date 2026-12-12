# Stanley — feature reference (what is implemented and how)

> Moved out of CLAUDE.md on 2026-11-17 to keep session context small. Read the entry for the area you are touching; grep by feature name or build number. Append new per-build notes here, never in CLAUDE.md.

## Implemented and working

Backend and iOS unless noted. All guarded by the test suite where testable.

- **Quiet Warmth: the design language** (build 44, November 13, 2026, a
  product brief from Ayush; screenshots in `docs/quiet-warmth-build44/`).
  **This is how every screen looks now. Where an older section below
  describes the look differently (grained paper pages, prints on photo
  paper, tilted prints in Today, names and labels in a hand, double rules,
  the moods), this section wins;** those sections are kept for what the
  features do and why. Phone only: nothing on the server changed.
  - **One spectrum, three registers.** A photo gallery where you look at
    other people's photos (photos dominate, almost no chrome); a personal
    journal where you write (paper, a hand); a plain tool where you set
    things up or read the news (system type, iOS's own surfaces). The more
    personal the content, the more handmade; the more functional the
    screen, the more it's plain iOS. Photos are always the hero.
  - **Tokens.** Light: floor `#FAFAF7`, cards white with a 0.5pt `#E8E5E0`
    hairline and a 4pt shadow at 4%, words `#1A1A1A`, secondary `#8A8580`,
    accent `#5C5550`. Dark: floor true black, **no cards** (content sits
    on the black), photos with no border, frame or shadow, words
    `#F0EBE3`, secondary `#6B6560`, accent warm white. The inks are set at
    the root (`darkRoomInk()`, from `DarkRoom.ink`/`.quiet`/`.quietest` in
    `Shared/JournalColors.swift`). (Build 57 made the night's `#ABA294`,
    and build 67 the day's `#6F6A65`, 4.5:1 or more on every paper; see
    build 67.) **The two secondaries were the brief's
    and measured about 3.5:1 and 3.7:1**, under the 4.5:1 the HCI audit of
    build 32 had set; the brief's numbers were followed and this was said
    to Ayush.
  - **Three surfaces** (`Journal.swift`): `card(h:v:corner:)` (the white
    card; in the dark it draws nothing and drops its side padding, so the
    content is flush with the page's margin; it owns its padding for that
    reason), `creamPaper()` (cream, grained, **the same in the dark**, with
    dark ink and everything inside resolved as in daylight: only for what
    a person made by hand, a journal page, a letter, the day's slip;
    `onCream()` for things that draw their own paper, like an envelope),
    and `glass(in:)` (`.ultraThinMaterial` under white at 85% in light or
    8% in dark, a thin edge, no shadow: the heart-and-bookmark pill, the
    mention pills, the flash). `paperInsert`, `pastedFace`, `paperPage`
    and the page grain (`atmosphereWash` is flat now) are gone. The grain
    (`PaperGrainView`) is left on sticky notes in daylight, cream paper,
    circle-letter slips, and the World tab's page.
  - **Photos** (`asPrint(corner:tilt:)`, `PhotoCut.corner` = 8): 8pt
    corners everywhere; in light a 0.5pt hairline and a faint shadow; in
    dark nothing. Straight in Today. Tilted only in the Journal tab's kept
    photos, in light. The heart and the bookmark are 17pt glyphs sharing
    one glass pill in the photo's bottom-right corner (44pt-tall targets).
    Name and time sit under the photo in the system font, small and
    secondary (`PrintByline`).
  - **Type, three tiers, strictly.** *A hand* (`Font.hand`, Noteworthy)
    only for a person's own words: your caption on **your own** photo (a
    caption on anyone else's is plain `.body`: `PhotoCard`, `MemoryCard`,
    `HeldViewer`, `PhotoStoriesView` all ask whose it is), the "What do you
    remember?" field, sticky notes, journal entries and reflections,
    letters, answers to the week's question, and the Journal tab's
    headings. *Serif* only in the World tab and for the circle's question
    (`questionType()`, serif italic). *System* for everything else, SF
    Rounded for page and section names and written-out buttons
    (`Font.pageTitle`, `.sectionTitle`, `wordButton()`), with
    `quietLabel()` (footnote, secondary) where most small capitals were.
    Small capitals (`smallCaps`) remain on mastheads' datelines, Settings'
    section heads and the World tab.
  - **Mastheads** (`JournalMasthead`): the name in SF Rounded medium
    (Today's is the circle's name; the Journal tab's is in a hand,
    `hand: true`), the dateline in small capitals, **one hairline** (the
    double rule is gone everywhere but the World tab). `JournalSectionHead`
    is a quiet label over a rounded (or hand) name, no rules. Day marks
    in Today are rounded, with no rule, and entries are divided by room,
    not a rule.
  - **The Journal tab** (the second tab; it was **Held**, with a bookmark;
    `MemoriesView`, internal names unchanged): the person's own space.
    Sunday evening's "How was your week?" card (moved from the You tab),
    letters written to you (the sealed-letter envelopes, on cream paper in
    both modes, side by side on the Duo's inner display), what you've
    kept, a page per friend, then **Pages** (your weekly reflections on
    cream paper, moved from the foot of the You tab; two to a line on the
    inner display) and **Questions** (this week's question in serif with
    your answer in a hand, opening the circle journal). The brief also
    named "morning pages" and "prompts"; neither exists as a feature, so
    Pages is the reflections and Questions is the circle's question. Not
    asked about as a product decision; move them back if that's wrong.
    **Superseded in build 45, and again in 46: the Journal tab is the
    journal's pages** (the next two sections).
  - **The You tab**: a card with your photo, your name in SF Rounded, your
    username and words in system type (the bookplate in a double rule is
    gone); the circle as overlapping faces with system names; milestones
    as cards; Held as small straight photos. Reflections are no longer
    here, and since build 45 neither is the sealed-letters compose row
    (it's on the Letters page under the journal's cover).
  - **Settings** is plain iOS: the system's large title and grouped rows,
    no masthead, no paper. **Appearance** is one segmented control,
    **Light | Dark | Rain**, and a **Match iPhone** switch (on by default:
    light or dark as the phone is; choosing a look turns it off, and
    turning it off holds what's showing). `Look` (in `Atmosphere.swift`)
    maps the three onto the two stored keys: `stanley.appearance`
    (system/light/dark) and `stanley.atmosphere` (`auto`, the plain
    palette, or `rain`). Rain is the rain palette in whichever of light
    or dark the phone is in. The switch isn't in the brief, which asked
    for the three options and for the phone's setting to be the default;
    it's how the default is got back to.
  - **Atmospheres: two palettes, down from six** (`AtmospherePalette.swift`:
    `.plain`, stored as `auto`, and `.rain`). Spring, Warm, Fall and Cool
    are deleted; a phone that had one reads as plain. `Palette` gained
    `edge` (a card's or photo's hairline). The widget reads the same
    palettes.
  - **Sticky notes**: warm cream with the author's tone at 15% in light;
    in dark a step up from black (`NotePaper.board`, `#1D1C1A`), edged
    faintly, warm white words, no grain (they were lamplit paper). The
    blank note is the same paper, no longer yellow. Tape stays. Cancel and
    Done on a note being written are SF Rounded.
  - **Capture**: the photo is the hero, cut as in Today with nothing round
    it; the place and "Who was there?" in system type; the caption in a
    hand with the placeholder "In your words…"; Take photo and Post full
    width in the accent, SF Rounded (`WideButton`, 20pt corners).
  - **Removed: the four photo filters** (Mono, Grain, Dusk, Clean).
    `PhotoFilters.swift` is deleted; `PhotoRender.swift` keeps what capture
    still needs (`PhotoRenderer`: upright, preview, crop to the frame). A
    photo posts as it was taken, cropped to its frame. The server still
    stores and returns `photos.filter` for photos older builds posted, and
    the offline queue still sends the name on a capture an older build
    queued (the look is in its pixels); nothing new sends one.
  - **Removed: rest-a-memory.** No Rest on the Returned card (Dismiss
    only), no swipe or menu in the Journal tab, no Rested page, no moon.
    **The server is unchanged**: `/memories/{id}/rest` and `/memories/rested`
    still answer for builds up to 43, and a memory someone rested before
    still never resurfaces, with no way in this build to undo that. Left
    so on purpose (un-resting everything would bring back what people
    asked never to see); delete the `rests` rows if it should be otherwise.
  - **Motion**: transitions at 0.25 to 0.3s, springs at damping 0.85;
    photos fade in over 0.25s; **tab switches are instant** (`tabFade` is
    gone); the double-tap heart is one white heart that grows and fades
    (`HeartBurst`'s four small hearts are gone); the parallax, the shimmer
    and the pull-to-refresh sun are as they were; the flip clock keeps its
    0.3s flip and its hand-lettered labels (the brief said to keep its
    design).
  - **Fixed on the way.** A tap on the Today tab while scrolled far down
    no longer stops short or springs back: Today's own `scrollPosition`
    is moved to the masthead with the proxy (`onTabTap(position:)`), and
    if the animated scroll hasn't arrived after 0.38s it's finished
    without one (seen on iOS 26.5). The sealed-letter envelope's flap was
    a hole the page showed through (`EnvelopeShape` filled as one path);
    the front is filled as a rectangle and the shape only stroked.
  - **Kept, against the brief's "glass tab bar"**: the tab bar still sits
    on the page's floor with nothing scrolling under it (`SolidTabBar`,
    builds 31 and 39). It is the system's glass bar; letting photos
    scroll under it is what lost the selected tab's ink twice.
  - **The widget is in the same look** (a second pass the same day,
    `WidgetViews.swift`): the flat floor instead of grained paper, photos
    straight with 6pt corners and nothing round them (a hairline and faint
    shadow on the page), and SF Rounded for the circle's name, the
    countdown's words, the names under photos and the status line. A hand
    is left only where someone wrote: the day's slip and a note from the
    board. The clock keeps its cards and hand-lettered labels, and build
    41's ink strengths are as they were. Seen in the Debug gallery
    (`STANLEY_WIDGET_GALLERY=1`), light and dark, not on a Home Screen.
  - **Also fixed in that second pass.** Envelopes were brighter than the
    letter beside them in the dark: anything drawn `onCream()` resolves as
    daylight, so an envelope filling itself with `Cream.paper` got the
    daylight cream; they ask for `Cream.paper(colorScheme)` now. Setup's
    step dots (and "Choose a photo") came out the system's blue from the
    second step on, where `Color.accentColor` had lost the tint; they use
    the palette's accent outright.
  - **Checked on the iPhone 17 Pro simulator**, light and dark, against
    the screenshot circle: Today (top, photos, own photo with the journal
    slip, empty, day marks), writing a note, capture before and after the
    shutter and a real post, the Journal tab top to bottom, You top and
    foot, World, Settings, Rain in both modes, the answers sheet, the
    circle journal, the circle-letter writing sheet, opened circle letters
    (server clock moved to December), the stories sheet, a member's
    profile, the sealed-letter reader and compose sheets, and the widget
    gallery. In light only: the opened held photo (it's black in either
    mode), and the double-tap heart, caught mid-fade in a frame (one white
    heart, no burst). **On a fresh install on the iPhone 17 simulator**,
    light and dark: onboarding's first and last pages, setup's name step,
    and the circle gate; setup's other three steps in light. **On the
    Duo's cover display**: Today, Journal and You in light, Today in dark.
    **Not seen:** a real phone, the Duo's inner display (the simulator
    can't unfold), VoiceOver, Dynamic Type at large sizes, and the widget
    on a real Home Screen.
  - **Two layout fixes after it** (the same day, from what the second
    pass saw). **Setup** (`SetupView`): the step scrolls, Continue is
    pinned at the foot above the keyboard, and **Skip is in the navigation
    bar** (trailing; not on the name step). As one fixed column, the bio
    step was taller than the room the keyboard left on an iPhone 17: Skip
    was under the keyboard and the back button over the step dots. **The
    Duo's cover**: the note row on Today and the faces row on You drew
    past their edges with no limit (`scrollClipDisabled`, for the tape,
    shadows and rings) and ran on under the side dock. They're
    `bleedsToMargin()` now (`Layout.swift`): still unclipped up and down,
    but masked sideways at the page's 20pt margin, which on an ordinary
    iPhone is the screen's edge, so nothing changes there. Checked on the
    iPhone 17 simulator (the username and bio steps, light and dark) and
    the Duo's cover (Today and You, light).
  - **Stale because of this:** every App Store screenshot in
    `ios/AppStoreScreenshots/` and the plan in `APP_STORE_METADATA.md`
    (whose description lost its filters sentence).

- **The circle's question of the day** (build 85, November 29, 2026, a
  product brief from Ayush, "Replace the weekly question with a daily one";
  the locked rule is in CLAUDE.md). One question a day per circle
  (`day_questions`, unique on circle and day, chosen the first time anyone
  asks; `journal.DAILY_QUESTIONS`, 120: the weekly forty reworded for a day
  and eighty new, no repeat within 120 days; the weekly `QUESTIONS` kept).
  Each person's day is their own: the phone sends `tz` (`LocalDay`), and
  the server works the day out with `journal.local_day`.
  - **Answering** (`POST /circles/{id}/question/answer`, 201): once, up to
    300 characters (`ANSWER_MAX`), cleaned, word-filtered, rate-limited
    with the journal; `empty_answer`, `already_answered`, `question_closed`
    (the day has already opened). `day_answers`, unique on question and
    person.
  - **Waiting** (`GET /circles/{id}/question?tz=`): `{question, answer,
    open, revealed, waiting_on, can_nudge, answers, previous}`. After
    answering, `waiting_on` is faces of who is still to answer (never you,
    never across a block); before answering it is empty and nobody's words
    are sent. `previous` is yesterday's day once it has opened.
  - **Revealing** (`questions.py`): a day opens when nobody who could still
    answer is left, so at the last answer, or at the last midnight among
    the members still waited for (Ayush's answer). Who is waited for:
    members, live accounts, who had joined by that day on their own
    calendar, whose own day hasn't passed it; across a block too. Sticky
    (`revealed_at`). The sweep's `questions.reveal_due` opens days nobody
    asks about (days three or more behind UTC's are opened outright).
  - **The book** (`GET /me/questions?limit&cursor`): every opened day of
    every circle you're in, from the day you joined, newest first, as
    `{circle, question, answers}`; on the phone a `.question` page.
    Build 85 put it in Mine (Ayush's answer then: each member's own
    book); **since build 87 it's in Ours**, the circle's book (below).
    Leaving a circle takes its days out.
  - **The nudge** (`POST /circles/{id}/question/nudge`; §10 N8): after
    answering, one tap a day in each circle (`answer_first`,
    `already_nudged`), "{name} is still waiting on you" to those not yet
    answered whose day is still that day; one a day for anyone from any
    circle (`day_nudges`, unique on person and day, `ON CONFLICT DO
    NOTHING`); never 23:00 to 08:00 where they are, across a block, or
    with Nudges off (`users.question_nudges`, on until turned off;
    `question_nudges_enabled` on `/me` and `PATCH /me/settings`). Kind
    `question_nudge`; a tap opens Today. The payload's `nudged` says only
    whether *you* nudged today (never who else has), so the slip can say
    "Nudged." where the button was.
  - **Safety and leaving**: an opened answer can be reported
    (`question_answer_id`, never your own, never sealed, never across a
    block) and taken down (`moderation.take_down_answer`); the export
    carries `day_answers`; deleting an account deletes its answers and
    the nudges sent to it; nudges it sent stay, re-pointed off its id, so
    a recipient's one nudge a day isn't freed for a second; `integrity_check.py` counts answers of deleted accounts.
  - **The weekly routes** (`/prompt`, `/prompt/respond`,
    `/prompt/responses`) answer 404; the weeks already answered are still
    read at `GET /circles/{id}/prompts`.
  - **iOS**: `QuestionSlip` on Today (the question, your answer, faces, a
    quiet Nudge, then "Nudged."), `DayAnswersSheet` (every answer in the hand, on one
    page), the Nudges switch in Settings → Quiet, push routing, and
    `Haptics.nudged()`. The Privacy Policy changed (dated November 29,
    2026). Tests: `test_daily_question_build85.py`.

- **The question of the day, finished on the phone** (build 86, November
  29, 2026; the four items build 85 left open). Phone, plus one server
  script.
  - **Reporting from the book**: a question page's long-press menu has
    "Report {name}'s Answer", or "Report an Answer" with a name for each
    answer when there are several. Every answer that day except the
    reader's own is listed, not only the ones on the part of the page
    showing. It opens the `ReportSheet` (`.dayAnswer`) Today's sheet
    already used. The code is `PageMenu` in `BookPages.swift`
    (`BookActions.myId`, `reportAnswer`) and `BookView.reportingAnswer`.
  - **A nudge while Today is open** refreshes the circle's question.
    `Push.willPresent` hands a `question_day` notice to
    `Push.onQuestionNotice`, and `StanleyApp` reloads the question if
    the notice is for the circle on screen.
  - **"Week" wording**: the Circle Journal's subtitle is now "The
    questions from when there was one a week, and what everyone said",
    and its empty text points to your journal. About's how-it-works
    line describes the question of the day. The `already_answered`
    and `question_closed` errors now say "today", and `answer_first`
    and `already_nudged` have their own words. The crash trail had no
    weekly words; it gains "nudged the circle" and "read the day's
    answers" (`Trail.swift`).
  - **Screenshots seed** (`server/scripts/seed_screenshots.py`): seeds
    yesterday's question (opened, eight answers) and today's (sealed,
    three answered, so the slip shows faces and a Nudge), plus one old
    week for the Circle Journal. Checked through the API and on the
    iPhone 17 Pro simulator as Maya: the report menu, the report sheet
    (cancelled), and the Circle Journal.

- **Two separate books** (build 87, November 29, 2026; the Journal brief
  "Three changes to the Journal", part 1, a bug). Phone only; no server
  change but a docstring and tests.
  - **What was wrong**: a page shared with a circle, or with one person,
    was in its writer's own book as well as the circle's (build 51's
    "still in its writer's own book"). Turning back through Mine came
    upon the pages of Ours among the private ones. And opening a circle's
    cover before its shared journal had loaded (`sharedAvailable` still
    false) opened your own book under the circle's cover. **No private
    page was ever sent to anyone**: `GET /circles/{id}/journal` selects
    only `shared` rows, and `/me/journal` only the caller's own; it was
    all on the writer's own phone.
  - **Now**: Mine is built from the pages that aren't shared
    (`Shelf.mine` in `Shelf.swift`, used by `BookBuilder.build`, the
    Mine cover's dates, the answer sheet's written days and the Journal
    widget); Ours from the circle's journal alone, and a circle's cover
    always opens Ours (`BookView.readingOurs`), empty until it arrives.
    Sharing a page from Mine opens Ours at it (`BookStart.shared`);
    taking one back from Ours opens Mine at its day. The "write
    privately" alert says "takes it back to your own book". Turns go
    through `Shelf.turn`, which stops at a book's first and last page.
    No setting combines the books.
  - Tests: `ShelfTests.swift` (Mine holds only private pages, Ours only
    shared ones, turning back through either never crosses);
    `test_books_apart.py` (every GET route, as other members, someone
    outside the circle and the writer through circle routes, never
    carries a private page; paging a day at a time through either book).
  - Fixed on the way: build 85 moved the Privacy Policy to November 29
    (the daily question, Nudges) without a revision in `PolicyNotice`,
    so builds 85 and 86 never told anyone it had changed, and
    `PolicyNoticeTests` failed. The November 29 revision is added.
  - **Question days are the circle's** (the same build; Ayush's
    follow-up of 2026-11-29: "A question day is made of the circle's
    answers, so it is a circle page"). An opened day is a page in Ours,
    the circle's book, and no longer in Mine. **Before the reveal**, once
    you've answered, the day is a page in Ours waiting to open, with your
    own answer and nothing of anyone else's (`GET /me/questions`
    `pending`: a day you've answered that hasn't opened; never someone
    else's words, never who else answered). Held photos, letters to you
    and reflections stay in Mine. `BookBuilder` puts `.question` pages in
    the circle's book; `testQuestionDaysAreInTheCirclesBookNotYourOwn`,
    `testADayYouveAnsweredDecodesWithOnlyYourAnswer`,
    `testADayThatOpenedIsntAlsoWaiting`;
    `test_a_day_youve_answered_waits_in_the_circles_book_with_only_your_answer`.
  - **A page a day in each book** (the same follow-up: "writing a shared
    page must never stop you writing privately the same day"). Until
    now one page a day in all (`UNIQUE(owner_id, day)`); now one a day in
    your own book and one in each circle's, whole-circle or for one
    person (`journal_pages.slot`: '' for your own, the circle's id for a
    circle's; `UNIQUE(owner_id, day, slot)`). Writing again in a book
    that day replaces that book's page only. Moving a page into a book
    that already has that day's page is 409 `page_there` (the phone
    says so). A page handed back to its writer (they or its one reader
    left, the operator took it down) takes the private slot if it's
    free that day and otherwise its own id, so it's never lost
    (`sharing.unshare`). `ensure_schema` rebuilds `journal_pages` once
    with the new constraint and fills `slot` from `circle_id`; if the
    rebuild fails nothing changes and a second page that day is only
    refused. A phone before 87 that rewrites "today's page" rewrites the
    one it knows. Tests in `test_books_apart.py`, among them
    `test_a_shared_page_then_a_private_one_the_same_day` (the sequence
    asked for) and `test_a_build_86_database_gets_a_page_a_day_in_each_book`;
    `testADayHasAPageInEachBook` on the phone.
  - **Photos on a page** (part 2 of the brief). A writer may put **up to
    two photos on a page, as illustrations** (`physics.PHOTOS_PER_PAGE`;
    a third is 409 `page_full`, refused under a race too by
    `UNIQUE(page_id, place)`). They're a different thing from the day's
    entry: **never in Today, never kept, never fading, never a cover**;
    a page photo belongs to the page and goes when it does.
    - **Server**: `PagePhoto` (`page_photos`: page, owner, place 0 or 1,
      `turn` in tenths of a degree, chosen once from the id, blob key,
      size). `POST /me/journal/pages/{id}/photos` (the writer only,
      multipart `photo`; the same rate limit bucket as a profile photo,
      ten an hour) and `DELETE .../photos/{photo_id}`; both return the
      page. `images.process_page_photo`: upright, scaled as a chosen
      cover is (`COVER_EDGE`), JPEG at 90, **no EXIF at all** (not even
      the timestamp: it's an illustration, not a moment), not cropped.
      Stored like every other photo, in R2 in production
      (`page-photos/<user>-<id>.jpg`), signed 15-minute links. A page's
      payload carries `photos` (`id`, `url`, `width`, `height`, `turn`)
      wherever the page goes: its writer's book, a circle's shared
      journal, the one person it's for; nowhere else. Tearing a page
      out, taking a photo off and deleting the account delete the files
      after the commit; the operator's takedown of a shared page leaves
      them on it, back in its writer's book (`moderation` lists them with
      the page). The export carries them beside the page; the integrity
      check and the R2 move count them as wanted.
    - **Phone**: "Add Photo" in a written page's menu (and a shared
      half's, your own) while it has fewer than two; the system picker,
      read upright at 2048px and sent at JPEG 0.88. A photo's own menu
      (and a VoiceOver action) "Take Off Page", with a confirmation.
      Placed, not gridded (`PagePlacement.swift`): a band of whole ruled
      lines at the head of the page (`PagePlacement.band`, about 42% of
      the column, 60% on a shared half, never taller than wide, three
      lines left for words), the words below it on the rules; one photo
      a little off the middle, two of different sizes, the smaller lower
      and over the larger's edge; which side the larger is on comes from
      the page's id, the same on every phone. Each print at its own lean
      (`turn`), radius-sm (6), shadow-photo (none in dark mode), read by
      VoiceOver as "Photo on this page". `PagePlacementTests` (seven).
    - `test_page_photos.py` (thirteen): upright with no EXIF; two and a
      third refused; the writer's alone; a private page's photos in no
      response anyone else is sent; a shared page's read by the circle;
      a page for one person's by them alone; never in Today, never kept,
      never a cover; never fading; going with a torn-out page, a photo
      taken off and the account; the export; the R2 move.
    - **The Privacy Policy says so** (still November 29: up to two photos
      on a page, kept with it, seen only by whoever it's shared with,
      stored by Cloudflare, exported). Both copies and a line in the
      November 29 `PolicyNotice` revision. **Builds 85 and 86 already
      carry November 29**: anyone who acknowledged it there won't be
      told of these lines (nor of build 87's question-days wording). If
      that matters, date the policy the day 87 ships.
  - **Pages with weight** (part 3). The system's page curl is gone: the
    `UIPageViewController` in `PageTurner` is replaced by its own pager
    (`BookView.swift`), and its arithmetic is `PageWeight.swift`. The
    page in hand **runs a little behind the finger** (each frame it
    closes most of the gap, `lag` 45 ms), lifting off the next page,
    which lies beneath it; the page before comes back over it from the
    left, and a lifted page casts a little shadow. **Let go, it carries
    on** as thrown: where it comes to rest is where its speed would take
    it (`settle`: past half the page, or a flick over 450 pt/s), and it
    lands on the design system's spring (response 0.45, damping 0.82),
    handed the finger's speed. **At the first and last page it resists**
    rather than stopping dead: it gives, less the harder it's pulled and
    never past half the page (`resisted`), and springs back. No curl.
    A page caught in the air is held where it is. Jumps (a tap on the
    tab, a letter picked) turn one page to get there. **Reduce Motion**:
    the page doesn't move under the finger; a quarter-page swipe or a
    flick changes it in place with a 0.2 s fade. The ribbon's drag at
    the fore-edge, the swipe down to shut and the pinch are as they
    were; the page turn waits for them to fail, and a page that scrolls
    waits for the turn. **VoiceOver** reads only the page in hand; the
    three-finger swipe (`accessibilityScrollAction`) and the Next and
    Previous Page actions are unchanged. `PageWeightTests` (six): the
    lag catches up, the ends give and are bounded, a short drag settles
    back and a flick turns, never past the book's ends, the throw handed
    to the spring within reason, the design system's spring.

- **The page editor: paste, photos where you put them, three marks**
  (build 91, November 30, 2026, from Ayush's brief "Three changes to the
  page editor"). **Storage, chosen before any UI:** a page's `body` stays
  its plain text, word for word, so search, the export and the printed
  book read it as they always did. The marks sit beside it as ranges,
  `journal_pages.marks`, nullable JSON `[[kind, start, end], …]`: kind
  `"h"` (the heading), `"b"` (bold) or `"hl"` (the highlight); offsets in
  Unicode code points (Python's `str` indices, `unicodeScalars` on the
  phone), half-open. Stored canonical: sorted, touching ranges of a kind
  merged, a heading widened to whole lines, empty ranges dropped, trimming
  the page's ends shifts every offset, and null when there are none.
  Where each photo sits is `page_photos.at`, a nullable code-point offset
  into the body; null is a photo from before 91, drawn in the old band at
  the top. **Migration is nothing at all:** both columns are new and
  nullable, so every existing page reads exactly as it did (its `body`,
  `runs`, `ink` and photos untouched; `ensure_schema` adds the columns).
  On the wire the phone sends `pieces` on `PUT /me/journal/today` and
  `PATCH /me/journal/pages/{id}`: a list of `{ink, text, b?, hl?, h?}`
  word pieces and `{photo: id}` markers where a photo stands (a new photo
  goes up as before and is placed by the PATCH that follows). Pieces win
  over `body`, `runs` and `ink`; a build before 91 sends those and, when
  its words stand, leaves the marks and placements alone (a rewrite by an
  old build that changes the words clears the marks, since their offsets
  would point at other words). Out, every page carries `pieces` beside
  `body`, `runs` and `ink`, which older builds keep reading. A photo put
  on from the menu (`POST …/photos`) lands after the last word (`at =
  len(body)`). The export has `marks` and `photo_at` beside the page and a
  `journal_note` saying the offsets are code points. The word filter
  reads `body`, as before. **Pasting** (`RuledTextView` in
  `BookWriting.swift`) had never been wired: the text view didn't answer
  `paste(_:)` or `canPerformAction`, so Paste either wasn't offered or did
  nothing. Now text pastes as plain words in the page's hand and the ink
  in use (no foreign fonts or colours), and an image pastes as a photo at
  the caret; a third is refused with "This page has its two photos / A
  page holds two photos. Take one off to put another on." (the server's
  409 `page_full` still stands behind it). **Photos sit where they're
  put** (`PageMarks.swift`, `PagePrint`): each is an attachment on a line
  of its own at the caret, text continuing beneath, with the slight lean,
  `radius-sm` and `shadow-photo`; which side of the page it leans to comes
  from the page's day and the photo's order, so two pages differ and the
  editor and the reader agree. Line breaks added only to keep a photo on
  its own line are marked (`.pageSeam`) and never saved as words; a photo
  that would leave its words glued to the next line gets a break in the
  body ("place.\nHome", not "place.Home"). Delete beside a photo takes it
  off, as the menu's Remove does. In the reader, `Paginator.split` shrinks
  a photo that won't fit the room left on a page (down to four rows)
  rather than pushing it whole to the next and leaving a gap. **Three
  marks** (`MarkBar`): a small bar over the keyboard, there only while
  writing: Heading (the line set larger and heavier in the hand), Bold
  (the hand pressed harder) and Highlight (a soft wash behind the words).
  Each toggles on the selection, or on what's typed next; Heading takes
  the whole line. No lists, quotes, code, blocks or colour pickers, and
  no haptics (kept for the social gestures). Old pages, with no marks and
  photos unplaced, look as they did. **The phone and the server count
  differently** (the editor's attributed string counts UTF-16; the server
  counts code points), which is why the phone sends pieces and never
  offsets. Both sides also write a piece the same way: neighbouring pieces
  that are alike (the same ink and marks, no photo between) are joined
  first, then composed to NFC, on the phone in `PagePiece.canonical` and
  on the server in `_pieced` (`routes/journal.py`). Composing piece by
  piece before joining could split an accent from its letter differently
  on the two sides. One fixture, `ios/StanleyTests/PageFormatCases.json`
  (an emoji with its variation selector, a combining accent written
  decomposed, a family of joined scalars, marks and photos abutting each),
  is read by both the server's `tests/test_page_format.py` and the phone's
  `PageFormatTests`, so the two are held to the same characters. Server
  tests in `tests/test_page_marks.py` and `tests/test_page_format.py`.

- **A book's month as a calendar** (build 90, November 30, 2026, from
  Ayush's brief "Merge the mood sheet and a month calendar into one
  screen"). One screen, `MonthCalendarScreen` (`MonthCalendar.swift`),
  replaces build 72's standalone answer sheet (`MarkSheetScreen`,
  `MarkSheetMonth` and `Swatches` are deleted from `Moods.swift`). It
  opens from the date over the Journal's landing (a small calendar glyph
  beside it; VoiceOver "Show the month") or from the deck's days card,
  and it is **the month of the book you are in**. Seven columns, the
  locale's weekday letters, the month and year between chevrons, a page
  swipe between months. **Your own book:** a day with your photograph
  shows it (the entry's first photo, from any circle, while it's in its
  public life or you hold it), slightly inset; a day with a mark alone
  shows the mark's shade (the answer sheet's five neutral steps); both, the
  photo with the mark as a small ringed dot in its corner; neither, empty
  with a faint number. Today is outlined; days to come and days before your
  account was made are faint and take no tap; months before are
  unreachable. **The bubbles stay the input**: tapping today opens
  today's row under the grid (the question in the hand, five unlabelled
  bubbles, a link to today's page), and only today takes a mark, on
  `LocalDay` as before; a missed day stays empty. Tapping a day gone by
  opens that day's page in the book, if it has one. **No day with
  something in it is inert** (Ayush's follow-up, the same day; it
  replaces the build 73 precedent that a day with no page took no tap):
  a photograph and no page opens that day's entry (`GET /photos/{id}`,
  the feed's payload, by the calendar's own rule: in a circle you're in,
  nothing across a block, not deleted, in its public life or held by
  you; else 404), with its stories while it's public, or as Held opens it
  once it has faded; in your own book a mark alone opens that day's row
  to be read, the bubbles drawn without buttons and nothing to change. A
  circle's day with faces and no photo opens the day in its book. The
  routing is one pure function, `MonthGrid.tap`. **The calendar is not
  the books**: your own book's calendar shows your own days, photos you
  posted to circles included, while each book holds only its own pages;
  deliberately different, not the merge bug. **A circle's book:** the
  circle's month from the day you joined, each day with that day's
  photograph from whoever posted (the newest), and along its foot small
  faces for who wrote in the circle's book that day as you can read it,
  as many as fit, never "+n"; no marks at all (they're yours alone);
  today opens your page in the circle's book. **Nothing interprets**:
  no streak, average or sentence about the month. **VoiceOver**: each
  cell is one element, "Sunday 15, photograph, 3 of 5", "Thursday 12, not
  marked", "Sunday 15, photograph, Ruby and Sam wrote", "still to come",
  "before you joined", with a hint saying what a tap opens; the weekday
  letters are hidden and the grid is a named container. Server
  (`routes/month.py`): `GET /me/month?month=2026-11` and `GET
  /circles/{id}/month?month=`, each `{month, first, days}`; a day is its
  `photo_id` and signed `photo_url`, and in a circle `writers` as faces;
  nothing deleted, nothing across a block either way, no mark and no
  count in either payload, 400 `bad_month`. `test_month_build90.py`
  (sixteen), `MonthGridTests` (eleven). **Known limits:** a photo that faded
  and nobody kept doesn't come back in the calendar (it's gone everywhere
  else too), so a past month is mostly marks and kept photos. The
  design system's "never gridded" rule concerns feeds; a calendar is a
  grid of days and may show photographs in it (recorded in Quiet Warmth). A day that doesn't open is drawn as a plain
  cell, not a disabled button: a disabled button dims its label, and on
  the simulator a marked day gone by read fainter than one with a page.
  Checked in light and dark on the iPhone 17 Pro (Mine and Ours) and on
  the Duo's cover; the inner panel can't be shown on the simulator.

- **Fixed: tapping a notification crashed the app** (build 92, November
  30, 2026, reported by Ayush on a real phone for builds 88 to 90). Every
  tap on a notice crashed it (a page, a letter, a nudge, and Circle Posts
  too), most surely from a cold launch; reproduced on the simulator with
  `simctl push` and a tap on the banner, one crash report per kind. **The
  cause was not the destination**: `Push`'s
  `userNotificationCenter(_:didReceive:)` was a `nonisolated async`
  method (since build 57), and Swift calls iOS's completion for an async
  delegate method wherever the method finishes, here a background thread.
  UIKit updates the app's snapshot in that completion and asserts the main
  thread (`-[UIApplication _updateSnapshotAndStateRestorationWithAction:]`,
  `NSInternalInconsistencyException`). The method had been async since
  build 57 and unchanged since 85; the toolchain had changed (build 79
  Xcode 27A9275, SDK 24A; build 84 27B52, 24B), the likeliest reason it
  began to bite, though that isn't proven. Now both delegate
  methods take the completion-handler form, and the tap goes through
  `NoticeTap.handle` (`NoticeTap.swift`): the payload read as a
  `NoticeRoute` (page, letter, question, or nothing), opened and then the
  completion called, both on the main thread. `willPresent` calls its
  completion on the main thread too. Where each notice opens is
  unchanged.

- **Four fixes on the Journal landing** (build 103, December 12, 2026,
  from Ayush's brief "Four fixes on the Journal landing. Nothing else
  moves."). On build 102, on the branch `claude/eink-journal`. No server
  change. The palette, the type, the book cards, the question row, the
  tab order, the copy and every position are where they were.
  - **The dock is flat** (`Dock.swift`, `DockRules.swift`, `HomeView` in
    `StanleyApp.swift`). The dock is the system's tab bar, and iOS 26
    draws it as a pill of glass with a lit capsule behind the selected
    tab and gives an app no setting to say otherwise; it was the one
    glossy thing left. **The system's bar is kept, not replaced**: it
    stays in the layout, holding the bottom inset and everything that
    hangs off it. VoiceOver reads the flat dock, not the bar under it:
    the system's buttons are hidden from accessibility and `FlatDock`
    gives the five tab buttons, named and with the selected one said so
    (still one set of five, checked in the accessibility tree). **iOS 26
    and later only**: before iOS 26 nothing is hidden or drawn and the
    system's bar is as it was (no earlier simulator is installed here,
    so that was read in the code, not seen). `DockProbe` finds
    it, measures it and sets its glass to alpha 0; `FlatDock` is drawn in
    an overlay exactly where it stood: a flat fill, a 1px hairline on
    **the edge that faces the page** (the leading edge down the Duo's
    side, the top edge along an iPhone's foot, where the bar has no
    leading edge to speak of; a reading of the brief, said to Ayush), no
    shadow, no blur, no translucency, no capsule. Radius 0 along the
    iPhone's foot (it runs edge to edge), 2 on the Duo's side dock. The
    selected tab is in ink and the others in a fainter ink of the same
    weight; nothing is drawn behind it.
    **It is flat on all five tabs**, since one dock that changed finish
    as you tapped along it would be the stranger thing: the Journal's is
    in `EInk`'s greys, the other tabs' in the app's own palette (`card`,
    `edge`, `DarkRoom.ink` and `quiet`), so no other tab was repainted.
    **Finding the bar leans on UIKit's private class names** ("Platter",
    "Glass", the tab buttons), since there is no public way in; if a
    later iOS builds the bar another way the probe finds nothing, hides
    nothing and draws nothing, and the system's own bar shows as before.
    It looks again on every layout pass and once a second (a fold, a
    rotation, the keyboard), and puts the glass back when it goes away.
    Checked on iOS 26.5 and 27.1.
    `SideDockReader` in `TodayFeedView.swift` (which finds the Duo's side
    dock to keep content out from under it) no longer skips a view at
    alpha 0, or it would have stopped seeing the bar.
  - **The dock's marks are drawn in line**: the outline SF Symbols
    (`book.closed`, `sun.haze`, `person`, `globe`, `gearshape`, with
    `.symbolVariant(.none)` so the tab bar's habit of filling them is
    off), 21pt at `.thin`, close to the weight of a rule. The selected
    one differs by ink colour and nothing else: not fill, not weight,
    not size. The names are where the system's bar had them: under the
    mark on an upright iPhone, beside it when a phone is on its side
    (only the covers turn), and none on the Duo's side dock
    (`DockRules.words`).
  - **The page is as tall as what is on it** (`PageFit.swift`,
    `BookLayout.fitted(to:)` and `BookPage.natural` in `Book.swift`,
    `landingPage` in `BookView.swift`). It was a fixed height, the room
    between the day and the row of books. An empty day is now a short
    card: the prompt's line and three more (`PageFit.leastRows`), and a
    32pt foot for the page's number. A written page grows a line at a
    time with the entry, **up to the room it used to fill, and past that
    it scrolls inside the card**. The frame around the card is still
    that room, so the book cards, the question row and the dock don't
    move by a point whatever is written. With Ruled lines off (the
    default) the "three ruled lines" are three blank lines' height. The
    growth eases over 0.2s, and not at all under Reduce Motion. During a
    turn the page coming in is cut to the height of the one going out
    until the turn lands. A circle's facing pages (`SpreadView.fit`):
    side by side, the card is as tall as the taller of the two; one over
    the other, each is as tall as its own words and the two share the
    room by `PageFit.stacked`.
  - **The rules have a margin** (`BookSheet` and `SharedHalf` in
    `BookPages.swift`, the editor's `RuledTextView` in
    `BookWriting.swift`, `PaperSheet.edged` in `PagePaper.swift`). A rule
    begins and ends where the text does, 27pt in from each edge of the
    landing's card at the default size (measured on the 17 Pro: card 16
    to 377pt, rules 44 to 349pt), not at the paper's edges. The same in
    the opened book, the shared journal's two pages and the page being
    written.
  - **The inks appear when writing begins.** The three ink dots were on
    an unwritten page at rest; they are now only in the editor
    (`PageWriting`), there from the moment a page is opened to write and
    gone when it's put down. A tap on the landing's card opens the
    editor, as before, so that tap is the trigger. The opened book's
    blank today lost its dots at rest too: the same page, the same rule.
  - **Twenty-two tests** (`PageFitTests`, eleven: the empty day's four
    lines, a line more for a line more, never past the room, scrolling
    only past it, bad numbers; `DockRulesTests`, eleven: the dock's
    frame and slots from the bar's, which way it runs, where the names
    go, nothing drawn when the bar isn't found). 171 iOS tests and 907
    server tests pass.
  - Checked on the iPhone 17 Pro and the iPhone Duo closed and open, in
    light and dark, with Ruled lines on and off, empty, three lines and
    a long entry that scrolls (`docs/eink-build103/`).
  - **Known**: with a hardware keyboard on the simulator the editor's
    format bar drops to the foot and sits over the dock, as it would
    over the system's bar; not new, not changed.

- **The Journal as an e-ink display** (build 102, December 12, 2026, from
  Ayush's brief "Make the Journal page look like an e-ink display"). A
  subtraction, not a redesign: nothing moved, nothing was added to the
  layout, no copy changed, and the page is the same size with the same
  line length and margins. What went is everything that pretended to
  light: an e-ink panel cannot bow, cast a shadow, catch a sheen, blur
  what is behind it, or make pure black or pure white, and most of why it
  looks the way it does is those refusals.
  - **The palette is the Journal's own** (`ios/Shared/EInk.swift`), not
    `Tokens`. Eight flat fills — room, page, page edge, rule, hairline,
    ink, ink-muted, ink-faint — each one value light and one dark, and
    three pens gone near-grey (black `#1C1C1A`/`#DEDEDC`, violet
    `#46424F`/`#AFA8C0`, red `#6B4A42`/`#C89A8E`), which differ in
    lightness as well as hue, so the page survives greyscale, colour
    blindness and Increase Contrast. Rewriting `Tokens` would have
    repainted Today, World, You and Settings, which the brief did not
    ask for, so those tabs are build 98's Quiet Warmth still, untouched.
    Nothing in the Journal is `#000000` or `#FFFFFF`.
  - **The ink names on the server did not change.** `journal_pages.ink`
    still stores "black", "violet" and "red"; only what those words draw
    as changed, so every page already written is unaffected.
  - **The page is found without a shadow.** The room is a step darker
    than the page (1.11:1) and the page carries a 1px edge line — away
    from its own paper, so darker by day and lighter by night. That is
    the only separation, and no elevation was put back to compensate.
  - **What `PagePaper.swift` lost**: the six-stop bow gradient (the
    source of both build 101's shimmer and its dark band), the speckled
    tooth, the lit corner, the stacked fore edge and the page block
    behind the sheet, every `setShadow`, and with no gradients left to
    rasterise, the whole raster cache. 477 lines out, about 90 in.
    `reach` is unchanged, so the page is where it was; the strip the
    stack used to fill now shows the room.
  - **The dock and the plus are flat** (`JournalChrome.swift`): a solid
    fill with a 1px top hairline, no material, no translucency, no glow.
    Every corner on the screen is 4pt or less — the "+" and the bar's
    marks are rectangles now, not circles of glass — and the page's own
    corners are 2pt on all four. **The five mood bubbles stay circles**:
    "five unlabelled dots" is a locked rule, the mark itself, not chrome.
  - **The Journal no longer follows the app's Look.** Light, Dark and
    Rain tint Today and the rest; the Journal is a fixed panel that
    follows only the system's light and dark, so `Atmosphere` and the
    accent are gone from `BookView`, `BookPages` and `BookWriting`. A
    heart left is the filled glyph and one taken back the outline — the
    shape says it, not a colour.
  - **Two places needed a flat plate, not a subtraction**, and both are
    substitutions of a gradient the brief banned, flagged as such: the
    book's name on the landing, which sat on a two-stop scrim over the
    cover photograph and would be unreadable as off-white on a pale one,
    now sits on one flat strip of the page (the photograph itself is
    untouched and undithered); and a day's number over a photograph in
    the month's calendar, which had a drop shadow for legibility, now
    sits on a 2pt corner of paper, the idiom the mark beside it already
    used.
  - **`Journal.swift` is untouched**, because `.card`, `.glass`,
    `.creamPaper` and `asPrint` are used across Today, You, Settings and
    the letters. The Journal's pages use two new local modifiers instead,
    `pagePrint` and `pageSlip` (`PagePaper.swift`): the same cut and the
    same lean, with the 1px edge line and nothing else. `JournalCovers.
    swift`'s scrims over photographs are left too — the covers are a
    demoted, tap-away screen, and the brief keeps photographs as
    photographs.
  - **Contrast**: every ink and pen passes 4.5:1 on the page in both
    modes, worst case ink-faint by day at 4.69:1
    (`docs/eink-build102/contrast.txt` has all 24 figures). The one
    number under 4.5 is ink-faint on the *room* in daylight, 4.24:1,
    which the brief does not ask for; the palette was not altered to
    chase it, and ink-faint is the page's alone, with text on the room
    using ink-muted. Nothing is translucent and nothing is a material,
    so Reduce Transparency changes nothing.
  - **Eight tests hold it** (`ios/StanleyTests/EInkTests.swift`), over a
    declared list of every swatch, so a new colour has to be added there:
    legibility on the page, ink-faint's exception, no pure black or
    white, no alpha below 1, the palette near-grey, the page found
    without a shadow, the three pens apart in lightness, and nothing
    rounded past 4pt.

- **The Journal landing loses its running head and its gutter shadow**
  (build 101, December 9, 2026, from Ayush's brief "Two changes to the
  Journal landing, nothing else"). Built on build 98, the last build
  uploaded to Pilot Testers. **Builds 99 (the Journal at rest) and 100
  (the glass Journal) were reverted out of main to make room for it**
  (Ayush, December 9, 2026), so the Journal is build 98's paper book
  again, with the two changes below on top. Both builds are still in the
  history and on their own commits if they are ever wanted back; their
  entries went with the revert, and the locked rule in CLAUDE.md about
  the Journal's landing is build 98's again, not the glass one.
  - **The running head goes** (`Book.swift`, `BookPages.swift`,
    `BookView.swift`). "MINE · PAGE 22" at the head of the landing's page
    said a third time what the switcher at the top right and the selected
    card at the foot already say. `BookLayout.headless`, set only for the
    landing's page (`LandingFrame` in `BookView.swift`), takes `tagY` and
    `contentTop` up by `headDrop` — the head line's own height, 17 at the
    default size, scaled with the rest — so the first ruled line rises
    instead of sitting under the gap the words left. The page keeps its
    size, its top margin and its line length. `lowered(by:)` never carries
    `headless` through, so a page being written always says its day at the
    head, whichever page the editor was opened from; the opened book, the
    grid and the widget's pagination use the full layout and are untouched.
    The page number stays where it was, in the outer bottom corner, the one
    number on screen.
  - **VoiceOver loses nothing** (`BookPageView.readAs`). The landing's page
    reads as "Mine. Wednesday, December 9, 2026. Page 8.": the book's name
    and the page's number, which the running head carried until now, are in
    the page's own accessibility label, before what was already there.
  - **The gutter shadow goes** (`PagePaper.swift`, `drawSheet`). Two things
    were drawn down the binding edge and both are deleted: the 3pt sunk
    gutter and the 1.5pt lit line at its edge. Neither was what people saw,
    though. The band everyone mentioned — about 70pt wide, a tenth of the
    way in, some 20 levels darker than the paper around it — came out of the
    bow, the page's own curvature. Core Graphics interpolates the four
    channels of a gradient straight, so the light branch's run from the cool
    shade at no alpha to white at 0.4 passed through that shade at a fifth
    of its strength: a dark trough where there should have been a rise. The
    stop that hands over to the highlight is now white at no alpha, so the
    page only brightens toward the quarter mark. The dark branch runs from
    black to white and brightens the whole way, so it stands. Nothing
    replaces the gutter: no lighter version, no hairline, no inner shadow.
    The page keeps its stacked fore edge and its outer shadow, and the bow
    keeps its breath of shade at the binding and the outer edge.
  - Left alone, as the brief asked: page size, line length, the ruled lines,
    the ink dots, the book cards, the question row, the dock, the palette.
  - Checked on the iPhone 17 Pro and on the iPhone Duo closed and open, in
    light and dark, and the page measured across in each: no trough at the
    binding, the sheet rising evenly from the edge. 141 iOS tests and 907
    server tests pass.

- **The Quiet Warmth palette** (build 98, December 2, 2026, from Ayush's
  brief "Move the app to the new palette"). The design system's
  `tokens.json` is the source of truth now, not Atmosphere.swift. Its
  values are in `ios/Shared/Tokens.swift` (`Tokens`: a `Pair` per token,
  light and dark, and the four shadows), and every colour of the app's
  own chrome and paper is named from there: `TextTone` (ink, ink-muted,
  ink-faint), `Atmosphere.Palette.plain` (floor surface-paper, rows and
  cards surface-page, edges the hairline), `CountdownTone`
  (signal-kept), `CoverTone`, `BookPaper`, `PagePaper` (page, rule,
  ink, the stack's three sheets stack-1/2/3, the block's edge-light and
  edge-dark, and the page's fall, shadow-stack), the glass (glass-fill,
  glass-edge, hairline), `Cream`, `NotePaper`, `PrintStock`, `DarkRoom`'s
  rule, the photo shadow (shadow-photo) and mount (surface-sunk), and
  Journal's unread dot (signal-kept). Light moved from warm cream to
  cool white; dark cooled to match. Kept outside the tokens on purpose:
  Rain, a person's own colours (mention tones, letter stocks, the
  sticky note's yellow), the highlighter, the system's status colours,
  and the night toggle's green. Colour only: no layout, type size or
  spacing changed.
  - **The second pen is violet, by name.** Ink is stored *by name*
    (`journal_pages.ink`, and each piece's ink in `inks`), so "blue"
    became "violet" everywhere and existing pages were migrated:
    `db._rename_ink_blue` in `ensure_schema` rewrites both, idempotently.
    The server takes "blue" from anyone (`journal.ink_in`) and gives
    builds before 98 "blue" back (`journal.ink_out`, by the build in the
    User-Agent, `builds.client_build`), so an older phone never meets an
    ink it doesn't know. On the phone `Ink.named("blue")` and the
    decoder read it as violet (the widget's snapshot and the stored pen
    choice). `test_ink_violet.py`. **The server must be on Fly before
    build 98 reaches anyone.**
  - **Generated cover fields are cool and desaturated**
    (`CoverField.warmthHSB`: hue 0.56 to 0.68, saturation 0.08 to 0.20,
    brightness 0.55 to 0.75 from the journal id's hash; the ground is
    board-default, #4E5668 / #5A6176; the light #E4E9F2, the deep
    #1A1E28). A swatch someone chose keeps its warm field. The title's
    ink is still chosen from the field's luminance (`CoverField.ink`):
    every generated field now takes the near-black ink, day and night.
    `CoverFieldTests`.
  - **The page's fall is shadow-stack** (0 14 26 -16 at 60%), as the
    brief asked, where build 97 had it at 6% (15% at night). That puts
    back a good part of the depth build 97 took out; before and after in
    `docs/palette-build98/`.
  - **Contrast, measured, not tuned by eye** (every text token on every
    surface it sits on, both themes, 4.5:1; ink-faint the deliberate
    exception; `docs/palette-build98/contrast.txt`). Failing:
    signal-kept on surface-paper by day 4.10 (the countdown at full
    warmth); the generated cover's small labels, 2.78 by day and 2.16 at
    night (the title passes as large text, 5.31 and 3.77); ink-muted
    over a journal's glow at night, 4.20; a chosen swatch's small
    labels by day, 4.13 to 4.50 (Caramel, Terracotta, Rose, Olive: the
    near-black ink is now #21242C, not #1A1A1A; `CoverFieldTests` marks
    it an expected failure rather than moving a swatch). Checked in both
    themes on the iPhone 17 Pro and the Duo's cover (contact sheets in
    `docs/palette-build98/`); the Duo's inner display can't be captured
    by the simulator. The night backdrop veil is
    surface-sunk (black) at 78%, as it was black before (4.87); over
    surface-paper it would have failed (4.07).

- **The paper nearly flat** (build 97, December 2, 2026, from Ayush's
  "does the paper shadow look too harsh?" and then "go flat, do dark
  mode too"). Build 96's depth came out, in light and dark alike
  (`PagePaper.swift`): the bow is a breath of shade at the gutter and
  the outer edge (light 3% and 1 to 3%, dark 10% and 3 to 6%); the
  gutter line 8% (dark 20%); the shadow on the desk 5% (dark 15%); the
  block's inside edge 6% (dark 20%); the page's fall at its foot 6%
  (dark 15%); the hairline at its edge 8% (dark 30%). The corner's
  shadow on the sheet and on the sheets beneath are gone, and their
  drawing with them; the corner's lit tip stays. The sheets under the
  page are lighter in daylight (#DFE1E6, #E9EBEF, #F1F2F6). What's left
  of the object is the edge, the sheets and the block. A softer middle
  step (light only) was tried and shown first. Checked on the iPhone 17
  Pro simulator, light and dark.

- **The page as an object, on cool white paper, and rapid logging**
  (build 96, December 1, 2026, from Ayush's brief "Rebuild the journal
  page with depth and a new paper"; board P2 on the design canvas). Only
  the page view and the writing view changed: Atmosphere, the covers,
  Today and the chrome didn't, so the room around the page won't match
  it until the polish pass (the brief expects that).
  - **The paper is cool white** (`PagePaper.swift`, the page's own
    palette, not Atmosphere's). Light: page #FCFCFE; the desk behind it
    #FFFFFF to #F5F6F8 to #DFE1E5 to #C7CAD1 on #DEE0E4; ink #21242C,
    secondary #656972; the second pen violet #75679C (still stored as
    "blue"), the third a softer red #B55A4B; shadows rgba(50,54,64,…).
    Dark (not in the brief, chosen to match): page #18191D, ink
    #E6E8EE, secondary #9A9EA8, violet #A89BD4, red #D98877, rules white
    at 6%, black shadows, sheets #141518, #1A1B1F, #202126, block
    #2A2C32 and #121317. `BookPaper` and `Ink` are unchanged, so the
    widget, the month, the moods and letters keep the cream.
  - **The page is an object.** Three sheets behind it, down and right
    (#F1F2F6, #E3E5EB, #D3D6DD); a 9pt page block down the right edge,
    striped #FDFDFF and #D5D8DF; the sheet bowed (darker at the gutter,
    brightest about a quarter across, falling off at the outer edge); a
    1.5pt highlight down the leading edge and a sunk gutter shadow; a
    soft cast shadow under the stack; the bottom-right corner lifted
    slightly, catching light and casting back (not a curl). On the
    Journal's landing the page is the whole object, shrunk by
    `PagePaper.reach` to make room for the stack. The opened book is
    full-bleed with the stack and block but no lift (`BookEdge` is now
    the striped block; `BookFoot` draws a `PaperSheet` with `lifted:
    false`), and the writing view matches it.
  - **Rasterized.** The sheet's bow, grain, edges and lift, and the
    stack, are drawn once into images (`PagePaper` caches them by size
    and appearance, never by the landing's height, which changes as the
    strip under it loads) and laid under the words. Frame time, a page
    turned under a finger on the iPhone 17 Pro simulator (60 Hz), main
    thread CPU per frame, three runs each:
    - before: mean 0.47 / 0.54 / 0.55 ms, p95 1.47 / 1.44 / 1.48 ms;
    - after: mean 0.58 / 0.60 / 0.53 ms, p95 1.55 / 1.55 / 1.57 ms, max
      3.0 to 4.2 ms; frames stayed at 16.67 ms. One hitch (170 ms) in
      one run after, and one in one run before.
    - the cost is about 0.05 to 0.1 ms a frame, and about 35 ms of
      drawing a run (five rasters, the largest 17 ms, which includes the
      paper's tooth), all when a size is first seen, none during the
      turn. A first version that drew the tooth with Core Graphics
      tiling cost about 160 ms a run. The render server's own time
      isn't measured by this.
  - **Rapid logging** (`PageLog` in `Models.swift`, `PageMarks.swift`,
    `BookWriting.swift`). Three marks at the start of a line: a filled
    dot (a task), an open circle (an event), a dash (a note). Typed (`* `
    or `• ` for a dot; `o `, `O `, `○ ` or `◦ ` for a circle; `- `, `– `
    or `— ` for a dash) or chosen from the list button in the bar over
    the keyboard (Task, Event, Note, None). Return carries the mark to
    the next line; Return on an empty marked line ends them; backspace
    straight after a typed shortcut gives back what was typed, and at a
    marked line's start takes the mark off. The mark takes its line's
    ink and indents the words. **They are writing, not a system**: no
    checkbox, no state but the mark, nothing carried to tomorrow,
    nothing counted. Stored in the page's marks as ranges like the
    others (`dot`, `ring`, `dash`; `LOG_KINDS` in `routes/journal.py`),
    each taken out to its whole line, one to a line (a later kind on a
    line wins), and a range over several lines marks each. A phone
    before 96 shows the words without the marks, and rewriting the page
    there drops them, as it does the other marks.
  - Fixed on the way, caught by the shared page fixture: a dash piece
    beginning with a new line wrote over the line before's mark.
  - Checked in light and dark on the iPhone 17 Pro (landing, opened
    book, writing, the menu) and the Duo's cover. The inner panel can't
    be shown on the simulator, and the iPad mini that stands in for it
    opened only as a compact window under iPadOS 26's windowing.

- **Every suggestion fits its line** (build 95, December 1, 2026,
  from Ayush's "Two follow-ups to build 93"). The suggestion over a new
  page (build 63) is one line, and one that didn't fit beside the arrow
  wasn't offered. Build 93's type scale report found that at the default
  text size 22 of the forty didn't fit, even on an iPhone 17 Pro.
  - **The forty are shortened**, each keeping its meaning, in the same
    order (`WritingPrompt.all`): "What's something you believed at the
    start of this week that you're not sure about anymore?" is "What are
    you less sure of now?". The
    widest is about 245pt in the hand at 16, and the narrowest iPhone's
    line has 251 beside the arrow.
  - **They are the app's own now.** Until now they were the circle's
    weekly questions (`journal.QUESTIONS`) word for word, held so by
    `tests/test_writing_prompts.py`. That test is deleted, and the
    server's forty are unchanged, since the weeks circles answered them
    in are still read.
  - **One measure for the page and the test.** The suggestion's hand
    (the page's, less 3), the arrow (44) and the gap (6) are
    `WritingPrompt.font(hand:)`, `arrow`, `gap` and `across(_:)`.
    `PromptLine` and the editor's `promptLines` draw and measure with
    them. The hand's default size is `BookHand.size` (19), and
    `BookLayout` scales from it.
  - **`testEverySuggestionFitsOneLineAtTheDefaultSize`** measures each
    suggestion at full size (no shrink) on the narrowest iPhone's line,
    `WritingPrompt.narrowestLine`: 375 less the fore-edge and two
    margins, 301. A suggestion that doesn't fit fails it.
    `testTheMeasureRefusesWhatWouldNotFit` checks that the measure
    still refuses a long one.
  - **At AX3 to AX5 there is still no suggestion: a deliberate loss**,
    and the reasons are in OPEN_ITEMS.md. The person's own size there
    needs two to four lines of 73 to 96pt. With the keyboard up the page
    has room for about one line, and that line is for writing. Between
    Large and AX3 a suggestion may still shrink, or be passed over at
    xxxL on a narrow phone (OPEN_ITEMS.md).
  - Shipped as build 95 (0.2.0). The server didn't change, so Fly stays
    on v49.

- **Several photos at once** (build 94, December 1, 2026, from Ayush's
  brief: "multi-select in the photo picker, up to the remaining space in
  today's entry, posted together"). The data model is build 81's,
  unchanged: the server still takes the entry's first photo with `POST
  /photos` and each further one with `POST /photos/{id}/images`. Only the
  phone changed (`CaptureView.swift`):
  - **The library picks several**, in the order chosen
    (`maxSelectionCount`, `.ordered`), up to the room left in the day's
    entry: three for a new day, two with one up, one with two. A choice
    past the room (the picker stops there, so it shouldn't happen) keeps
    what fits and says the server's own "That day's full." The camera
    still gives one shot.
  - **Each is framed on its own.** Under the photo on show, a row of
    small prints, each cut as it's framed now: a tap frames that one, a
    long press (or the accessibility action) leaves it out. It's only
    there with more than one, and nothing in it says how many
    (VoiceOver reads each as "A photo you chose").
  - **Post sends them together**, in order: the first makes the entry
    (with the place, caption and who-was-there), the rest join it. If
    one of the rest fails, what didn't go stays framed and the sheet
    turns into "Add to today's" for a retry; `entry_full` or `day_over`
    close it.
  - **The sheet from Today adds to the day's entry while it has room**
    (`joining`, fixed when the sheet opens), the way the photo menu's
    "Add a Photo" already did, instead of saying "Come back tomorrow."
    with space left. Full, or once the day is over, it says that as
    before.
  - **Offline**, the queued capture keeps the rest beside the first
    (`PendingCapture.extras`, file names in the phone's own queue, nil
    for one photo and for older builds). The flush posts the first and
    adds the rest. If one of the rest fails there, it's dropped: it came
    from the library and is still there, and the flash says so ("Your
    photo went up, but not the rest. They're still in your library.").
  - Copy: the empty sheet's "One photo. This is today's." is now "Once a
    day. This is today's."; the discard alert says "these photos" /
    "They haven't been posted." with more than one.
  - `Photo.picturesPerEntry` (3, `physics.PHOTOS_PER_ENTRY`) replaces the
    menu's bare 3; it decides what's offered and is never shown.
  - **The picker's own words are iOS's**: "Select up to 2 photos.", the
    numbered badges `.ordered` draws on each choice, and "2 Photos" at
    its foot. They count a selection, not an entry, and Stanley can't
    change them; at the limit the picker dims the rest, so a third is
    refused there and Stanley's "That day's full." isn't reached.
  - Checked on the iPhone 17 Pro simulator against the dev server: three
    chosen for a new day, each framed, posted as one entry of three
    placed prints; then, with two taken out, Add a Photo offered "up to
    2", ignored a third tap, and posted the two into the entry. The
    offline path wasn't tried.

- **Shapes to begin a page in** (build 93, December 1, 2026, from Ayush's
  brief "Add writing shapes to the page editor, and check the type scale
  against Apple's", part 1). Four, offered while a page is blank (no
  words, no photo) as a fourth item on the bar over the keyboard
  (`MarkBar` in `BookWriting.swift`, `doc.plaintext`, "Shape"): Three
  things, What happened / how it felt, A letter to someone, and Nothing
  in particular, ticked as the default, which leaves the page as it is.
  A shape puts plain headings on the page with build 91's heading mark
  and nothing else ("One", "Two", "Three"; "What happened", "How it
  felt"; "Dear " with the cursor after it), each but the letter's with
  an empty line under it, the cursor on the first. No icons, no colour,
  no decoration. **It isn't a template or a kind of page**: nothing is
  stored about it, no field and no name; what's kept is the headings, the
  same pieces a page headed by hand sends (`PageShape` in
  `PageMarks.swift`; `PageShapeTests` hold the JSON to `ink`, `text` and
  `h`, and no heading names its shape). No server change. Typing over a
  heading keeps it, and backspacing all of a heading's words leaves its
  empty line a heading to type into (`RuledTextView.deleting`); deleting
  the line's break joins it to the next line and the heading goes. A
  shape chosen by mistake is undone by clearing the page (select all,
  delete), which brings the item back; there's no control of its own.
  **Where it's offered:** the brief said "from the same menu as
  everything else"; today's page opens to writing with a tap and no
  menu, the "+" is a menu only with a shared journal, and the long press
  is out of sight, so none is in front of every page begun. The bar over
  the keyboard is, so the shapes went there. Fixed on the way: an empty
  line made a heading (the item pressed on an empty line) stayed one for
  whichever empty line the cursor went to next; now it belongs to its
  line. Parts 2 and 3 of the brief, the type scale against Apple's and
  Dynamic Type at the accessibility sizes, were reported first
  (`docs/type-scale-build93/README.md`), then fixed on Ayush's word, in
  size and spacing only; the hand and the colours are as they were.
  **The type scale and Dynamic Type** (build 93, the same day):
  - The small labels follow Apple's text styles. The date over a page and
    "PRIVATE ▾" / "SHARED WITH …" are Caption 2: 11 at Large, up to 24
    (`BookLayout.headScale`; the page's head grows with them). The
    landing's date and book name are Caption 1, 12 to 24, and stack under
    "Tuesday" at the accessibility sizes.
  - Cancel and Done, Mine and Ours, and the strip's rows are Body. Cancel
    and Done are 44×44, and past Large they're on a line of their own over
    the date (`BookLayout.lowered(by:)`). Cancel, Done, Mine and Ours stop
    at xxxL and show in the Large Content Viewer, as do the formatting
    bar's symbols (16 to 22).
  - The hand has no cap: it follows Body, 19 at Large to 59 at AX5, never
    under 17. "What happened today?" may take two lines. The page number
    stops at AX2. The writer's name under a shared page stops at 21.
  - The suggestion over a new page is unchanged at Large: one line, and one
    that doesn't fit isn't offered. At the accessibility sizes it may wrap
    to three lines, but only to as many as leave a line to write on above
    the inks and the keyboard (`PageWriting.room`, measured, and chosen
    0.3s after the page settles). On an iPhone 17 Pro that's none from AX3
    up. Its arrow is a 44-wide target, and its glyph grows from 12 to 24.
  - At the accessibility sizes the landing scrolls (`LandingFrame.scrolls`):
    the page is at least four lines, the book cards grow from 62 to 124,
    and every row of the strip shows, wrapping. A drag across still turns
    the page, and a drag down no longer shuts a book that isn't open
    (`PageTurner.shuts`).

- **The chosen book on glass, and every book's name** (build 91,
  November 30, 2026, from Ayush in conversation: the ring "a little bit
  weird", then thinner, then "glass over it", kept). In the Journal
  landing's row of books (`LandingBooks`, `JournalLanding.swift`) the
  chosen card is no longer outlined by a stroke; it sits on a pane of the
  app's glass, an 18pt continuous rounded rectangle 4pt beyond the card,
  shown only behind the chosen one. **Fixed: a book with a photo cover
  showed no name** (since build 88). The cover photo was laid with
  `.frame(maxWidth: .infinity, maxHeight: .infinity)`, so a tall photo
  grew the card and pushed the name at its foot out of the clip; it is now
  an overlay on `Color.clear`, clipped, so the card keeps its size and the
  name shows over any cover.

- **Quiet This Circle** (build 89, November 30, 2026, from Ayush's brief
  "Three changes": "One setting, one meaning"). Build 57's "Mute Pages
  Written to You" is now **Quiet This Circle**, in Settings → Circle and
  on a cover's menu ("Stop Quieting This Circle" to undo; the cover's
  subtitle says "· quiet"). A quiet circle sends you no notifications:
  no Circle Posts (N5), no page written to you there (N7), no nudge from
  it (N8, and a nudge it didn't send doesn't spend the day's one), and
  its posts don't make the evening digest (N1; another circle's still
  do). On the Journal's landing it has no unread dot on its card and no
  rows in the strip (who wrote there; today's question when it's the
  circle on screen). What isn't the circle's is untouched: LAST_LIGHT
  (N2) is about your own photo, the reminders (N6) are yours, and a
  letter to you is from a person (build 60), so none is quieted. The
  column, route and field keep build 57's names (`memberships.
  journal_muted`, `PUT /circles/{id}/journal/mute`, `journal_muted`), so
  earlier builds still work, and anyone who muted a circle's pages before
  hears nothing from that circle once the server is deployed. That is
  broader than what they chose, so they're told (Ayush, 2026-11-30): the
  Privacy Policy is dated November 30, 2026 (its notification and
  settings lines say "quiet"), and its change notice (`PolicyNotice`)
  says Quiet This Circle now covers notifications, the unread dot and the
  strip, that a muted circle is now quiet, and that Settings → Circle
  turns it off. Builds before 89 show the old policy and no notice. Pages
  written while a circle was quiet show as new when it's no longer quiet
  (the phone's `LandingSeen` is untouched by the switch). Server:
  `notifications.py` (`_quiet`, the digest's circles, Circle Posts'
  recipients, the nudge's), `test_quiet_circle.py` (six). Phone:
  `SettingsView.swift`, `JournalCovers.swift`, `BookView.swift`
  (`quiet(_:)`, guarding the dot, the wrote rows and the question row).

- **The strip names two at most** (build 89, the same brief). "Ruby, Sam
  and others" is gone, a worded count: a row names one or two people
  ("Ruby and Sam wrote in Third Floor") and the faces, up to four now,
  carry the rest (`LandingNews.who`; the faces' frame grows with them, it
  was a fixed 32pt). VoiceOver, which can't see the faces, hears every
  name ("Ruby, Sam and Wren wrote in Third Floor", `LandingNews.
  everyone`), still never a number. `LandingNewsTests`:
  `testWhoNamesTwoAtMost`, `testEveryoneIsSpokenByName`.

- **The hand may carry the landing's day** (build 89, the same brief).
  Recorded in the design system's README (Quiet Warmth, "The one
  exception: the day on the landing"): the weekday over today's page on
  the Journal's landing is in the hand, as the journal's own voice;
  everything else the app generates stays furniture. No code changed:
  build 88 already drew it so.

- **The Journal opens on today's page** (build 88, November 30, 2026,
  from the brief of 2026-11-29, "Make the Journal tab open on today's
  page, not the cover deck"; board L2 on the design canvas). From the top:
  the date in small tracked capitals and the weekday large in the hand
  (`LandingHeader`), with the book's name at the right; today's page in
  the chosen book, a real page (the book's paper, the gutter's shadow, the
  page number in the corner, the ink dots at the foot of a blank page, a
  faint prompt in the hand until something's written); a row of book cards
  (`LandingBooks`), Mine and then one per circle, each its name in the hand
  over its cover's colours, the chosen one marked by a stroke, not size,
  with the design system's 7pt dot when a circle's book has a page you
  haven't seen; and the "while you were away" strip (`LandingStrip`): who
  wrote in which circle's book, as faces and names ("Ruby and Sam wrote in
  Third Floor", "Ruby, Sam and others"), a letter to you whose day has
  come, and whether today's question is open in the circle on screen.
  With nothing to say, one quiet line: "Nothing new since you last
  looked." A row's tap goes to that thing (the circle's book at the first
  new page, the letter, the question). A tap on the page writes today's;
  swiped sideways it turns with build 87's weight. Choosing a book
  cross-fades the backdrop to its cover's colour and VoiceOver says
  "Showing {name}"; the page, each card and each row are their own
  elements with spoken labels. **What's unread is kept on the phone**
  (`LandingSeen`, under `stanley.landingSeen`): the pages of each circle's
  book you've seen there, by person and circle, over the last eight days.
  A book never looked at has nothing new in it (the first look sees all
  that's there), so nobody's first launch is a wall of dots. The strip
  asks again for the circles' recent pages and the question when the tab
  is come back to or the app comes to the front. **The covers are
  demoted, not deleted**: the book's name over the page, or a long press
  on its card, puts the deck over the landing (back is "Journal"), and
  from there an opened cover and the mood sheet are as they were. Under
  the hood: `JournalLanding.swift` and `LandingNews.swift` (new; the second the pure part, which the tests read), `BookView.swift` (the landing,
  the deck as an overlay, `refreshAway`), `JournalChrome.swift` (the
  deck's back), `JournalCovers.swift`. Tests: `LandingNewsTests`.
  Screenshots of the Duo's two displays in `docs/journal-landing-build88/`.
  Two things differ from the design system or the brief: the weekday is
  in the hand, as the brief says, where the system keeps the hand for
  what people write (since build 89 the system records it as its one
  exception); and the ink dots show only on a blank page, as in
  the book, not under written words. The band under the Duo's rail is
  build 87's covers' (`TabBarGlass`), carried over unchanged.

- **Journal is the first tab** (build 88, November 29, 2026, from Ayush:
  "It is both the default tab and the landing screen, so it should be
  leftmost as well as pre-selected"). The tab bar reads Journal, Today,
  You, World, Settings; it was Today, Journal, You, World, Settings, with
  Journal chosen at launch since build 81 (`tab = .held`, unchanged).
  Only the order of the `TabView`'s children in `HomeView`
  (`StanleyApp.swift`) moved, and `Tab`'s cases with it; nothing reads a
  tab's position, so taps, the side dock and the tab-tap-to-top behave as
  before.

- **Photos kept on the phone between launches** (build 79, November 17,
  2026; the first of Ayush's order for the trip to India on the 23rd:
  the cache, then expired links and faces, then the mosaic and small
  faces, then loads run together). Phone only.
  - **`PhotoDisk`** (`PhotoDisk.swift`, Foundation and CryptoKit): a
    photo's bytes in `Library/Caches/Photos`, named by a SHA-256 of its
    blob's path, never its link, so neither a new launch nor a renewed
    fifteen-minute link downloads it again. `SignedImage` asks memory,
    then the disk (off the main thread), then the network, and writes
    what it downloads. **A day after it was last shown, it's gone**
    (`maxAge`; reading it starts its day over): a photo its poster
    deleted is never shown again, so it leaves the phone within a day,
    as the widget's copies do. **Faces aren't kept** (an avatar's path
    stays the same when it changes; step 2's business). At most 150 MB,
    least recently shown first; pruned at launch and on going to the
    background; **emptied on sign-out** (`PhotoMemory.forget`). Caches:
    never backed up, and iOS may empty it.
  - **Measured** against the local server, the same four swipes down
    Today after a cold launch: 11 photo downloads with the cache empty,
    3 the next launch (the three faces, nothing else); a launch alone, 2
    then 0. The photos showed from the cache, faded as their age says.
  - `PhotoDiskTests` (six; 80 phone tests): kept by path and read back,
    faces never kept, gone a day after last shown and kept fresh by
    being shown, pruning by age, the room kept least recently shown
    first, nothing after sign-out.
  - **The Privacy Policy says so now** (November 17, 2026, Ayush's yes,
    shipped on its own, not with Sentry's): photos and profile photos
    you've seen are kept on your phone, each erased a day after last seen
    and all on sign-out; a deleted photo can stay on the phone, unshown,
    up to a day; the deletion sentence names a phone's copy beside the
    widget. Both copies, a `PolicyNotice.Revision`, `PRIVACY_LABEL.md`.
    **Not deployed: it goes to Fly with build 79's server, just before
    79 is uploaded.**
  - **Step 2, expired links and faces** (the same build):
    - **Faces kept too** (`PhotoMemory` and `PhotoDisk` take every path):
      the server gives a changed face a new name each time
      (`avatars/<user>-<id>.jpg`, the old file deleted after the commit),
      so a face kept by its path is never an old one. **Faces are 256px**
      (`AVATAR_EDGE`, it was 512; the brief said 192, but a member's page
      draws one at 84pt, 252px on a 3x screen, where 192 would be soft).
      Faces already uploaded stay 512 at their old name until changed.
      **The server must be on Fly before 79 reaches anyone**: against the
      old server a changed face keeps its name, and a kept copy would be
      the old face for up to a day. `test_avatar_versions.py` (four; 774
      server tests).
    - **The renewal runs everything at once** (`reloadEverything`,
      `async let` over the circle, Today, the question, letters, Held,
      the profile and the journal; they were eight round trips one after
      another).
    - **Renewed ahead of time** (`wentToBackground`, `cameBack`): back
      to the front after longer than a link lasts (`linkLife`, 14
      minutes), everything is renewed at once before any photo is
      refused; photos on the phone need no link. `STANLEY_LINK_LIFE`
      shortens it in a Debug build.
    - **Seen** against the local server: the Journal tab's launch 3
      downloads, then 0; the You tab's faces 6 downloads on the first
      visit, 0 after a relaunch, shown; away 30 seconds with a 20-second
      life, the renewal ran on return with no photo downloaded. **Seen
      and left for step 4**: the renewal's `reloads` makes the Journal
      tab load its circle, book and letters again, so a return fetches
      those twice. (Fixed in step 4, below.)
  - **Step 3, the mosaic, not done**: the review had called its photos
    tiny tiles; they're a carousel one photo at a time, 440pt tall (640
    on the inner display), so the 1080px derivative is the right size and
    a 320px thumb would blur. Faces were step 2.
  - **Step 4, loads that don't wait on each other** (the same build):
    - **Launch**: the profile and the circles at once (the circles wait
      for the profile, `profileLoading`, only to know whose saved circle
      to open). **Today**: Today, Returned, the question and the letters
      at once (Returned waited for Today; the others waited in turn), the
      queued photo after; the same on a pull and a tap on the tab.
      **Held**: its letters beside it. **The Journal tab**: the circle
      then the shared journal, beside the book and the week.
    - **Not fetched twice** (`AppState.once`): a load can be asked for
      `unlessWithin:` seconds, joining one on its way or doing nothing
      if one finished that recently (a load that ended offline doesn't
      count). The Journal tab appearing, and a renewal's `reloads`, ask
      that way (20 seconds), so launch's book and a renewal's circle,
      journal and Held aren't fetched again. Every other caller, the
      tab's own tap and anything after a change, still always loads.
    - **Measured** against the local server with 350 ms added to every
      request (`scratchpad/slow/slow_server.py`, not in the repo; about a
      round trip from India on a mobile network): Today fully loaded
      (photos, Returned, question, letters) at 1.46s after launch's first
      request, from 2.84s; the Journal tab after a cold launch 15
      requests by 2.67s, from 23 by 4.07s; coming back after the links
      ran out, 14 requests in 1.20s and no photo downloaded (before step
      2, about eight rounds one after another and every photo again).
      The few still queued were behind HTTP/1.1's six connections to the
      local server; Fly serves HTTP/2. **Left**: `/circles` then
      `/circles/mine` is still two round trips (the second needs the
      first's answer; one route would need a server change).
    - Checked on the way, not a bug: a launch that loaded the profile and
      circles twice was the test killing the previous instance mid-launch.
  - **The public repo, audited** (report only): no key, token, DSN,
    ntfy topic, invite code or database in the files or in git history;
    `.gitignore` covers `.p8`, `.env`, `*.db` and `var/`. Public by
    design or harmless: the contact address, the production circle's id
    (useless without membership), the Fly app's name (in the app
    anyway), the APNs key ID and team ID (useless without the `.p8`,
    which is outside the repo and not in iCloud), and the word filter's
    salt (the list is hashes of slurs). Live: `/auth/dev` and `/docs`
    answer 404. The QA screenshots are of the seeded circle.

- **Sign-out leaves nothing behind; which builds connect** (build 77,
  November 17, 2026, step 1 of Ayush's list after an engineering review;
  the list and what's deferred are under open items, "The engineering
  review"). Phone, and a small server change.
  - **Sign-out** (`AppState.signOut`) now also clears letters to and
    from the account (`lettersReceived`, `lettersSent`, `lettersLoaded`),
    the cover's signed link and its server flag, a pending notice
    (`journalBanner`, `journalPageAsked`), any error or flash, the book
    laid out from the account's pages (`BookBuilder.forget()`: the book
    hashed opened letters into its pages, so the next account's book would
    have shown the last account's letters) and the photos kept in memory
    (`PhotoMemory.forget()`). Not a refactor: the missing resets added.
  - **A photo waiting to upload is its taker's alone**
    (`PendingCapture.ownerId`, `OfflineQueue.owner` set from `AppState.myId`,
    `mine`): before, a capture left waiting when someone signed out would
    go up under the next person to sign in on the phone in the same
    circle. It's kept on the phone and comes back when its owner signs in
    again; signed out, nothing is anyone's to send. One queued by a build
    before 77 goes to the first account to sign in afterwards.
    `OfflineQueueTests` (three; 69 phone tests).
  - **Which builds connect** (`server/stanley/builds.py`, the `BuildSeen`
    middleware): the app's User-Agent already says its build ("Stanley/76
    CFNetwork/..."), from every build ever shipped, so no app change. One
    row per build number in `client_builds` (first and last seen), nothing
    about who, at most one write an hour per build, off the event loop;
    an `event=build_seen build=N` line the first time a process sees one.
    Read it with `sqlite3 /data/var/stanley.db "SELECT * FROM
    client_builds ORDER BY build"`. `test_client_builds.py` (two; 738
    server tests). Seen on the local server: build 77 recorded.
  - **Not seen on the simulator**: signing out of one account and into
    another (the simulator kept turning on its side under the taps); the
    resets and the queue are held by the code and the queue's tests.
  - **Step 2, the optimistic updates** (the same build, the next step):
    - **The heart and the bookmark change at once.** `AppState.likedNow`
      and `heldNow` hold what you just tapped, with when, over the photo's
      own `likedByMe`/`anchoredByMe`; `isLiked(_:)` and `isHeld(_:)` are
      what `PhotoImageView` reads, so Today, a moment and the stories sheet
      all agree. A refusal puts it back; a fresh Today drops what was tapped
      before it was asked for (`forgetTapsBefore`). `toggleLike`,
      `toggleAnchor` and `hold` no longer reload Today (they did: the
      request, then up to 200 photos, then Returned, before the icon moved).
    - **The capture sheet closes once the upload is done**: the posted
      photo (the server returns it whole) goes to the top of Today at once,
      and a fresh Today, which groups it into a moment if it belongs in
      one, follows unwaited.
    - **A journal page closes once it's kept**: `writeToday`, `editPage`,
      `deletePage` and `sharePage` reload the shared journal behind the
      save, not before returning. A book opened at the page still lands on
      it: until a page is turned the book re-places itself as the shared
      days arrive (`BookView.follow`).
    - **A photo already in memory shows in the first frame**
      (`SignedImage.current` reads `PhotoMemory` in the view's body, not
      only once its task has run), so prints scrolled back to and pages
      turned again no longer flash their placeholder and fade in.
    - **Seen** on the iPhone 17 Pro against a local server: a heart tapped
      in Today filled with one request (`POST /photos/{id}/like`) and no
      Today reload, and tapped again with one `DELETE`. **Not seen**: the
      capture sheet (Maya had posted that day), a journal page saved, a
      refusal putting the heart back, the bookmark (the same path as the
      heart).
    - **Rollback tests**: the tapped-state layer is `Taps.swift`
      (Foundation only), one for likes and one for holds in `AppState`,
      so `TapsTests` (five) drive it with a stubbed server: a refused like,
      unlike, hold and let go each flip back and report the refusal, an
      accepted one sticks, the new state shows while the server is asked,
      an older Today never undoes a newer tap, sign-out forgets them. With
      the rollback taken out on purpose they fail on every one. A journal
      save isn't optimistic (it waits for the server, and on a refusal the
      page stays open with its words and the error is said), so it has
      nothing to put back. 74 phone tests.
  - **Step 3, on the server** (the same build):
    - **D3, a photo's files go only once the database has let them go**
      (`storage.delete_after_commit`, run from the session's `after_commit`
      and dropped on `after_rollback`): `decay.scrub` (purges, owner
      deletes, account deletion, the operator's takedowns), the avatar and
      chosen cover on account deletion, and a replaced or reset cover.
      Before, files were deleted inside the transaction, and a rollback left
      rows pointing at files that were gone. A half-written upload's
      clean-up is outside any transaction and unchanged.
      `test_blobs_after_commit.py` (four).
    - **D2, the weekly VACUUM only when it's worth it and quick**
      (`backup.vacuum_verdict`): at least 20% of the file empty pages, the
      file at most 64 MB (a rewrite well inside the 5-second
      `busy_timeout` a waiting write allows), and three times its size free
      on the disk; otherwise skipped with `event=vacuum_skipped reason=`
      `little_to_reclaim`, `too_big_to_lock` or `disk_too_full`. The live
      database (115 pages, 1 free) would be skipped. Three tests beside the
      old one. 745 server tests.
  - **Step 4 prepared, then parked (D1, photos to Cloudflare R2)**;
    **unparked and switched November 19, 2026** (see OPEN_ITEMS.md).
    Ayush asked whether R2 was needed and, on the answer (for a
    one-circle pilot the volume, Fly's daily snapshots and the daily
    database copy are enough; R2 adds a new processor, a policy change
    and a migration), parked it (November 17, 2026) before the R2
    subscription was started. Nothing in Cloudflare was created and
    nothing switched. **Known work for before a wider release, or once
    held photos near a gigabyte**: R2, or Fly's own object storage
    (Tigris, the same S3 code, billed by Fly). What was built stays and
    is tested either way:
    - `boto3` is a server dependency now (it was an extra the image never
      installed). `R2BlobStore` sets region `auto` and v4 signatures, and
      `size()` tells "no such object" (404) from a refusal or a network
      failure, which it raises; `exists` was True/False on any error.
      `keys()` lists the bucket. A test's stand-in client can be passed in.
    - **The original-photo race closed**: the full-size original is written
      after the response; if the photo was deleted meanwhile, the scrub found
      nothing to delete and the original was stranded. It's deleted right
      after writing if the derivative is already gone (on R2 a stranded
      object would stay for good).
    - **Every delete path removes the object from R2**
      (`test_r2_deletes.py`, eleven, the real `R2BlobStore` over an
      in-memory S3): the decay purge, the poster's delete and the day's
      redo, account deletion (photos, avatar, chosen cover), the operator's
      takedown (evidence copied aside first), a cover replaced or reset, a
      rolled-back delete leaving the object, nothing of a deleted account
      left in the bucket; and with botocore's Stubber, the wire call
      (`DeleteObject` to the bucket and key; a 404 is "not there", a 403 is
      raised) and v4 presigned links for region `auto`.
    - **The move** (`server/scripts/move_photos_to_r2.py`, in the image,
      run on the machine): `plan`, `copy` (put, then the size from R2 and a
      SHA-256 of what R2 hands back against the file's; a manifest at
      `/data/var/r2-migration.json`), `verify` (every file and every key
      the database names), `reconcile` (R2 objects the database no longer
      names, deleted only with `--confirm`), `delete-local` (`--confirm`
      only; a file goes only if the manifest has it verified as it is now
      AND R2 has it, checked again right then, with the same size and
      SHA-256; anything else is kept and named). `test_move_photos_to_r2.py`
      (eight): a corrupted copy, a wrong size, a missing object, a file
      changed after its copy, never-copied files, reconcile, all kept or
      handled. 764 server tests.
    - **The runbook, once Ayush has made the bucket and set the keys**:
      (1) deploy this code with the keys staged, `BLOB_BACKEND` still
      local; (2) `plan`, `copy`, `verify`; (3) **the switch, on Ayush's
      yes**: `BLOB_BACKEND=r2`, `BLOB_R2_ENDPOINT`, `BLOB_R2_BUCKET`, with
      the Privacy Policy change in the same release; (4) `copy` and
      `verify` again for anything written before the restart, and
      `reconcile --confirm` for anything deleted between the copy and the
      switch; (5) photos seen loading on a real phone; (6) `delete-local
      --confirm`. Fly's volume snapshots (five days) hold the old copies
      until they expire, inside the policy's seven days.
    - **The Privacy Policy change, on its own (Sentry's later)**, drafted,
      not applied, since it must take effect at the switch: section 6's
      list, "Fly.io, which hosts our server and database" and "Cloudflare,
      which stores photos and the pictures on profiles and journal covers";
      section 7, the server and database in Chicago with Fly.io, photos
      stored by Cloudflare in the bucket's location; "Our database is stored
      on an encrypted disk, and Cloudflare encrypts photos at rest". With it
      a new date, a `PolicyNotice.Revision`, and `PRIVACY_LABEL.md`.
  - **Item 13, a photo can't take the 1 GB machine down** (build 78's
    server; `images.py`). Measured in a process of its own: a 12 MP
    photo took 169 MB to process, a 48 MP one 597 MB (two at once, or
    five or six ordinary ones, would have run the machine out). Now:
    - **Two images at a time** (`IMAGE_JOBS`, `image_slot`): a post,
      an avatar, a cover and the background original all take a slot; a
      third waits up to 20 seconds and is then answered 503 `busy` with
      nothing claimed, so the day is untouched (the phone says "Lots of
      photos are going up right now. Try again in a moment; today's is
      still yours to post."; a queued capture waits for its next try).
      The background original waits up to two minutes, then is let go
      (`event=original_skipped`): nothing reads it.
    - **A large JPEG decodes at a half, quarter or eighth of its size**
      (`_open(longest=)`, JPEG's draft decode), rotated in place, the
      derivative and thumbnail made by resizing rather than from full
      copies, and **the original kept at most 4096 on its longest side**
      (`ORIGINAL_EDGE`). The app sends at most 4096 from the library and
      4032 from an untouched camera shot, so only a larger upload (a 24 or
      48 MP camera photo) keeps a smaller original; the derivative and the
      thumbnail are unchanged. Not asked about separately: it's the
      original nothing reads, made smaller only past 4096.
    - **Measured after**: 12 MP 76 MB, 24 MP 224 MB (at half it would be
      under 4096, so it decodes in full), 48 MP 74 MB. Two at once is at
      most about 450 MB over the app.
    - `test_image_memory.py` (six): never more than two at once; a third
      answered `busy` with no row and the day still free; slots given
      back on a refused image; the original's sizes; a small photo never
      enlarged; a 48 MP photo under 200 MB in a process of its own. 770
      server tests.

- **The opened cover** (build 76, November 16, 2026, a product brief
  from Ayush, "Build the opened-cover state, with the journal editable in
  it"). Phone and server both; **the server is on Fly with it** (open
  items). **Where builds 54 to 72 say a tap on a cover opens its book, or
  that your cover's five bubbles sit under the deck, this wins.** Three
  states now: the deck, the opened cover, the pages.
  - **Answered by Ayush before it was built** (the brief ran into three
    rules): the automatic cover stays keep-free ("Use most kept photo" is
    **Use Automatic Photo**; see the cover rule above, kept a third time),
    and a circle's automatic cover is now the circle's newest photo,
    the same for everyone; **Change Photo is your own journal's only**
    (no uploaded picture the whole circle sees); **a circle's journal
    takes the circle's name as its title** ("Ours" moves to the small
    capitals, where your own name sits on yours) and Rename renames the
    circle, organizer only (the old `PATCH /circles/{id}`, 403
    `creator_only` otherwise); **the week's bubbles only under Mine**.
  - **The transition** (`OpenedCover.swift`; `JournalCovers`): a tap on
    a cover, or the arrow, grows it with `matchedGeometryEffect` (spring,
    response 0.45, damping 0.82), the deck's card swapped for a clear
    placeholder and the grown one drawn over everything, `.identity`
    transitions so it's one card, never a cross-fade (only a fade under
    Reduce Motion). The room behind stays as it was. `CoverCard` now
    fills whatever frame it's given and lays itself out for it (scale
    `min(w/290, h/360)`), so it changes shape as it grows. **Dragging
    down** puts it back following the finger: the card's frame is
    interpolated toward its slot in the deck (each card's frame kept in
    the covers' coordinate space, `CoverSpace`), and past 110 points or a
    fast flick it goes the rest of the way. Also the bar's **Journals**
    back button (`JournalToolbar.coverOpen`) and VoiceOver's escape. A
    book opened from it shuts back to it (`BookView.coverOpen`); coming to
    the tab lands on the deck.
  - **What's on it**: the grown cover, the page's width and about 348
    points tall (less where the room is short; on its side the cover at
    the left and the details beside it, at least 300 points across); an
    edit button (pencil in glass) at its top right; a glass panel with
    **Last written** and a date (`OpenedCoverWords.lastWritten`: Today,
    Yesterday, "Saturday, 14 November", the year when it's another's,
    "Not yet"; never a number), a hairline, and on Mine **This week**: the
    last five local days from the mood store, oldest first, a bubble in as
    much ink as its mark over its day's letter, any of them opening the
    month's sheet; then **Open** (a tap on the cover opens it too; no
    double tap). Mine's "Last written" is your newest written page; a
    circle's is the newest day of its journal you can read
    (`sharing.last_day`, `last_day` on `GET /circles`).
  - **The deck is the cover, name, line, pips and arrow** and nothing
    else: build 65's five bubbles under Mine's name are gone from it.
  - **The edit menu** (shown only when something's in it): **Change
    Photo** (Mine, a `PhotosPicker`; the picture read upright at 2048px
    with no metadata, `LibraryPhoto`, and uploaded), **Rename** (Mine
    always; a circle's for its organizer), **Cover Colour** (only while
    the journal has no photo: Caramel, Terracotta, Ochre, Rose, Olive,
    Sand, `CoverField.Swatch`, each a ground by day and night under the
    journal's own warmth; the ink still worked out from the field, build
    69's rule, and a unit test holds every swatch at 4.5:1 for near-black
    or 3:1 for the off-white title; kept on the phone per account and
    journal, `stanley.coverColours`, so a circle's colour is the
    reader's own), and **Use Automatic Photo** (only once one's chosen).
    A chosen photo is never replaced by the automatic one.
  - **Names**: trimmed, never blank (Save waits; the server's `PATCH
    /me/journal` answers 400 `empty_title`), at most 40 characters so
    they stay on the cover (`journal.TITLE_MAX` and `JournalName.limit`,
    both 60 before; the old `PUT /me/journal/title` keeps blank as "My
    Journal" for older builds).
  - **The server**: `users.journal_cover_key` (added on startup); `POST
    /me/journal/cover` (multipart, the avatar's rate limit; `images.
    process_cover`: upright, 1600px, every bit of EXIF dropped; a new name
    each time, the old file deleted); `PATCH /me/journal` `{title?,
    cover: null}`; `GET /me/journal` carries `cover_chosen`; `sharing.
    cover_photo` reads no keeps for a circle; account deletion deletes the
    file; the export carries it as `journal-cover.jpg`. Tests:
    `test_journal_cover_choice.py` (13) and the cover tests updated (736
    in all).
  - **The Privacy Policy** is November 16, 2026 (the chosen cover: kept
    for you alone, without location or details, until replaced, put back
    or the account deleted; in the export), with a `PolicyNotice.
    Revision`; `PRIVACY_LABEL.md` likewise. Fixed on the way: the policy's
    first section still said "effective November 14".
  - **Accessibility**: the grown cover, the edit button ("Edit Cover")
    and its items, "Last written", each bubble ("Sunday 15, 3 of 5", or
    "not marked"), and Open are each their own element; opening focuses
    the grown cover and posts a screen change; putting it back focuses
    the deck's card and says "Journals". Set in code, **not walked with
    VoiceOver**.
  - **Checked** on the iPhone 17 Pro against a local server on this code:
    the deck on its side and upright (no bubbles), Mine opened on its
    side (dark), the edit menu, a library photo chosen (stored with no
    EXIF) and the automatic cover put back (file deleted), a drag down to
    the deck, the bar's back, Third Floor opened ("Last written" only),
    Open into Ours and back to the opened cover upright, light mode with
    Climbing Club (no photo, near-black ink, "Not yet") and Olive chosen.
    **On the Duo's cover** (light, on its side): the deck's arrangement
    as in build 62, and the opened cover, where the details first wrapped
    "This week" a letter a line and now keep 300 points. The bar's back
    button goes into the rail's "…" there with Letters (one slot; a drag
    down and escape still put it back). **Not seen**: the Duo in dark,
    the transition frame by frame, Rename typed through, VoiceOver, a
    real phone.

- **Every photo of a day, everywhere a day is shown** (build 84, November
  29, 2026, from Ayush: "show every photo of a multi-photo day on every
  surface that currently shows only the first … Do all four in one
  change"). Held, the Today mosaic card, the widget and the journal's
  pages now draw build 81's whole entry. **Where build 81's entry below
  says these show the first photo, this wins.** The layout rule stands:
  never a grid; a person's day is one print or one scrapbook, however many
  photos; nothing anywhere says how many.
  - **One layout, shared.** Build 81's `Scrapbook` moved to
    `ios/Shared/ScrapbookLayout.swift` so the widget compiles it too, made
    generic (`Scrapbook<Item, Cell>`: the pictures, a seed, a shadow, a
    cell to draw each) with its constants in `enum Placement` (generic
    types can't hold static stored properties). Same places and leans as
    build 81: the first print largest to one side, the second over its
    lower corner, the third at the other edge, mirrored by the entry's id,
    so a day lies the same way on every surface. `Stanley/Scrapbook.swift`
    keeps only the `printed` extension. One photo still draws as before
    everywhere.
  - **The mosaic** (Today's "Your week" card): each tile (one page of the
    carousel, one person's day) carries `images` (`serialize.weekly_mosaic`,
    `entry_images`; null with no derivative, as `image` is) and draws two
    or three as the scrapbook in the card's own frame. The page dots are
    the days, as before. `MosaicTile.pictures` falls back to
    `thumb`/`image` from an older server; `seed` is the entry's id.
  - **Held** (You tab): a kept day of several photos is the scrapbook laid
    small in its tile, from the thumbs (`HeldTile`, `thumb(_:)`).
    `/me/anchored` already sent `images` (build 81); `Memory` now reads it
    (`pictures`, falling back to `urls`; a tombstone has none).
  - **The journal's pages**: a held photo's page pastes in the whole day,
    as tall as one print would be and a little wider (`BookPages`
    `photo(_ held:)`, `heldPrint`).
  - **The held viewer** (opened from a page): a day of several photos
    opens as the scrapbook over the dark; a tap on a print brings that one
    up alone, to pinch and pan as before; a tap on the dark beside it goes
    back to the whole day, and from there a tap on the dark closes
    (`HeldPageView.focus`, `day(_:)`; VoiceOver "Back to the whole day").
    Swiping sideways still goes to the next held day.
  - **The widget** (medium and large; the small shows no photos, as
    before): the app writes each shot's first photo as before and the
    day's others, best effort, at 360 points on the long side, named by a
    hash of their path (`WidgetFeed.name`, so removing the first photo
    can't leave a stale file under the old name) and listed in the new
    `Shot.more` (absent from older snapshots). `WidgetDay` reads them only
    for the days it draws and lays them as the scrapbook; with none, it is
    `WidgetPrint` as before. Pruning keeps every file a shot names.
  - **Server**: only the mosaic's `images`. `tests/test_day_photos_build84.py`
    (a tile is the whole day, in order, the first again `thumb`/`image`; no
    key on a tile counts anything); `test_pilot`'s tile key set gains
    `images`.
  - **Still the first photo only, not asked about**: the Returned card on
    Today, a member's profile prints, the journal-entry sheet's thumbnail,
    and covers (one photo by rule). Capture's preview of today's entry is
    unchanged.
  - Seen on the iPhone 17 Pro against a seeded local server (Ruby three
    photos, Theo two, Mae one, the viewer three; Ruby's and Theo's held):
    the mosaic, Held, a journal page, the viewer and its focus, and the
    widget's three sizes in the Debug gallery
    (`docs/day-photos-build84/`). Not seen: dark mode, a large text size,
    the widget on a real home screen, a real phone.

- **The last day's flip clock** (build 83, November 22, 2026, from Ayush
  on seeing build 82 on a phone: "I wanted it like what we had before;
  since now we only have hours left we can have now hours and minutes
  and seconds"). Phone only. **Where build 82's entry below says the
  last day turns its hours on the words, this wins.**
  - With under a day to go (`Journey.lastDay`: `.left(0, _)` and a
    moment to count to, `Journey.until`), the strip reads "India in" and
    under it build 36's flip clock without its days card: three cards,
    Hours : Min : Sec, ticking each second on whole seconds
    (`LastDayClock` in `CountdownRoute.swift`, remade from `eb1077d^`
    in the app target; nothing in `ios/Shared/`, so the widget is
    untouched). Digits in the strip's ink, the cards the atmosphere's,
    labels in the hand.
  - Each digit flips as it changes (0.3 s); the whole clock turns into
    place each time Today appears, as the number does on other days
    (the same roll). Reduce Motion: fades.
  - VoiceOver: unchanged, the strip is one element read as
    `journey.spoken` ("India in 12 hours"); the clock is hidden.
  - Seen on the iPhone 17 Pro against the local server at 11:06,
    reading 12 : 53 : 26 and ticking (`docs/countdown-build83/`), and in
    dark (black cards in the room's rule gray). Not seen: a large text
    size, the turn frame by frame, a real phone.

- **The countdown's number turns into place** (build 82, November 22,
  2026, a product brief from Ayush, "Apply the flip-digit
  treatment from the clock on Today to the India countdown's number").
  Phone only. The flip clock was taken out of Today in build 74, so its
  turn was taken from git (`eb1077d^`, `Countdown.swift`) and remade on
  the strip's words.
  - **When it turns**: each time Today appears (opened, back from another
    tab, the app brought back to the front while Today is showing), not
    only when the value changes: a number that changes once a day and
    turns only at midnight would turn for nobody. `TodayFeedView` keeps
    `countdownRoll` (+1 on appear, and on `scenePhase` going active while
    Today shows) and `countdownRolled`, outside the lazy list, so a
    scroll that takes the masthead off and back, or a redraw, never turns
    it again. `StripWords` takes `.id(roll)`: each roll is a new view that
    starts turned away and turns once in its `onAppear`.
  - **How**: the first number (days, or the hours on the last day) turns
    up from the line about its middle, a quarter turn on x with a little
    perspective, a slight shrink and a fade, `easeOut` 0.45 s after
    0.1 s. One roll, no bounce. A number that changes while Today is open
    (the hours on the last day, a day turning over) flips from the old
    value to the new (`AnyTransition.flip`, 0.3 s). Reduce Motion: no
    turn, a fade.
  - **In the hand too** (inside seven days), a choice the brief left
    open: it's the week the strip is looked at most, and with no card
    behind it, the turn reads as turning the number over on the page
    rather than as a mechanical counter. The plain state turns the same.
  - **Accessibility**: the strip is still one element, read as
    `journey.spoken` ("India in 4 days 10 hours", or the current leg);
    every digit is `accessibilityHidden`. Larger text sizes fall back to
    `JourneyWords`, which wraps and has no turn.
  - **Checked** on the iPhone 17 Pro against the local server, the clock
    moved to 13 days and to 4 days out: a recording, frame by frame,
    shows the 4 turning up once over about 0.3 s on coming back to Today
    from Journal, and not again after scrolling the masthead away and
    back. Fixed on the way: `.font(nil)` on the plain number set the body
    size instead of the line's.

- **Days and hours, to midnight on the 23rd** (build 75, November 16,
  2026, from Ayush on seeing build 74: "we can at least have hours right,
  instead of just days? like 7 days 3 hours. set to say 12 am on the
  23rd"). Phone only; the config on Fly is unchanged. **Where build 74's
  section below says the days turn at the viewer's midnight, or that the
  last day counts hours to the first leg, this wins.**
  - **What it counts to** (`Countdown.departureDay`): the first moment of
    the departure day where the journey begins, from the first leg's own
    date and offset (`2026-11-23T09:00:00-05:00` gives midnight on the
    23rd at -05:00, Bloomington's). One moment, so the words are the same
    in Bloomington and Mumbai (build 74 counted calendar days on each
    viewer's own calendar). A config without legs counts to midnight on
    `target_date` in `target_tz`. Whose midnight was taken, not asked:
    Bloomington's, where the trip begins.
  - **The words**: "India in 7 days 3 hours" (9 PM on the 15th), "India
    in 7 days" on the hour, "India in 1 day 1 hour", "India in 14 hours",
    "India in under an hour"; then **"Leaving today"** from midnight to
    the first leg (9 AM), then the legs as before. Within seven whole days
    both numbers are in the hand. The strip warms toward midnight (over
    eight days); the plane still reaches the journey's part of the strip
    at the first leg.
  - **Tests**: `CountdownJourneyTests` rewritten for it (still 11; 61
    phone tests): 7 days 3 hours at 9 PM on the 15th, the same words in
    Mumbai, the last hours, "Leaving today" until 9 AM, spoken as "India.
    Leaving today", an old config counting to Chicago's midnight.
  - **Checked** on the iPhone 17 Pro against the local server, dark, the
    clock moved to 9 PM on the 15th, 10:20 PM on the 22nd and 3 AM on
    the 23rd (Bloomington).

- **The India countdown as a flight path** (build 74, November 16, 2026,
  a product brief from Ayush, "Make the India countdown nicer";
  screenshots in `docs/countdown-build74/`). Phone, plus the script's
  preset; the server code is unchanged (it hands the JSON on as it is).
  **Where build 35's section below describes the route, the words or the
  flip clock under Today's dateline, this wins**; the widget is as it was.
  - **The strip** (`CountdownRoute.swift`): a 1pt hairline across the
    page, solid behind a small drawn plane (SF `airplane`, light) and
    dotted ahead, stopping short of the plane either side; a dot where
    it began, the journey's stops along its last 40% (filled once
    passed), a ring at the end. The wait (from `start_date`'s midnight
    to the first leg) takes the first 60% and the journey the rest, by
    time, so the plane visibly moves while it's in the air
    (`Countdown.waitShare`). The day's note (build 36) still sits above
    it on its day. **The flip clock and the arc are gone from Today**:
    the brief's words replace them ("plain", "hours, not days").
  - **The journey is in the config** (`Countdown.legs`, `[{words, at}]`,
    each `at` an ISO 8601 moment with its offset): leaving Bloomington
    9:00 AM Eastern on 23 November, Chicago 2:00 PM and in the air 7:30
    PM **Chicago time** (the brief gave no zone for those two; they
    happen in Chicago, so Chicago's was taken; not asked), **a Dubai slot
    with `at: null`**, skipped until filled, so "In the air" runs on to
    landing, and landed 2:30 AM in Mumbai on 25 November. Each leg
    begins at its moment and is shown in the viewer's own zone. The
    script refuses legs out of order, a landing with no moment, a first
    leg not on `target_date` in `target_tz` or a last one not at
    `arrives_at` (so builds before 74, which read those, agree), words
    over 40 characters or with an emoji. A config with no legs (as set
    before this build) is read as "On the way" from the departure day
    to "Landed" at `arrives_at`.
  - **The words** (`CountdownJourney.swift`): before the first leg,
    "India in 9 days", plain, while it's more than seven days off on the
    viewer's own calendar (`LocalDay`); seven or fewer, the number in the
    hand, larger, and the strip warms (`CountdownTone.ink`, the secondary
    turning to terracotta #A84A24 by day and amber #E8A36B at night,
    4.5:1 or more at every step); inside the last 24 hours, whole hours
    ("India in 23 hours", "in under an hour"). Then the leg's own words
    ("Leaving Bloomington", "Chicago", "In the air", "Landed"), fully
    warm. **Never a negative number. "Landed" holds a day**
    (`Countdown.landedHolds`), then the strip goes on its own, and the
    masthead closes up: it isn't a `TimelineView` any more (an empty one
    kept 6pt of the stack's spacing; measured), but a view that's empty
    once it's over, redrawn every 30 seconds while it shows.
  - **A tap opens the journey** (`JourneyCard`, a sheet at medium height,
    one soft haptic, `Haptics.journeyOpened`): the trip's name, where it
    stands, the legs down a line with the plane on it (between two legs
    by how much of the leg has passed), each leg's moment in the
    viewer's time, the leg it's on in the warm ink, and "Arrives Tuesday
    24 November, 4:00 PM".
  - **To VoiceOver** the strip is one button: the day's note, then
    "India in 7 days" or "India. In the air", hint "Opens the journey";
    the plane and the line are hidden. In the card each leg reads with
    "Done", "Now" or "Ahead". Set in code and the strip's words held by
    a test; not walked with the accessibility runtime this time.
  - **A Debug clock**: `STANLEY_COUNTDOWN_NOW` (ISO 8601 with its offset)
    moves the countdown's clock there at launch and lets it run
    (`CountdownClock`); `SIMCTL_CHILD_TZ` sets the viewer's zone.
  - **Tests**: `CountdownJourneyTests` (11; 61 phone tests): more than a
    week plain, a week or less written and warming, days turning at the
    viewer's midnight in Bloomington and Mumbai, the last day in hours,
    each leg in both zones, the Dubai slot filled, landed holding a day
    and then nil, every half hour from 6 to 28 November never negative
    and only forward, the stops along the strip's last part, an old
    config without legs, the spoken words. Server, `test_countdown.py`
    (15 more): the preset's legs and moments, the slot fillable, a
    config without legs, eleven journeys refused, the legs with their
    own circle only.
  - **Checked** on the iPhone 17 Pro against a local server (the preset
    on Third Floor), the clock moved to 13, 16 and 20 November, 10 AM on
    the 22nd, 8:30 AM on the 23rd, each leg, landing's minute, and the
    day after (the rule 440px from the top, as with no countdown); the
    card mid-flight in light; a viewer in Mumbai (TZ Asia/Kolkata) on
    the Chicago leg in dark, strip and card. On the Duo's cover, 16
    November in light and mid-flight in dark. Not seen: a real phone,
    the widget (unchanged, still "N days for Home" with its clock). The
    Release configuration compiles.

- **The sheet's rows lead to their pages; nothing turns the screen**
  (build 73, November 16, 2026, from Ayush, "Two fixes to build 72";
  screenshots and the VoiceOver walk in `docs/omr-standalone-build73/`).
  Phone only. **Where build 72's section below says a day gone by takes
  no tap, or that the covers turn upright while the sheet is up, this
  wins.**
  - **Read-only is the bubbles, not the row.** A day gone by with a page
    written (`state.journalPages`) is a link: a tap anywhere on its row
    closes the sheet and opens your own book at that day's page
    (`JournalCovers.openDay` → `BookView.openDay`, `BookStart.day`). A
    small chevron at the row's end marks it. Its bubbles still can't be
    marked. A day with nothing written takes no tap, and holds the tap
    itself (`onTapGesture {}`): seen on the simulator, a tap on such a
    row, 16 points tall, was handed to the linked row above it. To
    VoiceOver the row's date reads "Thursday 12, go to this day", a
    button (`MarkSheet.spokenGoTo`).
  - **Seen and fixed on the way**: the sheet's dismissal handed back a
    closure from before the book's page was first measured (-18 by 0), so
    the day was looked for in a nine-page book and the book opened at
    today; `openDay` lays the book out with the page as it is now
    (`shown`).
  - **Nothing turns the screen.** Build 72's `Turning.coversShowing(false)`
    while the sheet was up is gone; the covers stay as the phone is held.
    The sheet adapts instead: where the rows would be under 14 points
    (`MarkSheetMonth.fewest`) they keep 22 and scroll, today's row in view
    to begin with, under a heading that stays put. In a compact height
    (a phone on its side) the heading is one line, the month between its
    chevrons, then the question and the five shades, and the sheet's
    column widens to 720 points with the bubbles' columns (up to 84). The
    Duo's cover upright scrolls too now (its rows were 10 points).
    Opening a book still turns the app upright, as since build 58.
  - **VoiceOver, walked** (not heard: the simulator has no VoiceOver).
    As in build 66: a temporary UI-test target turned the accessibility
    runtime on and a Debug probe in the app walked the sheet's containers
    as VoiceOver does, then activated elements as a double tap would;
    both removed after. The order: "Previous month" (button), "November
    2026" (heading), "Next month" (button, dimmed this month), "How was
    the day?", then each day's date and its filled bubble ("Sunday 1, 3 of
    5", selected), a day with a page as "Thursday 12, go to this day"
    (button), a day with no mark as "not marked", today's five buttons
    ("Monday 16, 1 of 5" … with the hint), and Done. The shades, the foot
    and the days to come aren't read. Activating "Previous month" turned
    the heading to October 2026 and "Next month" back; activating
    "Thursday 12, go to this day" closed the sheet and opened the book at
    "Thursday, 12 November".
  - **A Debug hook, kept**: `STANLEY_OPEN_DAYS=1` (with
    `STANLEY_OPEN_URL=stanley://journal`) opens the sheet once, as the
    covers first appear, for a simulator with nothing to tap.
  - **Tests**: `MarkSheetTests` one more (50 phone tests): the link's
    words, the day and nothing more.
  - **Checked** on the iPhone 17 Pro (portrait and on its side) and the
    Duo's cover (on its side) against a local server, light: a tap on
    Thursday 12 opening its page, a tap on Wednesday 11 (no page) doing
    nothing, the scrolling sheet with its one-line heading on its side on
    both, and the same in dark on both (after the upload, November 16).
    Not seen: a real phone, the inner display.

- **The answer sheet stands alone** (build 72, November 16, 2026, a
  product brief from Ayush, "Move the OMR sheet out of the book, and give
  it a heading"; screenshots in `docs/omr-standalone-build72/`). Phone
  only; nothing on the server changed. **Where build 65's section below
  says the sheet is at the end of each month's chapter, or that the
  cover's bubbles open the book at it, this wins.**
  - **Not in any book.** You have several books and one set of days, so
    the month's sheet is gone from your own book (`BookPage.Kind.moods`,
    `MoodMonth`, `BookStart.sheet`, `Book.sheetIndex`, `index(near:)` and
    the book's `openDay`/`markToday` are deleted). It's
    `MarkSheetScreen` (`Moods.swift`), presented as a sheet over the
    covers (`JournalCovers`, `readingDays`), with Done; the covers turned
    upright while it was up (gone in build 73: the rows scroll instead).
  - **Two ways in**: a **card at the end of the deck**, after the last
    journal (`DaysCard`; `CoverJournal.days`, id `days`, only while the
    server keeps marks), and **your cover's five bubbles** (build 65's
    `LastFiveDays`, which the brief calls "This week": the opened-cover
    state it belongs to doesn't exist, and wasn't built, as asked). The
    card is visibly not a book: the page's paper (`BookPaper.page`, the
    night page in the dark) with the form's three registration squares,
    no glass slab, no title page, no foot or volume line; the month's
    name in the hand, the year in small tracked capitals, and the month
    as a calendar of small squares (`MonthSquares`: a week to a line from
    the calendar's own first weekday, no numbers, no weekday letters),
    each in as much ink as its mark, today ringed, days to come barely
    there. Under it "Your days" and "Only you see them", its pip, and the
    arrow that opens the sheet. The room behind it is the plain floor (no
    photo, no warm glow). A long press offers Open.
  - **The heading**: the month and year ("November 2026", SF Rounded,
    the screen's heading to VoiceOver) between chevrons, "How was the
    day?" under it in the hand (`MarkSheet.question`), and the five
    shades as small unlabelled squares (`Swatches`, hidden from
    VoiceOver). The question is the brief's own words; it asks, and
    labels nothing: the bubbles and shades keep no labels or numbers, as
    the locked rule says.
  - **Back through the months**: a swipe sideways (a paged `TabView`) or
    the chevrons ("Previous month", "Next month" to VoiceOver; faint and
    off at either end). From the month you joined
    (`MarkSheet.months(joined:)`, the account's `createdAt`, or the first
    day marked before the profile has come) to this one, and no further
    either way. Only this month's today row takes a mark; every other
    row and every month gone by is there to read. **A day gone by no
    longer turns to that day's page** (it did in the book, build 65's
    "Turns to that day"); the brief makes those rows read-only, and the
    hint is gone. (Restored in build 73 for days with a page written,
    above.)
  - **The rules are unchanged**: today only, the phone's own day, one
    mark, taken back the same day with a second tap, nothing filled in
    after, nothing counted. Each bubble still reads "Sunday 15, 3 of 5".
  - **Tests**: `MarkSheetTests` four more (49 phone tests): back to the
    month you joined and no further, only this month's today taking a
    mark; joining this month, no join date, or one ahead of now leaving
    this month alone; the months on the joiner's own calendar across a
    year; the heading's words held with the rest (no digit, count or
    judgement).
  - **Checked** on the iPhone 17 Pro against a local server (Maya, joined
    July 2026), light and dark: the card at the end of the deck, the
    sheet from the card and from Mine's bubbles, today's third bubble
    tapped (`day_moods` 3 for 16 November) and tapped again (the row
    gone), the chevron to October (no today row), swiping back to July
    with the left chevron off. **On the Duo's cover**, light and dark:
    the card, and the sheet with all thirty rows, heading and foot. Not
    seen: VoiceOver walking the sheet (the heading, the chevrons' labels
    and the bubbles' words are set in code, not heard), the Duo's inner
    display, a real phone.

- **The covers' room evenly veiled, no shadows behind words** (build 71,
  November 16, 2026, from Ayush on seeing build 68's patches: "This kinda
  looks bad"). Phone only; nothing on the server changed. **Where build
  68's section below says the covers' words sit on their own shadow,
  this wins.**
  - **No patch behind any word.** Build 68's soft shadows behind the
    date, the name, its line and the pips (`onItsOwnShadow`, a white
    glow by day and a dark smudge at night) and the blurred lozenges
    behind the slab's small capitals are gone. The words read on the
    room itself.
  - **The room is veiled evenly instead** (`CoverTone.backdropVeil`): at
    night black at 78% (the photo at 22% of its brightness; it was 35%),
    by day the palette's card at 95% (white, or Rain's paler gray), so
    only a tint of the photo shows by day where it used to wash the room.
    Set so the secondary keeps 4.5:1 whatever the photo: 4.6 over a white
    photo at night, 4.8 over a black one by day in plain and 4.55 in
    Rain (worked out, not only measured).
  - **A journal with no photo glows less by day** (`CoverTone.glowNear`
    and `glowFar` take the scheme: 0.09 and 0.06 over the card by day,
    0.30 and 0.18 over the floor at night as before). At full strength
    the top left, where the date sits, took the secondary to 3.6:1 in
    Rain; now 4.5 or more for every warmth the generator makes.
  - **The slab's small capitals** are the off-white at full strength
    (they were 70%; `TextTone.onPhotoLabel` is gone) with a tight
    shadow round each letter (`shadedCapitals`, two passes, black at
    95%: 1.5 and 4 points times the card's scale). On a field with no
    photo, near-black capitals take none, as in build 69.
  - **Measured** (screenshots on the iPhone 17 Pro, the three journals,
    plain and Rain by day, Rain at night, build 68's method): by day the
    date and the line under the name 4.7 to 5.1, the capitals 4.5 to
    9.1; at night the date and line 7.2 to 8.2, the capitals 4.8 to
    12.7. Plain at night is the same black as Rain's, not measured
    apart. The capitals' 4.5 is over the sunset's lilac sky on Mine,
    the least of them. Both seeded photos are the same sunset, so a
    gray photo like Ayush's own wasn't seen. Not seen: the Duo, a real
    phone.

- **Crash reports with no identifier; the policy's notice** (build 70,
  November 15, 2026, from Ayush, "Turn on crash reporting, in this
  order", stopped before step 4: no Sentry account, DSN or token yet).
  Phone only; nothing on the server changed.
  - **The scrub** (`ios/Stanley/CrashReporting.swift`). Sentry is set up
    in one place now, `CrashReporting.configure` (the options that were
    in `StanleyApp.init`, plus `sendDefaultPii = false`), and its last
    line is `options.beforeSend = { CrashScrub.scrub($0) }`. Sentry
    8.58.4, read at its source, adds three things to every report on its
    own: a random **installation id** it keeps in a file, as `user.id`
    whenever the app sets no user (`SentryClient.setUserIdIfNoUserSet`);
    the phone's **time zone and locale** (`contexts.culture`, and
    `contexts.device.locale`); and `contexts.app.device_app_hash`, a
    hash of iOS's identifier for the vendor (found while doing this; the
    brief named the first two). The scrub takes out the user, the
    culture context, any `locale`, `timezone`, `time_zone` or
    `device_app_hash` key in any context, and any value anywhere in the
    contexts, tags or extras that is the installation id, the time zone
    or the locale. `beforeSend` runs after Sentry has added all three,
    and nothing after it adds more but session replay (off), so this is
    what leaves the phone. Crash events go the same way (they're
    captured through the same `prepareEvent` on the next launch).
  - **The test** (`CrashScrubTests`; Sentry is now a dependency of
    `StanleyTests`): starts the real SDK with the app's own
    `configure`, a DSN that points nowhere, and a spy around the app's
    `beforeSend` that records the report before and after and drops it.
    It fails if the installation id, the time zone or a locale value,
    the device hash, or a `culture`, `locale`, `timezone` or
    `device_app_hash` key is in what leaves, or if Sentry stops setting
    an installation id (the sign to read its source again). Checked by
    breaking the scrub on purpose: all eight checks fail. (The time
    zone's check first passed falsely: JSON writes `America/Indiana/…`
    as `America\/Indiana\/…`; the test writes without escaping slashes.)
  - **The policy's notice** (`PolicyNotice.swift`, `PolicyNoticeSheet.
    swift`; `RootView`'s sheet). Section 10's promise ("in the app
    before it takes effect") had nothing behind it, and blocked three
    changes. A sheet, once the profile and circle have loaded, when the
    policy's date is newer than the one this phone acknowledged
    (`stanley.privacyAcknowledged`, a yyyy-MM-dd in UserDefaults): "Privacy
    Policy Updated", the effective date, what changed in plain words (by
    date when there's more than one), "Read the Privacy Policy" (the
    full policy, pushed), and **Got It**, the only way out (it can't be
    swiped away). **Signing in acknowledges the policy as it stands**
    (Welcome says signing in agrees to it), so a new account never sees
    it. Someone signed in from before this build has acknowledged
    nothing and is taken to have read build 40's policy (November 12,
    the last build uploaded), so the pilot is told November 13's, 14's
    and 15's changes the first time build 70 opens. Each change to the
    policy adds a `PolicyNotice.Revision` (its day, its date as the
    policy writes it, what changed). Not asked about: per phone, not per
    account (a sign-in sets it anyway); build 40 as the starting point.
  - **Tests** (`PolicyNoticeTests`, five): the newest revision is
    `Legal.privacyEffective` exactly (so a policy change without a
    revision fails); revisions in order, each saying something, each
    title its day; someone from before told everything since November
    12, newest first; acknowledging ends it; only what's newer than the
    last acknowledged. 45 phone tests in all.
  - **`PRIVACY_LABEL.md`**: the scrub and what it removes, that it must
    stay, and that a failing `CrashScrubTests` after an upgrade means
    fixing the scrub, not relabelling.
  - **Not done, waiting on the account**: the Privacy Policy's new
    wording. It has to name where Sentry keeps reports (US or EU, chosen
    when the organization is made) and for how long (**30 days on the
    free Developer plan, 90 on Team**: the build 69 summary said "usually
    90", which was wrong for the free plan), and say that reports carry
    no identifier. That's a new effective date in `legal.py` and
    `Legal.swift` (`test_legal.py` holds them together), a new
    `PolicyNotice.Revision` with it, and a `fly deploy`.
  - **Seen** on the iPhone 17 Pro against a local server, signed in from
    before this build: the sheet came up after Today loaded, with
    November 15's, 14's and 13's changes; Got It closed it, and it didn't
    come back on the next launch. Not seen: a fresh sign-in passing it
    by, the policy pushed from it, dark mode, VoiceOver, a real phone.

- **The title's ink from its field** (build 69, November 15, 2026, from
  Ayush, "Two fixes"). Phone only; nothing on the server changed.
  - **A journal with no cover photo writes in whichever ink its field
    asks for**: near-black (#1A1A1A) on a light field, the warm off-white
    on a dark one, for the title in the hand, the small capitals (the
    place, the dates, "Vol. I") and the foot's hairline. Always the
    off-white until now, so "Ours" on Climbing Club's caramel field by
    day was about 1.4:1. A card with a photo is as it was.
  - **Worked out, not guessed** (`ios/Shared/CoverField.swift`,
    Foundation only): the field's layers are numbers there (the ground,
    the journal's warmth from its id, the light from the top left, the
    deep at the foot, the slab's glass and sheen), and `CoverTone`
    draws from them. `CoverField.ink` takes the mean luminance under the
    title as each ink would have it drawn (the off-white over the head
    and foot scrims, near-black without them) and picks the ink that
    stands further from it. The mean and not the least: at night the
    sheen leaves the very top left light, and the least picked
    near-black for half the brown fields (tried, and the tests caught
    it).
  - **Near-black drops what was there for the off-white**: no scrims at
    the head and foot, no shade behind the small capitals (each would
    only darken what dark words need light). Small capitals are the ink
    at 85% (`CoverField.darkLabel`: the least that keeps 4.5:1 on the
    lightest and the darkest field), the hairline at 35%
    (`CoverTone.fieldInk`, `.fieldLabel`, `.fieldHairline`).
  - **What the generator makes**: every field by day is light (mean
    luminance under the title 0.54 to 0.59) and takes near-black; every
    field at night takes the off-white. The rule is the luminance, so a
    change to the field's tokens moves the ink with it.
  - **Tests** (`CoverFieldTests`, six; `CoverField.swift` is compiled
    into `StanleyTests`): the generator's whole range at eleven steps of
    hue, saturation and brightness, with the lightest field (amber,
    least saturated, brightest) and the darkest: by day near-black, the
    title over 7:1 everywhere it sits and the small capitals at 85% over
    4.5:1; at night the off-white, the title 3:1 or more (large text)
    even under the sheen; build 68's off-white under 2:1 on the lightest
    field; a journal's warmth pinned to its hash; WCAG's contrast.
  - **Measured** on the iPhone 17 Pro (Climbing Club, Rain): by day the
    title 10.5:1, the place 7.8, "Vol. I" 5.1; at night the title 3.8
    (large text; as it was), the place 6.7, "Vol. I" 7.9. The field is
    the same in every palette (only the room differs), so plain light
    wasn't measured apart.

- **The page's date as furniture; the covers' words on their own
  shadow** (build 68, November 15, 2026, from Ayush, "Two fixes from the
  audit"). Phone only; nothing on the server changed.
  - **The page's date is furniture, not writing.** It's set in the
    small tracked capitals labels have elsewhere (`smallCaps()`), in the
    secondary (`BookPaper.quiet`, which is `TextTone.secondary`), on
    every page, the writing layer, a month's opening page (the journal's
    name) and the answer sheet's month. It no longer competes with the
    entry under it; the hand is for what the person wrote. Build 67's
    full-strength hand is undone (`PageHeading` lost its `color`; the
    page's `headInk` is gone).
  - **Not a bug to chase: the audit's verdict on text in a hand or
    over a picture.** Xcode's contrast audit (`performAccessibilityAudit`)
    failed the page's date in the hand even at #1A1A1A on #FAF8F1 (about
    16:1, measured from a screenshot), and it flipped between runs on
    the same page. It does the same to the covers' slab capitals
    (measured 5.2 to 8.2:1 in every look) and the night's "Shared with
    your circle" (7.7:1). Where it disagrees with the pixels, measure:
    a screenshot, the glyphs' 2nd-percentile pixel against the median of
    the box. As small capitals, the page's date passes the audit in
    Rain, plain and dark on every page tried.
  - **The covers' words sit on their own shadow** (undone in build 71,
    above: the room is veiled evenly instead) (`JournalCovers.swift`;
    the tokens in `CoverTone`). The 60% veil and the photo's bloom are
    as they were. Behind the words in the room (the date over the deck,
    and the name, its line, your last five days and the pips under it):
    a soft shadow (`onItsOwnShadow`, a rounded field blurred by as much
    as it reaches past the words), by day the palette's card (white, or
    Rain's lighter gray, since the secondary is exactly 4.5:1 on Rain's
    floor and a shadow of the floor could reach no further), at night
    black at 60% (`CoverTone.textGround`). Inside the slab, behind each
    small capital line (the place, the dates, "Vol. I"): a soft
    darkening, black at 75% blurred (`shadedCapitals`,
    `CoverTone.capitalsShade`). The photo is untouched wherever no words
    are over it.
  - **Fixed on the way**: the covers' date was dimmer than the secondary.
    Its colour was set outside `smallCaps()`, whose `.secondary` is
    hierarchical, so the date was the secondary of the secondary. The
    colour is set on the text now, inside. (`smallCaps()` with an outer
    colour does this anywhere; the masthead's dateline sets none, so it
    gets the token.)
  - **Measured** (screenshots on the iPhone 17 Pro, plain, Rain and
    dark, each of the three journals' covers): the date 4.7 to 8.2:1,
    the line under the name 5.0 to 8.0, the slab's capitals 5.2 to 8.2,
    the dates and "Vol. I" 6.4 to 8.2. Before, the date in Rain was
    3.6 and the line under the name 4.2. The audit now passes the room's
    words by day; it still fails the slab's capitals and, at night, the
    date or the line now and then, against the measurements (above).
  - **Left**: the title in the hand on a journal with no photo ("Ours"
    on Climbing Club's warm caramel field, by day) fails the audit and
    is light on that field; it wasn't in the brief (fixed in build 69,
    above). Also as asked: the
    small hit areas that aren't tapped, the answer sheet's days to come,
    Letters' badge, and Today's contrast items.

- **The book to VoiceOver, and a darker secondary** (build 67, November
  15, 2026, from Ayush, after an audit of the book). Phone only; nothing
  on the server changed, so nothing to deploy.
  - **What the audit found first** (Xcode's accessibility audit,
    `performAccessibilityAudit`, run from a temporary UI test, since
    Accessibility Inspector's device menu couldn't be reached from here,
    and an in-app walk of the containers as VoiceOver goes through them):
    **the page is not one opaque element.** Each page is a container
    named for itself, its date, words, photos with their captions,
    letters and a shared page's writer each their own element. No
    `children: .ignore` on a page; the swipe, scrub and pinch are UIKit
    recognizers, not views, and add nothing to the tree. What was wrong
    was around the content, and it's fixed:
    - **Turning a page needed the swipe** or the ribbon, an 18pt strip at
      the screen's edge. Every page now takes VoiceOver's three-finger
      swipe (`accessibilityScrollAction`: left is on toward today, right
      is back, as any paged view) and has **Next Page** and **Previous
      Page** actions where there's a page to turn to (`PageTurnActions`);
      each says where it landed ("Saturday, 14 November 2026. Page 64 of
      65", `.pageScrolled`). Checked by sending the scroll up the
      container chain from the page's date, as VoiceOver does, and by
      running the two actions: each turned the right way. The actions sit
      on the page's container, not on the date or the words; whether
      VoiceOver offers a container's actions while a child is focused is
      **not proven** here (the three-finger swipe is, since a scroll goes
      up the chain).
    - **The written words carried two scroll bars** ("Vertical scroll
      bar, 1 page") under every page and each half of a spread: the text
      view that draws them is a scroll view. `InkText` is now one
      element of its own, static text with the words as its label and no
      value, its indicators off.
    - **A letter was read twice**: cream paper's grain was an image that
      took the label meant for the words. The paper is hidden now
      (`CreamPaper`, so for every cream page), and the words say
      themselves once.
    - **The "+" was a button inside a button.** The menu's label is
      hidden; the menu's own button, "Write today's page", is read.
    - **Reading order**: the date came after the page's words, and the
      "+" and the ribbon before the page. Now each page reads its date,
      where it's shared, what's on it (a reflection's words before its
      week's photos), then its number; then the "+", then the ribbon
      (`accessibilitySortPriority`; the ribbon's is on the ribbon
      itself, since on `BookEdge`'s whole stack it made the ribbon's
      element as big as the screen).
  - **The secondary is darker** (`TextTone.secondary` in
    `Shared/Atmosphere.swift`, by day **#6F6A65**, from the brief's
    #8A8580; Ayush: "raise it once there rather than patching this
    screen"). 5.0:1 on the book's page, 5.1 on the floor, 5.4 on a card,
    4.5 on Rain's floor; at night #ABA294 was never short and is
    unchanged. `TextTone.label` by day, and `BookPaper.quiet` (a copy of
    the old one, #6B6560 at night, 3.2:1), are this token now. Every
    masthead's dateline passes the audit; it failed before.
  - **The page's date at full strength** (undone in build 68, next
    section: the date is small capitals now). It isn't the token: it's the
    page's own ink, let down to 70% (62% on other pages), in the hand,
    and the audit failed it on every page. At full strength it passes
    (the writing layer's date too, so nothing changes shade as writing
    begins). The audit still flips on a page's date now and then (the
    same page passing in one run and failing in the next); its pixels
    are #1A1A1A on #FAF8F1, about 16:1.
  - **Left as they were**: the handwriting's size (Dynamic Type for the
    hand is its own pass, as asked); **Today** (its audit flags a
    "Love" image, the flip clock's digits one by one, nested buttons on
    the letter card and "Leave a note" four deep, likely hidden
    elements the UI test lists anyway: for a real VoiceOver pass);
    **the covers' small capitals and date**, which sit on the blurred
    cover photo under a 60% veil (`CoverTone`), so the photo's darks
    fail them whatever the secondary is; **days to come on the answer
    sheet**, faint by design and hidden from VoiceOver; hit areas the
    audit calls small (the ribbon, the page number, the cover's pips,
    none meant to be tapped but the ribbon); Letters' "•" badge.
  - **Checked** on the iPhone 17 Pro simulator against a local server
    (Maya's seeded book): the audit on Today, the covers, today's page,
    written, letter, reflection and photo pages and a spread in Ours,
    before and after; the walk on each page; the turns; the 33 unit
    tests; the Release configuration compiles. The probe, the hook and
    the UI-test target were removed after. **Not heard with VoiceOver
    itself**, and not seen on a real phone.

- **The answer sheet to VoiceOver, taking a mark back, two paths seen**
  (build 66, November 15, 2026, from Ayush, "Accessibility pass on the
  OMR sheet, plus two unseen paths"; the reading order in
  `docs/omr-sheet-build66/voiceover-order.txt`). Phone only: the server
  already did what part 2 asks, and gained tests, not code, so there was
  nothing to deploy. Nothing visible changed.
  - **What VoiceOver reads** (`MoodSheet.row`; the words in
    `MarkSheet`): each row is a container named for its day ("Sunday
    15", `spokenDay`). **Today's row**: its date, then five buttons, each
    its day and its place along the five, "Sunday 15, 3 of 5"
    (`spokenBubble`), the filled one **selected**, with a hint that it
    marks today or, on the filled one, takes today's mark back. **A day
    gone by**: its date as a button that turns to that day ("Turns to
    that day"), then its filled bubble ("Thursday 12, 4 of 5",
    selected); with no mark the date reads "not marked". Its empty
    bubbles aren't read: they say nothing, and five more stops a day
    over a month is noise (the brief's "each bubble" was read as each
    bubble that means something; not asked). **Days to come** aren't
    focusable at all. **The foot** (the month's squares and its line) is
    decorative and not read; it's drawn as one `Canvas` now, since the
    line as a `Text` was still read with `accessibilityHidden` on it.
    The under-photo dots read the same way ("Sunday 15, 4 of 5").
  - **Hiding has to be done at the leaf**: `accessibilityHidden` on a
    row left the bubbles inside that declared themselves elements still
    read (every past bubble came out "selected"). Each piece is now
    spoken or hidden on its own.
  - **How it was checked**: a plain in-process walk of the accessibility
    tree finds nothing unless an assistive technology is attached, and
    XCUITest's own snapshot lists elements marked hidden. So a Debug
    hook walked the containers as VoiceOver does (isAccessibilityElement,
    accessibilityElements, accessibilityElement(at:)) from inside a
    UI-test session, on the iPhone 17 Pro against the local server; the
    hook and the UI-test target were removed after. Not heard with
    VoiceOver itself.
  - **Seen there, and fixed after it** (the same day, in build 67, by a
    second session, whose commit was taken into build 67's branch):
    two silent stops on every page of the book, the ribbon's bead on
    the fore-edge (9 by 9) and a page-sized node with no label. Both
    came from `.accessibilityHidden(grid)` on the page turner, the
    fore-edge and the "+" in `BookView`: with the grid shut it said
    `false`, which isn't nothing in SwiftUI. On the fore-edge it
    overrode the bead's own `accessibilityHidden(true)`; on the
    `PageTurner` it made the representable an element of its own,
    0,0 to 402 by 790, with no label or traits. The three are gone,
    and the grid of small pages is `.isModal` instead, so VoiceOver
    still keeps to the grid while it's open. Walked again the same
    way (a temporary UI test and a probe, both removed): today's blank
    page, a written page (13 November) and the grid, on the iPhone 17
    Pro against a local server; every other element read as before
    ("Write today's page", "Place in the journal", the page's own
    words, date and number, the inks). One stop left, not from the
    book: Letters' sealed-letter dot (a toolbar `.badge`) is read on
    its own as "•", after the Letters button that already says a
    letter is waiting.
  - **Taking a mark back** was already built (a tap on the filled bubble,
    `PUT /moods/{today}` with `level: null`); now held by tests.
    `MarkSheet.afterTap` is the rule (the filled one clears, another
    replaces, nothing on any other row). Server, `test_moods.py`:
    taken back on the owner's own day in Bloomington, Delhi and the
    night the clocks went back; yesterday's and tomorrow's refused with
    the mark left as it was; UTC's day refused; a day with no mark
    cleared harmlessly, nobody else's touched; the photo route's
    take-back today only. Phone, `MarkSheetTests`: the same rule in a
    Bloomington evening, and the spoken words exactly.
  - **The two paths seen** on the iPhone 17 Pro against a local server:
    a tap on the filled bubble of today's row (`PUT /moods/2026-11-15`,
    the day's row gone from `day_moods`, the row and its square empty);
    a tap on Thu 12 turning the book to Thursday 12 November's page; a
    photo posted from the app and its fourth dot tapped (`PUT
    /moods/2026-11-15` 200, `day_moods` 4 with no photo id, `photos.score`
    set on no row anywhere), then the sheet's today row showing the
    fourth bubble filled. The same mark, one store.

- **The answer sheet** (build 65, November 15, 2026, a product brief
  from Ayush, "Add the OMR sheet to the Journal"; screenshots in
  `docs/omr-sheet-build65/`). The month's page of marks, redrawn as an
  exam's answer sheet. **Where build 52's section below describes the
  month's sheet or the dots' store, this wins**; the locked rule above
  has the rule. Phone and server both; **the server needs a deploy
  before the app ships** (the app reads `GET /moods`, which v32 lacks).
  - **The sheet** (`MoodSheet` in `Moods.swift`; its rules in
    `MarkSheet.swift`, compiled into the unit tests): every day of the
    month a row, the date small at the left (a date, not a label on a
    bubble), five bubbles spread across, ringed and filled in pencil
    (one ink; which bubble says the mark). **Faint registration squares
    in three corners** (top left, top right, bottom left). **Today's row
    is the only one that takes a mark**: taller, on a faint band, its
    bubbles stronger; a tap fills one (the soft haptic), a tap on the
    filled one takes it back. Today is the phone's own (`LocalDay`). A
    day gone by is a button that turns to that day's page, its mark as
    it was; **the days to come are faint and take no tap**. At the foot,
    **the whole month as small squares**, one a day, each in as much of
    the one ink as its mark (five neutral steps, lightest to darkest,
    `MarkSheet.shade`; none is an empty outline), over one line in the
    hand: "the whole month, one mark a day". Nothing on it counts,
    totals, averages or says anything about the marks.
  - **Where it is**: at the end of each month's chapter in your own book.
    **This month's is always there** (after today's page, so the book
    still lands on today); a month gone by has one only if a day in it
    was marked. And from **your journal's cover**: under "Only you read
    it", five small bubbles for your last five days, oldest first and
    today last, each shaded by its mark or an empty ring
    (`LastFiveDays`, `MarkSheet.lastFive`, from the same `state.moods`);
    a tap opens your book at this month's sheet (`BookStart.sheet`).
    **Since build 72 neither: the sheet is its own screen** (the next
    section above this one). Never on a circle's cover. The brief's "opened-cover state" was read
    as the cover in view (there's no separate opened or detail state);
    not asked about.
  - **Under a fresh photo** the five dots stay (build 52), marking the
    same day's one mark through `PUT /moods/{today}`, shown only while
    the photo's day is still today.
  - **The server** (`routes/moods.py`): `PUT /moods/{day}` `{level:
    1..5 | null, tz}` sets, changes or takes back today's mark; `tz` is
    required (422 without, 400 `bad_timezone`), and any day that isn't
    the sender's own today is 400 `not_today`; `bad_level`, `bad_day`.
    `GET /moods?from=&to=` is your own marks, oldest first, `{day,
    level}` and nothing else (400 `bad_range`). Builds 52 to 64 still
    mark through `PUT /photos/{id}/score`, which now writes only
    `day_moods` and refuses a photo whose day isn't the owner's today
    (`tz` if sent, else the zone last seen; a build before 65 sends
    none, and its post has just sent it); `GET /me/moods` still answers
    them. **No photo payload carries `score` any more**, the owner's
    own included (the feed, Held, profiles, the week's photos); those
    builds decode it as absent. `ensure_schema` copied any mark a day
    lacked from `photos.score` and cleared the column. Deleting a photo
    no longer deletes the day's mark.
  - **Both documents**: the Privacy Policy (November 15, 2026; the Terms
    unchanged at November 14) says the mark is set on its day only and
    stays when a photo from the day is deleted, no longer "after posting
    a photo" or "delete the photo you left it with";
    `PRIVACY_LABEL.md` the same.
  - **Tests**: `tests/test_moods.py` (24): set and changed on the
    owner's own day in a Bloomington evening, a Delhi small hour and the
    night the clocks went back, the 25-hour day one day, yesterday and
    tomorrow and UTC's day refused, the turn at the owner's midnight,
    taking back only today, one of five, the zone required and real,
    marking without a photo, the sheet and a photo's dots the same mark,
    a stretch read with `from` and `to`, only your own, no circle or
    shared response (Today, circles, the shared journal with a page for
    one person, notes, the question, letters, profiles, Held, Returned)
    carrying any mark key, no field that counts, streaks or averages,
    no notification, the export, and the old copy migrated.
    `test_journal_build52.py`'s mark tests follow the new rule (no photo
    payload has it; deleting a photo leaves it; an older photo can't
    fill its day). On the phone, `MarkSheetTests` (eight): today in
    Bloomington, Delhi and across the clock change; every day a row and
    only today taking a mark; a month gone by taking none; the last five
    days on the phone's calendar; five distinct shades in order; and no
    word the sheet says carrying a digit, a count, a streak, an average
    or a judgement.
  - **Checked** on the iPhone 17 Pro simulator against a local server on
    this code, signed in as Maya with marks seeded: the cover's five
    bubbles in light and dark, a tap on them opening November's sheet,
    the sheet in light and dark, the third bubble of today's row tapped
    (`PUT /moods/2026-11-15` 200, the 15th's square shaded at the foot,
    the cover's last bubble with it). **On the Duo's cover**: the cover
    on its side with the bubbles, and the sheet upright (all thirty rows
    and the foot fit). **Not seen**: a past row tapped turning to its
    day, a mark taken back by a second tap, the dots under a fresh
    photo against this server, VoiceOver, large Dynamic Type, a real
    phone.

- **Whose day it is** (build 64, November 15, 2026, from Ayush: "Sweep
  for the same timezone bug elsewhere", after the capture prompt was
  found turning at midnight UTC). Every day boundary was found and its
  clock named; the rule is that what a person lives as "today" turns at
  their own midnight, in the zone the phone sends (an IANA name, as every
  other request sends it, never guessed from the address), and the
  server's own bookkeeping may stay absolute or UTC. **Phone and server
  both; the server side needs a deploy before this app ships** (open
  items).
  - **Fixed:**
    - *A sealed letter's day* (`routes/letters.py`, `LocalDay.text` and
      `.date`). The phone wrote the picked day out in UTC (picked in a
      Bloomington evening it was sent as the day after; before 5:30 AM in
      Delhi, the day before) and read it back in UTC (shown, and placed in
      the book, as the day before anywhere west of Greenwich). The server
      checked "at least a week" from UTC's today, so the first day the
      picker offers would be refused once the phone stopped sending the
      wrong day. Now the day goes and comes back on the phone's calendar,
      `POST /me/letters/send` takes `tz` (400 `bad_timezone`), and the
      week is from the sender's today. **None, from a build before 64, is
      UTC's today, as it always was**, since that build writes the day out
      in UTC: checked against the zone last seen (the first version of
      this), build 61's picker had its first day refused in Delhi between
      midnight and 5:30 and its last in an American evening, which a test
      now holds (`test_a_build_before_64_sends_no_zone_and_keeps_its_whole_range`).
      The note's and the dates' changes need nothing of an older build.
    - *A note on the board* (`routes/circles.py`). It cleared at the end
      of the zone last seen, which is UTC for someone who writes a note
      before anything else carries their zone (7 PM in Bloomington).
      `PUT /circles/{id}/notes/mine` takes `tz` now, and the app sends it.
    - *A held photo's date* (`serialize.memory_payload`'s tombstone, the
      export's `date` and its file name): the UTC date of the moment, so
      an evening photo in Bloomington was dated the next day and a
      tombstone landed on the wrong page of the book. Now the photo's own
      `local_date`, its poster's day.
  - **Already the person's own, and now held by tests**: the photo slot
    (`physics.local_capture_date`, the zone sent with the upload), a
    journal page (`journal.local_day`, the zone sent), the mark on a day
    (the photo's `local_date`; the month's sheet reads days on the phone's
    calendar), the weekly reflection, Returned, the reminders and digest
    (`tz_last_seen`, as a pass the server starts can only use), Today's
    day marks and "today's moment is out there" (the phone's calendar).
  - **Absolute, rightly**: decay and the purge (hours from the moment, no
    calendar), the 12-hour gap, sign-in tokens, backups.
  - **One moment for everyone, by design (locked rules)**: the question of
    the week (UTC week, open Saturday 00:00 UTC), letters to the circle
    (the last midnight among the members), the countdown (calendar days
    in the trip's own zone, `target_tz`).
  - **Left for a decision** (reported, not changed): *when a sealed letter
    opens* is UTC's day (`deliverable`, `not_yet`): 7 PM the evening
    before in Bloomington, 5:30 AM in Delhi, and whose day it should be
    (the recipient's, most likely) isn't settled when the two are apart;
    and *the weekly mosaic* shows on the circle creator's Sunday and
    Monday for everyone.
  - **Tests**: `tests/test_local_days.py` (22: each case in a Bloomington
    evening, a Delhi small hour and the night the clocks went back; 14
    fail on the old code, and 3 on a fallback to the zone last seen), `LocalDayTests` on the phone (four).

- **Prompts leave the toolbar for the page** (build 63, November 15,
  2026, a product brief from Ayush, "Remove Prompts from the toolbar";
  screenshots in `docs/journal-prompts-build63/`). Phone only (a server
  test was added, nothing on the server changed). **Where build 62 below
  says Prompts is a toolbar item, this wins.**
  - **The toolbar is Letters and the Sunday moon** (`JournalToolbar`).
    Prompts is gone from it, and the sheet it opened (`readingPrompts`,
    the circle journal titled "Prompts") is deleted; the circle journal
    itself (`CircleJournalView`) stays, opened from the circle's name
    atop Today and from Settings → Circle as before. **Letters never goes
    into the overflow**: in the Duo's cover turned on its side the rail
    has one slot, and build 62's Letters and Prompts both went behind "…"
    whatever their `visibilityPriority`. Priorities alone still did that
    with Letters and the moon (high and low, tried). So on iOS 27,
    while the moon shows, Letters is at `.topBarPinnedTrailing`, which
    keeps it in the rail; the system then folds the tab rail to the tab
    on screen (a tap opens it, labelled). **Only beside the moon**:
    pinned on its own, the Duo simulator drew no bar at all (Letters
    gone, the covers laid out as if there were no bar); alone, Letters
    is the one item in the one slot and needs no pin. Below iOS 27 both
    are plain `.topBarTrailing`. In a book (always upright) the rail
    holds back, Letters and the moon.
  - **A suggestion over a new page** (`PromptLine` in
    `BookWriting.swift`, `WritingPrompt` in `WritingPrompts.swift`).
    Writing today's page when nothing is written yet (from a tap on the
    blank page or the "+"), one line of faint handwriting sits on the
    line above where the writing begins (`BookPaper.quiet` at 80%, the
    hand 3pt under the page's), with a small arrow at its end for
    another. **A tap on the words puts them on the page as its first
    line**, in the pen in hand, the cursor on the line under it (the
    room the suggestion had is given back without a slide, its words
    now standing where it stood). **Ignored, it costs nothing**: the
    first letter written takes it away and the page slides up a line
    into its place (0.25s; none under Reduce Motion), so the words are
    where the kept page will have them. Not on a page already written,
    an older page, or once taken or written past. Never stored or
    tracked; nothing counts it.
  - **The words were the circle's forty questions of the week**, mirrored
    from `journal.QUESTIONS` into `WritingPrompt.all`
    (`tests/test_writing_prompts.py` failed if they drifted, as
    `test_legal.py` does for the Terms). Since build 95 they're the app's
    own, each shortened to fit its line, and that test is gone (the
    entry "Every suggestion fits its line"). The questions, their weekly
    turn for the circle and `DailyPrompt` (the capture's whisper) are
    kept as they were. **The turn**: the day's first suggestion is fixed
    for the day (days counted on the phone's own calendar), the arrow
    steps to the next, round to the start. **One line, always**: a
    suggestion that won't fit beside the arrow with its hand at 80% is
    skipped, so on the Duo's cover (a 308pt column) about a dozen of the
    forty are offered, about half on an iPhone 17 Pro, more the wider
    the page. The brief
    didn't name the content; the questions were the content behind the
    Prompts item, so they're what the page offers. Not asked about.
  - **Unit tests** (`WritingPromptTests`, six more, twelve in all): the
    same all day and the next tomorrow (late evening included, which
    `ordinality(of: .day, in: .era)` got wrong: it turns at midnight
    UTC); every suggestion before any comes again; only what fits; none
    when nothing fits; the only one that fits offered again; forty
    distinct, one line, no number.
  - **Checked** on the Duo's cover (iOS 27.1), light: upright with Letters
    and the moon; on its side with both (pinned, the tab rail folded,
    and opened), and on a weekday with Letters alone and the full tab
    rail; a book open; and coming back from a book to the covers. The
    writing page in light and dark: the suggestion, the arrow bringing
    another, a tap putting it on the page, and writing past it. On the
    iPhone 17 Pro (iOS 26.5): the covers with Letters and the moon in
    the top bar, and the writing page. The Release configuration
    compiles. **Not seen**: the inner display (as before), VoiceOver
    reading the suggestion, a real phone.

- **The covers to Apple's iPhone Duo guidance** (build 62, November 15,
  2026, a product brief from Ayush, "Rework the Journal cover screen to
  Apple's iPhone Duo guidance"; screenshots in `docs/journal-duo-build62/`).
  Phone only. **Where builds 54 to 58 below say otherwise about the
  Journal tab's chrome or the covers' layout, this wins.**
  - **A real toolbar** (`JournalToolbar` in `JournalChrome.swift`; build
    57's `ChromeCapsule` and build 54's `JournalTopBar` and glass circles
    are deleted). The Journal tab is a `NavigationStack` (`MemoriesView`;
    the tab bar stays outside it). Letters, the Sunday moon and Prompts
    (gone since build 63, above) are toolbar items, each a `Label` with a title and a symbol, at
    `.topBarTrailing` with no spacing of ours; Letters is a `ToolbarItem`
    with `.visibilityPriority(.high)` (iOS 27), the rest a
    `ToolbarItemGroup`. Its mark while a letter is sealed is a `.badge`
    of a dot, never a number. In a book, back to the covers is a
    `.topBarLeading` item and "Mine" and "Ours" the `.principal` one; the
    toolbar hides while a page is written or the grid is open. The system
    places it: a bar along the top on an iPhone, **the rail on the Duo's
    cover display**. The glyphs' ink is resolved for the screen's light
    or dark before it's handed over (`JournalToolbar.settled`): the
    bar's glass resolved Stanley's dynamic colors in a context of its own
    and drew them in the day's ink at night. The date is content on the
    covers, and the page's head moved up under the real bar
    (`BookLayout.headY` = safe top + 16, `tagY` + 33, `contentTop` + 44;
    `barY` is gone).
  - **`ArrangementView`** (iOS 27.1): primary the paged deck, secondary
    the name, line, pips and arrow, `.split` on both axes, the deck at a
    0.62 ratio. Build 58's `landscape` branch, its window and its centered
    row are gone. Below 27.1, `CoverArrangement` (a small `Layout`) splits
    the same two by the room's shape. **Seen on the Duo's cover on its
    side: the split keeps only its primary** (the deck was given the whole
    594 by 388 room, the second part never laid out), whatever the
    minimum sizes or ratio; so when the deck is handed the whole
    arrangement it lays the two out itself with `CoverArrangement`, and
    the name and the arrow never go. `Turning` (the covers may rotate)
    stays: it's what lets a phone show the wide layout at all.
  - **Reserved regions** (`Reserved` in `JournalCovers.swift`, from
    `GeometryProxy.reservedRegions`, iOS 27.1): anything covering an edge
    (`.occlusion`, the outer camera) is cut from the deck's and the row's
    room; a fold (`.division`) standing through the deck with room either
    side puts **one card each side, the fold in the gap** (two visible,
    an even number), lying across or near an edge sends the deck to the
    larger side; the row keeps to the roomier side of a fold
    (`Reserved.side`). A Debug-only stand-in, `STANLEY_FAKE_FOLD=standing`
    or `lying`, adds a 48pt band down or across the middle of the screen,
    for seeing what only a folding device reports; it's generic, not a
    Duo path.
  - **Sizes**: the card is 74% of the deck's room across in a compact
    width and 56% in a regular one, held to 290:416, no taller than the
    room, at least 38pt of neighbour either side; the words under it
    scale with the card. No fixed card size, no device or display check
    (none was found in the covers; the dock and the island were always
    safe-area insets).
  - **Kept as it was, checked**: the backdrop (build 58) under the bars
    and the rail, cross-fading as the deck pages; symmetric peeks.
  - **Checked**, light and dark: **the Duo's cover display (iOS 27.1, the
    one simulator that runs `ArrangementView`)** upright (deck over row,
    Letters and Prompts in the rail with the badge) and on its side (the
    collapsed arrangement laid out by the deck, the tab dock and an
    overflow "…" in the rail: there's room for one toolbar slot there, so
    Letters goes into "…" with Prompts, priority or not), with the
    stand-in fold (two cards, the row clear of it), and a book open (back
    and the two marks in the rail, "Mine" and "Ours" along the top). **The
    iPhone 17 Pro (iOS 26.5, so the fallback layout)** upright and on its
    side, a book open, the stand-in fold. **The inner panel's sizes on an
    iPad Air held to 669 by 951 and 951 by 669** (iOS 27.0, fallback
    layout, regular width; device family widened and Debug hooks for the
    run, none kept), with folds standing and lying. Unit tests (6) pass;
    the Release configuration compiles.
  - **Not seen, and why**: the Duo's inner display in any pose,
    partially folded, and a real reserved region. Xcode 27.1's Device
    Hub, SimulatorKit and CoreSimulator have no fold, hinge or posture
    control (searched again for this build), the inner panel stays
    black, and no iPad can run the 27.1 runtime. A real phone.

- **Asking to notify, moved** (build 61, November 14, 2026, "Move the
  notification permission request", from Ayush; screenshots in
  `docs/notify-ask-build61/`). Build 60 asked iOS the first time the
  Journal tab was opened; iOS asks once ever, and a new user didn't yet
  know what for. Phone only.
  - **The moments** (whichever comes first): you come upon a letter or a
    page written to you that you hadn't come upon before (Letters opened
    with it in view, or Ours open with a page for you), or you send a
    letter or write or move a page to one person (`AppState.sendLetter`,
    `writeToday`, `sharePage`). "Receiving" is when you see it, not when
    it reaches the phone, so a letter waiting at launch doesn't make the
    sheet a launch prompt; not asked about.
  - **The soft sheet first** (`AskToNotifySheet`, presented by UIKit over
    whatever is showing, like `Spoken`, and held until a choice): an
    envelope, "Stanley only notifies you when someone writes to you
    directly.", **Not now** and **Continue**. Only Continue calls iOS.
    Not now is offered again at the next moment, **at most twice more,
    then never**; the same letter seen again isn't a new moment. Nothing
    is offered once iOS has its answer, Continue was chosen, or Written
    to You is off.
  - Kept per account on the phone (`AskToNotify`, JSON in UserDefaults
    under `stanley.askToNotify.<id>`): Not now's count, Continue, and the
    ids already come upon. A phone signed into by someone else starts
    fresh.
  - **The app has unit tests now**: `StanleyTests`, a logic bundle with
    no host app (`xcodebuild test -scheme StanleyTests`), compiling
    `AskToNotify.swift` alone. Six tests: offered only while iOS hasn't
    answered and the switch is on; Continue the last offer; Not now
    re-asked twice, then never; only something new written to you is a
    moment; kept across launches; the line has no number.
  - Settings' switches still ask iOS when one is turned on (build 18).
  - **Checked** on the iPhone 17 Pro simulator with the app reinstalled
    (iOS undecided), against a local server: nothing at launch, nothing
    on opening the Journal tab; Theo's letter came upon in Letters
    brought the sheet; Not now closed it with no iOS prompt; Letters
    opened again with the same letter offered nothing; Priya's new letter
    brought it again; Continue brought iOS's prompt. **Not seen**: the
    sending moments, a page for you in Ours as the moment, the third Not
    now ending it (the unit tests cover the count).

- **Written to You, corrected** (build 60, November 14, 2026, "Two
  corrections to build 59", from Ayush). Where build 59's section below
  says otherwise, this wins.
  - **Letters answer to no circle's mute.** Build 59 quieted a letter
    if the recipient had muted any circle they shared with the sender;
    that link is gone (`send_letter_notice`). The per-circle toggle is
    now **Mute Pages Written to You**, in Settings → Circle and on the
    cover's long-press, and quiets one-person pages in that circle
    only; the footer says letters aren't muted there.
  - **On by default.** `users.written_to_you` (null = on), the API's
    `journal_posts_enabled` reading and writing it. Existing accounts
    got the default: the column is new, so it's null for everyone. No
    released build had shown the old switch (TestFlight is at build 40),
    so nobody on Fly had chosen anything to lose. The app asks iOS for
    permission the first time the Journal tab is opened
    (`AppState.askForWrittenToYou`), once, and only if the switch is
    on; build 18's rule was to ask only when a notice is turned on,
    which this switch never is. Not asked about as a product decision.
  - Both documents and `PRIVACY_LABEL.md` say Written to You is on
    until turned off, and that a page's notice can be muted per circle
    and a letter's can't.
  - **Tests**: on until turned off, off and back on, an old account
    reading as on, a muted circle quieting its pages and not a letter,
    a letter reaching someone who muted every shared circle, and the
    two older tests that said a page for one person and a letter
    notify nobody (true only while the switch was off by default) now
    say they notify their recipient alone. 649 pass.
  - **Checked** against a local server on this code: the existing
    database's eight accounts all read as on; with Third Floor muted,
    Maya's letter still sent Ruby "Maya Chen sent you a letter"; the
    renamed toggle and its footer in Settings on the iPhone 17
    simulator. Not seen: the iOS prompt on a first visit to the Journal
    tab (this simulator had already answered it).

- **Written to You** (build 59, November 14, 2026, a product brief from
  Ayush, "Reverse one locked rule, narrowly"). The notifications rule,
  above, has the rule itself; it supersedes build 51's "no notification
  when someone shares" and build 57's notice for every page in a
  circle's journal. Phone and server both.
  - **The server** (§10 N7 in `notifications.py`):
    `send_journal_page_notices` now returns at once unless the page is
    for one person; `send_letter_notice` (new) is called from `POST
    /me/letters/send` after the letter is flushed, delivered after the
    response like the rest. Words: "{name} wrote you a page", "{name}
    sent you a letter" (the display name; no circle's name any more).
    Payloads: `journal_page` and `circle_id` for a page, `letter` for a
    letter, beside `aps.alert` and nothing else. `notification_log`
    gained `sender_id` (added on startup), and the quiet hour is one
    from each sender to each recipient, pages and letters together
    (it was one per journal per person). A letter is quiet if the
    recipient muted any circle they share with the sender. Letters to
    the circle never notify.
  - **On the phone**: Settings → Quiet's switch is **Written to You**
    ("When someone writes you a page or sends you a letter, at most
    once an hour from each"); Settings → Circle has **Mute Pages and
    Letters** for the circle on screen (the same flag as the cover's
    long-press, which says the same words now). The banner shows an
    envelope for a letter; a tap on it, or on the system notification,
    opens the Journal tab's Letters sheet (`LettersPage(asked:)`: a
    letter whose day has come opens to be read, an opened one turns
    the book to it, a sealed one is there waiting). A page still opens
    Ours at it (`Push.JournalNotice.About`).
  - Both documents say who's told what (the same date, November 14).
  - **Tests**: `test_journal_notices.py` rewritten to the new rule (32):
    a whole-circle page tells nobody however it got there, nor a page
    moved to another circle's book; a private page tells nobody, not its
    writer; a page for one person tells them alone; a letter tells only
    its recipient; letters to the circle tell nobody; a mute in one
    circle quiets that circle's pages and any letter between people who
    share it; one an hour from each sender to each recipient (a letter
    inside the hour of a page dropped, another sender not); no digit in
    any notice's words, and no badge, sound, count or number in any
    APNs payload.
  - **Checked** on the iPhone 17 simulator signed in as Ruby, against a
    local server on this code: Theo's page shared to Third Floor sent
    nothing (Ruby had the switch on); Theo's letter sent Ruby "Theo
    Brooks sent you a letter"; that payload with `simctl push` showed
    the banner with an envelope, and a tap opened Letters with Theo's
    sealed letter; Mute Pages and Letters turned on in Settings, and
    Maya's letter then sent nothing. **Not seen**: a real push from
    APNs, the system notification tapped, a letter whose day has come
    opened from a notice.

- **The cover screen's room, its peeks, and the covers on their side**
  (build 58, November 14, 2026, a product brief from Ayush, "Three fixes
  to the Journal cover screen"; screenshots in
  `docs/journal-backdrop-build58/`). Phone only; nothing on the server
  changed. **Where build 56's section below says the room is the
  palette's floor, or that the next card's edge shows only at the
  right, this wins.**
  - **The room behind the cards** (`CoverBackdrop` in
    `JournalCovers.swift`; its numbers in `CoverTone` in
    `Shared/Atmosphere.swift`). A journal with a cover photo lays it
    under everything, full bleed (under the status bar, on under the
    tab bar's band and a side dock), filled, blurred 60pt and veiled:
    **at night black at 65%, leaving the photo at about 35% of its
    brightness, as the brief asked; by day the floor at 60%**, so the
    room stays light and the words under the cards keep their dark ink
    (the brief only described the dark room; not asked about). A
    journal with no photo glows with **its own warm colour**
    (`CoverTone.warmth`: an FNV-1a hash of the journal's id, never
    Swift's `hashValue`, which changes each launch; hues from orange-red
    to amber), two soft radial gradients over the floor, top left at
    30% and bottom right at 18%; never flat black or gray. The empty
    card's field takes the same warmth in place of the palette's
    accent, so card and room agree. **Paging cross-fades the room** as
    the deck moves (iOS 18 and up, from the scroll's offset,
    `ScrollProgress`; on iOS 17 it fades as each card settles).
  - **The card in view is always centered**, with an equal sliver of
    the one before and the one after (about 37pt on a 17 Pro); the
    first and the last show only the neighbour they have and don't
    move over. The card is held to leave at least 24pt of each
    neighbour.
  - **On its side** (any room wider than it's tall; `landscape`): the
    cards and one row under them are centered as a group, across the
    room between the leading safe edge and the trailing one (a dock's,
    which on the Duo's cover moves to the left when it's turned) and
    down between the date's line and the tab bar. The card is sized
    from the room's height. The deck shows through a window a little
    wider than the card (40% of a card each side), its edges fading
    out, so each neighbour shows the same. The row is the journal's
    name over its line, then the pips, then the arrow at its right.
    The date's line spans at least 360pt there. "That row" in the
    brief was read as one row of title, subtitle and pips; not asked.
  - **Turning** (`Turning` in `JournalCovers.swift`, the app
    delegate's `supportedInterfaceOrientationsFor`). The app had been
    portrait only since the QA audit (build 30), so nothing could be
    seen on its side. **Now the covers alone may turn**: the plist
    lists both landscapes, and the app delegate allows them only while
    the covers are on screen. Opening a book, or going to another tab,
    turns the app upright again (`requestGeometryUpdate`); every other
    screen, launch included, is portrait as it was. Not asked about as
    a product decision; take the two landscapes out of `project.yml`
    to lock it again (the landscape layout still applies to any room
    wider than tall). A turn keeps the journal in view (the scroll
    position is set again when the card's size changes).
  - **Checked**: on the iPhone 17 Pro simulator, portrait in light and
    dark (a kept photo's bloom, paging to Third Floor with a peek each
    side, the empty Climbing Club's glow with one peek on the left),
    and landscape in light and dark (the first and the middle journal,
    turning both ways on the middle one, and a book opened on its side
    coming upright); on **the Duo's cover**, portrait and landscape,
    light and dark; and **the inner panel's size on the iPad mini
    proxy** (the device family widened and the app held to 669 by 951
    and to 951 by 669 for the run, with Debug hooks to sign in and open
    the Journal tab; none of it kept), light and dark, the middle
    journal on its side with both peeks. The Release configuration
    compiles. **Not seen**: the Duo's inner display itself (open
    items), the iOS 17 fade, a real phone, VoiceOver.

- **Journal Entries, one capsule, inks at night** (build 57, November 14,
  2026, a product brief from Ayush, "Four changes"; screenshots in
  `docs/journal-notices-build57/`).
  - **Journal Entries** (the notifications rule, above, has what it
    sends and to whom). **On the phone**: a switch in Settings → Quiet,
    "Journal Entries" (off; shown only when the server knows it), and the
    footer counts six; **Mute This Journal** / Unmute in a circle's
    cover's long-press menu, and "· muted" under the cover. Off the app,
    it's a system notification; **with Stanley open it's Stanley's own
    banner** (`JournalBanner`), a glass capsule sliding down from the top
    with the words and nothing else, gone after seven seconds or a swipe
    up (`Push.willPresent` keeps the system's away for these). **A tap on
    either opens the page**: the payload carries `journal_page` and
    `circle_id`; the app makes that circle the one on screen, fetches
    its book again and opens it at the spread or single holding that
    page (`Push.onOpenJournalPage`, `AppState.openJournalPage`,
    `BookView.openNoticed`); a tap that arrives on a cold launch waits
    for the app.
  - **One control for Letters and Prompts** (`ChromeCapsule`): a single
    capsule of the same glass with both glyphs (and the week's moon on
    Sunday evening) inside, a 0.5pt hairline between, each part a 44pt
    target, the red dot on Letters. It sits right-aligned **on the
    date's line**: in a book the page's date at the left and the
    capsule's right edge on the writing's margin (back and "Mine"/"Ours"
    on the line above); on the covers the day's date at the left with
    both edges on the card's, so the three line up.
  - **The words' colors are tokens** (`TextTone` in `Atmosphere.swift`,
    which moved to `ios/Shared/` so the widget has them too): by day
    `#1A1A1A`, `#8A8580`, `#B5B1AC` as they were; **at night `#F2EADC`
    and `#ABA294`**, a tertiary `#6E675D`, labels at 70% of the first;
    `onPhoto` (`#F2EADC` in both rooms) for words laid on a photograph.
    `DarkRoom.ink`, `.quiet`, `.quietest` are these, so every screen has
    them through `darkRoomInk()`; the white text there was (the held
    photo's viewer, the double-tap heart, the avatar crop, onboarding's
    faces, capture's hint, the covers) is `onPhoto` now, and the
    journal's black ink at night is `#F2EADC`. Nothing written is
    `#FFFFFF` in the dark. **The night's secondary is brighter than it
    was** (`#ABA294` for `#6B6560`), across the app.
  - **The cover reads its colors from there** (`CoverTone`: the slab, its
    edge, sheen and hairline, the scrims, the empty journal's ground and
    light, the shadow); `JournalCovers.swift` holds none of its own.
  - **Checked**: on the iPhone 17 Pro and iPhone 17 simulators with two
    accounts against a local server on this code. Ruby turned Journal
    Entries on in Settings (iOS asked, she allowed); Maya moved today's
    page into Third Floor's book from her phone; the server logged one
    notice, "Maya Chen wrote in Third Floor", for Ruby alone. That
    payload, sent to Ruby's phone with `simctl push`: with Stanley open,
    the banner, and a tap on it opened Ours at the spread with Maya's
    page; with Stanley in the background, the system notification on the
    lock screen. With the first notice moved two hours back, Theo
    sharing notified Ruby; Priya writing inside the hour did not. Ruby
    muted Third Floor from its cover ("· muted"), and Theo sharing after
    the hour sent nothing; unmuted, it did again. Light and dark: the
    covers and a book with the capsule on the 17 Pro and the Duo's cover,
    and the covers at the inner display's width (669pt) on the iPad
    proxy. **Not seen**: a tap on the system notification opening the
    page (the simulator tool's taps don't reach Notification Center; the
    code path is the banner's), a real push from APNs, the Duo's inner
    display itself, VoiceOver.

- **The cover screen, fixed** (build 56, November 14, 2026, a product
  brief from Ayush, "Five fixes to the Journal cover screen"; screenshots
  in `docs/journal-covers-build56/`). **Where build 54's section below
  says otherwise about the cover screen, this wins.**
  - **The photo is on the card, the room is the palette's.** Each card is
    its cover photo filling a 30-cornered card, with the slab of glass
    laid over it (20% white by day, 8% at night with the 0.5pt white edge
    carrying it, the sheen across its top left) and a dark scrim only
    under the words at its head and foot. The room behind is the
    atmosphere's own floor, cream by day and black at night, as every
    other screen is; build 54 had the photo full bleed with the room
    always dark. The glass circles (marks, arrow) take the palette's
    hairline by day; the band under the tab bar is a wash of the floor.
  - **A cover always has a picture.** The server sends a signed link
    with each cover (`cover_url`), so a cover no longer depends on the
    photo being among the reader's held ones, and it renews with the
    other links. Nothing kept: the journal's newest photo still in the
    light (above). No photo at all: the palette's warm field, a graded
    caramel by day and a brown at night, never gray.
  - **Every journal is a real card**: a horizontal paging scroll
    (`scrollTargetBehavior(.viewAligned)`), one card each; the next
    card's edge shows by the content margins, and a swipe brings it.
    The pips follow the scroll (`scrollPosition`). Build 54's peek was a
    drawn rectangle that couldn't be swiped to.
  - **No dates on an empty journal**: the foot's left is blank until
    there's a first real entry (your book: its first page, reflection or
    keep; a circle's: `first_day` from the server, the first shared page
    you can read, none while it's empty). "Vol. I" stays at the right.
  - **The card is sized from its room**: 74% of the width, held at 290 by
    416, never over 420 wide, smaller only where the room's height can't
    hold it (the Duo's cover). The title, the capitals, their tracking,
    the hairline, the corners and the shadow scale with it. Once there's
    room the card is centered, the next card's edge still showing. The
    room stops at the Duo's side dock, and the cards are masked at its
    edge, so the next card is never under the dock.
  - **Checked**: the iPhone 17 Pro simulator in light and dark (Mine over
    a kept photo, paged to Third Floor with its own picture and dates,
    to an empty Climbing Club with the warm field and no dates, and the
    arrow opening it); the **Duo's cover** in light and dark; and **the
    inner display's width on the iPad mini proxy** (the app held to
    669pt, device family widened for the run and put back), light and
    dark: the card 370pt wide, centered, the labels scaled. **The Duo's
    inner display itself still can't be shown on this Mac** (open items).

- **The covers in glass** (build 54, November 14, 2026, a product brief
  from Ayush, "Redesign the Journal tab around a cover screen";
  screenshots in `docs/journal-glass-build54/`). **It replaces build
  52's cloth covers** (the next section's first two points: the books
  on the table, their thickness, the swipe down is kept) **and moves
  Letters, Prompts and the "+"**. Phone and server both.
  - **The cover screen** (`JournalCovers.swift`): the Journal tab lands
    here. Journals are paged sideways (`TabView`, `.page`, no dots of its
    own): **Mine** first, then one for each circle you're in (only with a
    shared journal on the server). Each is its cover photo full bleed
    (under the status bar, stopping at the tab bar), under a scrim from
    the foot (black 0.72, 0.1 in the middle, 0.28 at the top), or a flat
    `#2B3430` with nothing kept yet. Over it a **slab** 290 by 416, corners
    30: `.ultraThinMaterial`, a 0.5pt white edge at 55%, a white sheen
    across its top left (40% to nothing), a soft shadow down and right.
    In the dark the fill is 8% white instead (material over black goes
    muddy) and the edge carries it. On the slab: your name, or the
    circle's, 8.5pt capitals tracked 2.6; the title in the hand at 44pt
    (your journal's name; "Ours" for a circle's); a hairline at 45%; the
    dates it covers ("Sep 2026 – now": your book from its first thing, a
    circle's from the day you joined) and "Vol. I". The **next slab's
    edge** shows 56pt wide at the screen's right. Under the slab: the
    name ("Mine", the circle's), a line ("Only you read it", "Shared with
    your circle"), **pips** drawn by hand, and a **44pt glass arrow**
    that opens it, as a tap on the slab does. A long press on your
    title renames it. On a regular width the slab grows 1.35 times; on a
    short screen (the Duo's cover) it shrinks to fit, no smaller than
    0.7.
  - **Opening**: the book is pushed in from the right; **back** (the
    bar's chevron) returns to the covers, as does build 52's swipe down
    and VoiceOver's escape. Opening a circle's journal makes that circle
    the one on screen first (the shared journal is the circle on
    screen's), so Today follows. **"Mine" and "Ours"** stay in an open
    book, in the top bar between back and the icons (the one open in the
    accent), to move between your book and the circle on screen's
    without going back to the covers.
  - **The chrome, the same on every Journal screen** (`JournalChrome.
    swift`): the top bar's marks are **34pt circles of glass** (material,
    0.5pt white edge; 8% white in the dark) in 44pt targets: **back** at
    the left in a book, **Letters** (the red dot while one is sealed),
    the week's moon on Sunday evening and **Prompts** at the right, on
    the covers and in the books (they were at the foot of the page,
    builds 49 to 53). The **"+" is a 61pt glass circle** with a 32pt plus
    drawn at 1.6pt, at the foot of the page on the right; its menu is
    build 52's three destinations, untouched. **Under the tab bar**, glass
    with a hairline along its top (`TabBarGlass`), over a wash of the
    page's paper in daylight. **Paper gets none of it**: no blur, sheen
    or stroke on a page. The page's head moved down under the bar (the
    date at 64pt under the status bar, the first line at 92pt; the foot
    band is 76pt for the "+"), so a page holds a few lines fewer.
  - **Ruled lines** are in **Settings → Journal** now ("Ruled lines",
    the same `stanley.ruledPaper`, off by default); build 52 had them
    under Appearance.
  - **Fixed on the way**: iOS 26's tab bar takes its light or dark from
    the scrolling page beneath it, so with the cover pager running under
    it the bar went dark and the selected tab's ink vanished (the
    trouble of builds 31 and 39); the covers stop at the bar, and the
    band under it is frosted paper in daylight.
  - **The server**: `sharing.cover_photo_id`; `GET /circles` entries
    carry `cover_photo_id` and `since` (the day you joined, on your own
    calendar); `GET /me/journal` carries `cover_photo_id`. Tests in
    `tests/test_journal_covers.py` (your own newest keep, never anyone
    else's however many kept it, a cover per circle and yours across
    them, a deleted photo or one across a block not a cover, nothing
    counted); `test_many_circles.py`'s exact keys updated.
  - **Checked on the iPhone 17 Pro simulator** against a local server on
    this code, light and dark: Mine's cover over a kept photo, paging to
    Third Floor's (its own dates, the second pip, no peek as the last),
    the arrow opening Ours with the glass bar and the "+", back to the
    same cover, Mine opened at today's page, the "+" menu, writing under
    the moved head, and Settings' Journal group. **On the Duo's cover
    display**, light and dark: the covers. The Release configuration
    compiles. **Not seen**: a cover with nothing kept (the flat field)
    on screen, a second circle's cover, the Duo's inner display (the
    slab growing), VoiceOver, large Dynamic Type, a real phone, Fly.

- **The covers, a page for one person, ruled paper, the dots** (build 52,
  November 14, 2026, a product brief from Ayush, "Redesign the Journal
  tab. Four changes."; screenshots in `docs/journal-covers-build52/`).
  **Where the sections below (builds 46 and 51) say the tab lands on
  today's page, or that pages are ruled, this section wins.** Phone and
  server both; **the server side needs a deploy** (open items).
  - **The cover is back, as an object** (`BookCovers.swift`). The tab
    opens to two books on the table, side by side: your own and "Ours".
    Each is drawn: a spine down the left with a cylinder's gradient and a
    hinge groove; the page block showing along the right, leaf by leaf,
    a little uneven, and the back board's edge behind it; a linen weave
    in the cloth (`Weave`, seeded, so a cover is drawn the same each
    time); the title and the name under it **debossed** (the cloth a
    shade darker, an inner shadow along the top of each letter, a light
    lip along the foot) inside a blind-stamped frame; a ribbon in the
    accent hanging from the foot; the corners darkened as a handled
    book's are. **The cloth tells them apart: yours oxblood, Ours
    forest**, in light (`#7A2B29`, `#2E5942`) and dark (`#4F1A1C`,
    `#1C3A2B`): never gray on black. **The spine and the page block grow
    with what's in the book** (`BookCover.thickness`: 2pt of pages, up
    to 18pt at a hundred; the spine 8pt plus nearly as much again): your
    written pages and reflections for yours, the shared pages you can
    read for Ours. Never shown as a number. Your book's title is the
    journal's name (`JournalName`) with your name under it; Ours is
    "Ours" with the circle's name. Without a shared journal (no circle,
    an older server) your book lies there alone. The Letters and Prompts
    marks are at the foot of this screen too.
  - **Opening and shutting.** A tap on a cover opens that book at its
    newest page (yours at today's), growing out of where it lay (a
    spring, 0.42s; a fade under Reduce Motion). **A swipe down from
    anywhere on a page shuts it** (a UIKit pan on the page turner's host
    that begins only on a downward drag away from the fore-edge; the
    curl waits for it to fail, as it does for the ribbon; VoiceOver's
    escape does the same). Coming to the tab lands on the covers; the
    widget's link still opens straight to its day. A tap on the tab on
    the covers fetches again. "Mine" and "Ours" and the "+" are still at
    the head of an open book. **A long press on your book's title
    renames it** (an alert with a field; also "Rename" for VoiceOver).
  - **Three destinations.** "+" is **Write privately**, **Write to the
    shared journal**, and **Write to one person** with the circle's
    members. While writing, the line under the date says where it will
    land (PRIVATE, SHARED WITH THIRD FLOOR, SHARED WITH RUBY ALVAREZ)
    and is itself a menu of the three: the destination can be changed
    before Done, on today's page or one opened from its long press
    (`PageLanding.person`). Moving a page that's already written asks
    first, as in build 51, now also "Share today's page with Ruby?".
    The long press on a written page has **Share with One Person** beside
    Share with Third Floor and Make Private. **In Ours a page for one
    person is a page of its own** (`BookPage.Kind.single`, after the
    day's spreads): "Shared with Ruby Alvarez" under its date for its
    writer, **"For you"** for the one it's for, the writer's name at the
    foot and the heart, only the recipient able to leave it. Mine says
    "Shared with Ruby Alvarez" under such a page's date. Offered only
    against a server that keeps it (`onePersonAvailable`).
  - **Ruled paper is a choice** (`RuledPaper`, `stanley.ruledPaper`).
    **Pages are blank by default.** Settings → Appearance → **Ruled
    Paper** (off) puts the faint lines back on every written page of
    both books, and in the writing view. Words sit where they would
    either way; nothing else changes.
  - **The five dots** (`Moods.swift`). Under the journal's "Anything
    else about today?" after posting a photo (`AppState.moodOffer`, set
    with the journal's offer, outlasting it until the next launch), five
    small empty circles; a tap fills one (14pt, the accent; empty ones
    12pt and faint), a soft haptic; a tap on the filled one empties it.
    No labels or numbers anywhere; VoiceOver says "First dot" to "Fifth
    dot". **The month's sheet**: in your own book, at the end of each
    month's chapter (this month's after today's page, so the book still
    lands on today), a page like an answer sheet: a row a day ("Sat 14",
    small, at the left), five circles across, the day's filled; under it
    the whole month as a dot matrix a day wide and five high, nothing
    joining anything. A tap on a row turns to that day's page (or the
    nearest after it). Only a month with a dot in it has a sheet. The
    page heading is the month's name.
  - **The server** (built in this session by a helper and checked):
    `journal_pages.recipient_id`; `PUT /me/journal/today` and `PATCH
    /journal/{id}` take `recipient_id` with `shared: true` (400
    `bad_recipient` for yourself, a non-member or across a block); `GET
    /circles/{id}/journal` days carry `singles` beside `spreads` (one-
    person pages to or from the reader); pages carry `to` (and
    `recipient` in `/me/journal`); `sharing.readable_page` lets a one-
    person page through to its two people only. `photos.score`,
    `day_moods`, `PUT /photos/{id}/score` (`{score: 1..5 | null}`, the
    owner only, 400 `bad_score`), `GET /me/moods`. Export carries
    `shared_with_person` and `moods`. Both documents say who reads a page
    for one person and that the mark is yours alone, doesn't fade, and
    goes with the photo or the account; `PRIVACY_LABEL.md` likewise (the
    mark declared as user content, not health data, since it has no
    words; revisit if it ever gets any).
  - **Checked on the iPhone 17 Pro simulator** against a local server on
    this code: the covers in light and dark with yours at 50 pages and
    Ours at 5 (seeded into the scratch database), opening yours and
    shutting it with a swipe down, renaming by a long press on the title
    ("Field Notes" on the cover and on the server), the "+" with its
    three choices and the member list, being asked before today's
    shared page went to one person, writing with SHARED WITH RUBY
    ALVAREZ under the date and its menu of three, Done landing in Ours
    on a single page, the server then showing the page to Ruby and Maya
    and not to Theo, "Write privately" taking it back, Ruled Paper off
    (default) and on in Mine and Ours, a photo posted from the app with
    the five dots under its slip, the fourth filled (`photos.score` 4
    and the day's row on the server), November's sheet in light and dark
    with seeded marks, and a row tapped turning to that day. **On a
    second simulator (iPhone 17) signed in as Ruby**: the page "For you",
    a heart left on it, Maya sent Ruby's face, Theo sent nothing and
    refused (404) on the page's hearts. **On the Duo's cover**: the
    covers in light and dark. The Release configuration compiles.
  - **Not seen:** the opening's motion frame by frame; the widget's link
    opening the book at a day; October's sheet (only November's);
    VoiceOver; large Dynamic Type; the Duo's inner display; a real phone;
    any of it against Fly.
  - **Calls made that the brief didn't spell out** (none asked about):
    the mark is kept per day as well as per photo (a purge anonymizes the
    photo's row, and the brief says it never decays); deleting the photo
    it was set with removes the day's mark; the current month's sheet
    comes after today's page; only months with a dot get a sheet; the
    dots outlast the journal's slip until the next launch; a recipient
    reads a page for them whatever day they joined; "Ours" is the shared
    cover's title, the circle's name under it.

- **The shared journal: "Mine" and "Ours"** (build 51, November 14, 2026,
  a product brief from Ayush, "Phase 2 of the Journal redesign";
  screenshots in `docs/shared-journal-build51/`). The Journal tab holds two
  books: your own, as it was, and the shared journal of the circle on
  screen. **Phone and server both; the server side is on Fly as v28**
  (open items).
  - **The head of the page**: the date at the left; at the right, static
    while pages turn, **Mine** and **Ours** (SF Rounded; the one being
    read semibold in the accent, the other quiet) and a **"+"**
    (`BookSwitch`). A tap on a word opens that book at its newest page,
    with a 0.15s fade and nothing else. Without a circle, or against a
    server from before build 51, there are no words and the "+" simply
    writes.
  - **"+" is a choice**: a menu, **Write privately** and **Write to the
    shared journal**. Both open the same writing-in-place on today's page
    with the three inks. **Under the date a small line says where the
    page will land**: PRIVATE, or SHARED WITH THIRD FLOOR in the accent
    (`PageTag`, at `BookLayout.tagY`; the first line moved down 6pt to
    make room, to 48pt under the status bar). Done keeps it there, and
    the book it landed in is the one shown: a page just shared opens
    Ours **at the spread that page is on** (`BookStart.own`,
    `Book.ownIndex`), not at the book's newest page, which with three
    writers was someone else's (seen and fixed after the first commits).
  - **One page a day still.** A shared page isn't a second page: it's the
    day's page, shared (`journal_pages.shared`, `circle_id`). So when
    today's page is already written and "+" asks for it to land somewhere
    else, **the app asks first** ("Share today's page? … Going on puts all
    of it in Third Floor's shared journal", or "Write today's page
    privately? … takes it out of there"), since what was written for
    yourself would otherwise go to the circle on Done. A tap on today's
    page, with no "+", goes on with it where it is. Not in the brief,
    which reads as if the two were separate pages; the server's "shared
    boolean on journal entries" and "a page can be toggled" settle it.
  - **Mine** is the private book exactly as it was, with one addition: a
    page of yours that's shared says so under its date (SHARED WITH THIRD
    FLOOR). Its long press has **Share with Third Floor** or **Make
    Private** beside Edit, Change Ink and Delete.
  - **Ours** (`SpreadView`, `SharedHalf` in `BookPages.swift`;
    `BookBuilder.shared`): a page of the book for each spread, oldest
    first, so the newest is last and the ribbon, the pinch grid and the
    months along the edge all work as in Mine. A spread is two pages
    **one above the other with a thin rule between** on a phone; **side
    by side with a shade down the middle** where the page is 500pt wide
    or more (`BookLayout.spreadWidth`; the Duo's inner display, not
    seen). It was 600pt until someone did the sum: the page is the
    screen less the fore-edge and less a dock down the side, and if the
    inner display's 669pt keeps the cover's 90pt dock the page is about
    561pt, which 600 would have left stacked. No iPhone's page reaches
    500 (the widest is about 422pt). The two pages' margins are a
    little narrower when each is under 320pt. Each is ruled, the words
    in their writer's inks, **the writer's name small in the hand at the
    foot**, and the heart. A day too long for half a screen scrolls on
    its own page. The date is at the head; the page's number at the foot.
  - **Who faces whom** (`journal.pairings(day, circle_id, writer_ids)`): a
    round robin over the day's writers, sorted. With the same people
    writing, each day turns the wheel one place, so each writer faces
    someone different until they've faced everyone; each circle starts
    its wheel somewhere of its own; which of a pair is on the left turns
    too. **An odd number: the page left over is last, alone on its
    spread and centered, with nothing facing it** (`oddOneOut`: a lone
    page on a day others wrote too). **Only one writer: their page in its
    usual place, and "Waiting for someone else" in faint handwriting
    opposite, while the day is still today** (a day that's over is simply
    a blank facing page; the brief has the words for "only you wrote",
    and they're shown whoever the lone writer is). A day nobody wrote
    isn't in the book.
  - **Hearts.** The foot of someone else's page is a button, their name
    at the left and a heart at the right: a tap leaves yours (the soft
    haptic a photo's like has) or takes it back, shown at once and put
    back if the server says no. **On your own page the foot shows who
    left one: a small heart and their faces, never a number**; nobody
    else is sent them.
  - **Long press on a page of a spread**: someone else's, **Report Page**
    (the same sheet as a photo, and then the offer to block; the book is
    read again as the sheet closes, so a blocked writer's pages leave it);
    your own, Edit and Make Private.
  - **Empty**: "Ours" with nothing in it is a blank page above and, in
    handwriting below, "Nobody has written here yet. Tap + and choose
    “Write to the shared journal”."
  - **The server** (`sharing.py`, `routes/journal.py`, `journal.pairings`):
    - `journal_pages.shared` (false for every page there was) and
      `circle_id`; `page_hearts` (page, user; one each); `reports.page_id`
      (not a foreign key: the report keeps who wrote the page and its
      first 4,000 characters, since the writer can take it back).
    - `PUT /me/journal/today` takes `shared`: true lands the page in the
      shared journal of the circle on screen (`X-Stanley-Circle`), false
      with its writer alone, left out leaves a written page where it is
      and a new one private. `PATCH /journal/{id}` `{shared}` toggles a
      page already written. Sharing needs a circle you're in (409
      `no_circle`, `not_in_circle`), and what's shared goes past the word
      filter (400 `words_not_allowed`), on sharing and on any rewrite
      while it's shared. Moving a page to another circle's book, or out,
      drops the hearts left on it.
    - `GET /circles/{id}/journal` (`limit` days, 30 by default, 60 at
      most; `after`): days oldest first, each `{day, spreads: [{left,
      right}]}`, `left` always a page and `right` a page or null. A page
      is `{id, day, body, ink, runs, writer, mine, hearted, hearts}`:
      `hearted` is the reader's own heart, `hearts` is faces and is null
      for everyone but the writer. Pairing is worked out from everyone
      who wrote, then a page a block hides (either way) is left out of
      its spread, so nobody's blocks change anyone else's book. Members
      only (404 otherwise), from the day they joined on their own
      calendar.
    - `POST /journal/{id}/heart` toggles (`{hearted}`; 400 `own_page`;
      404 for a page you can't read). `GET /journal/{id}/hearts` is the
      faces, to the writer only (404 to anyone else).
    - `GET /me/journal` pages carry `shared`, `circle_id`, `circle_name`,
      and nothing about hearts.
    - Leaving a circle or being removed: your pages there go back to
      private, with the hearts on them, and the hearts you left on that
      circle's pages go too. Deleting an account deletes its pages, the
      hearts on them and the hearts it left. Tearing out a shared page
      takes it from the book. The export marks a shared page
      `shared_with` its circle's name.
    - `python -m stanley.moderation page <id>` takes a page out of a
      shared journal (back to private, hearts gone, its reports
      resolved); `show` prints a reported page.
    - Nothing notifies, nothing counts, and the sweep never touches a
      page.
  - **Both documents changed** (the same date, November 14): a page is
    seen only by you "except a page you choose to share with a circle";
    who reads a shared page and from when; that a heart's giver is shown
    only to the page's writer and never counted; that a report keeps the
    start of a reported page; hearts in what account deletion removes.
    `PRIVACY_LABEL.md` says the same.
  - **Checked on the iPhone 17 Pro simulator** against a local server on
    this code, with two other members writing through the API. In light
    and dark: Mine with a shared page's tag; a spread of two people's
    pages with a heart's face on mine; the odd one out of three, alone
    and centered; and the side-by-side spread, forced on the phone
    (`STANLEY_WIDE_SPREAD=1`, a Debug flag for exactly this). In light:
    the day's only writer with "Waiting for someone else"; the empty
    Ours; the "+" menu; being asked before today's written page
    is shared, and before it's made private; writing with SHARED WITH
    THIRD FLOOR under the date, Done, and landing in Ours; a heart left
    by a tap on the foot of a page, the writer sent my face and a third
    member sent nothing; Make Private and Share with Third Floor from the
    long press, the book re-pairing the other two; **a report sent from
    Report Page** (the row in the database with the page's id, its
    writer and its words); **Block from the report's thank-you** (I was
    no longer sent her page nor she mine, and the third member's book was
    as it had been); **Leave Circle from Settings** (my page private and
    still mine, the hearts on it gone, the circle's book re-paired);
    **"Write privately" on a day whose page was shared**, through the
    question, PRIVATE under the date, and Done (the page private with no
    tag in Mine, the circle's book re-paired without it). **That path
    again in dark**: the "+" menu, the question, PRIVATE under the date,
    Done, the page in Mine with no tag and the circle's book re-paired;
    then "Write to the shared journal", its question, SHARED WITH THIRD
    FLOOR under the date, Done (shared again in the database), and, in
    light, landing on the spread the page is on.
    **On the Duo's cover**, light and dark, on this code: Mine with a
    shared page's tag, the pair's spread with a heart's face on mine, and
    the odd one out alone and centered (an earlier look at the cover was
    a build from before the odd one out was centered). **The two-page spread
    at its real width, on an iPad mini simulator** (744pt across, where
    the Duo's inner display is 669pt; light and dark): two people's pages
    side by side with the shade down the spine, their names and the heart
    at the foot of each, and the odd one out alone and centered. Done as
    the regular size class was looked at before: the device family
    widened to `"1,2"` for the run, with two Debug hooks to sign in and
    open Ours without taps, none of it kept. Seen there and left: on a
    spread that wide the date, "Mine", "Ours" and the marks at the foot
    keep to the 520pt column a single page uses, a little in from the
    spread's own margins. **And at the inner display's own width**, on
    the same iPad with the app held to a 669pt column, then to 579pt as
    if a dock had the side (a Debug frame for the run, not kept; light
    and dark): the pair side by side with the spine's shade, and the odd
    one out alone and centered, at both. The Release configuration
    compiles. **Not seen:** the Duo's inner display itself. This simulator can't show
    it, and that was gone into properly this time (the Duo open item
    has what was tried): the inner panel is a second display that stays
    black, and nothing moves the app onto it. So the true spread on a
    Duo is known only from the code path (a page 500pt wide or more) and
    the iPad proxy at 744, 669 and 579pt. Also not seen: a day long
    enough to scroll on its half page; a real phone; VoiceOver; large
    Dynamic Type; and any of it against Fly.

- **A page takes more than one ink** (build 50, November 14, 2026, from
  Ayush on trying it: "choosing ink color also makes the entire preceding
  text entirely of that color"; screenshots in `docs/journal-inks-build50/`).
  Until now a page was one ink and picking another set the whole page in
  it (build 45: "a page is one ink"). **Phone and server both; the server
  side is on Fly as v27** (open items).
  - **The pen in hand.** The three dots are which pen is in hand. Taking
    up another changes nothing already written: what's written next is in
    it, wherever the cursor is put (a text view left alone takes up the
    ink of whatever the cursor lands beside; `RuledTextView.takeUpPen`
    puts the pen back each time the cursor moves). **With words selected,
    taking up a pen goes over the selection in it.** A page being gone on
    with opens in the pen it was last written with. The date at the head
    of the page stays in the ink the page begins in.
  - **Change Ink**, from the long press, is still the whole page's: it
    sets every word in one ink. Its tick shows only on a page that's all
    in that ink.
  - **How it's kept.** `journal_pages.inks` (TEXT, null for a page in one
    ink): JSON, each ink and how many characters of `body` are in it, in
    order (`[["black", 110], ["blue", 35]]`). `ink` is the ink the page
    begins in, which is what the widget and builds before 50 draw the
    page in. A page is sent ink by ink as `runs: [{ink, text}]` on `PUT
    /me/journal/today` and `PATCH /me/journal/pages/{id}`, beside the
    `body` and `ink` an older server takes; the server makes the page
    from the runs (each cleaned like any text but keeping its own ends,
    since a space between two inks is the page's; only the page's ends
    are trimmed; neighbours in the same ink joined; 400 `bad_ink`, 400
    `empty_page`, the same 50,000 characters, at most 2,000 runs) and
    answers with `runs` as text again (null for one ink), so no phone
    ever counts characters. A PATCH of `body` or `ink` alone makes the
    page one ink again: new words have nowhere to keep the old stretches
    (that's an older build editing), and a change of ink is the whole
    page's. Runs that don't add up to the words are let go, and the page
    reads in `ink`. The export carries `inks`.
  - **On the phone**: `DayPage.runs` and `stretches`; `BookType.written`
    sets each stretch in its ink, and a long day still breaks across
    pages with its inks; the text view marks each stretch with its ink by
    name (`NSAttributedString.Key.ink`), since a color that changes with
    the room can't be read back; `RuledTextView.stretches()` is the page
    as it's kept; anything that arrives with no ink (pasted from
    elsewhere) takes the pen in hand (`mend`).
  - Both documents say "the ink you chose for each" page; left as it is,
    since what's kept is still which of three inks, only now for
    stretches of a page.
  - **Checked on the iPhone 17 Pro simulator** against a local server on
    this code: black, then blue, then red on one page, kept and read back
    in light and dark; the page opened again in its inks with the last
    pen in hand, and gone on with; words written in the middle of black
    text in blue, the black around them left alone; Cancel asking first.
    **Not seen:** a selection gone over in another ink, a paste, Change
    Ink on a page in several inks (tests cover the server's side), a long
    day in several inks across pages, the Duo, a real phone, and this
    build against Fly as it is now (it should keep the page in the ink it
    begins in).

- **Letters and Prompts are at the foot of the page** (build 49, November
  14, 2026; screenshots in `docs/journal-foot-build49/`). Two briefs from
  Ayush the same day. Build 46's paper tabs at the page's edge were too
  small to press, sat over what was on the page and read as system UI,
  so **build 48** made them marks on the date's line at the head of the
  page (`docs/journal-bar-build48/`); on seeing that, Ayush said they had
  made more sense at the bottom, where the Letters and Prompts cards were
  under build 45's cover. **Where the next section says "paper tabs",
  this is what there is instead.** Phone only.
  - **The marks** (`BookBar` in `BookView.swift`) are in the band along
    the foot of the page (`BookLayout.foot`, 50pt), either side of the
    page's number: an envelope at the left for **Letters**, a question in
    a speech bubble at the right for **Prompts** (only with a circle),
    each opening the same sheet as before. SF Symbols, light weight, 20pt,
    in the accent, each in a 44pt target, their outer edges on the
    writing's own margins. **A small dot of wax red on the envelope while
    any letter to you is still sealed**; VoiceOver says whether its day
    has come.
  - **On Sunday evening a third mark**, a moon, just left of Prompts:
    "How was your week?" (build 46's third tab; still not asked about).
  - **Nothing on a page is under them.** A page's writing, photo or
    letter ends above the foot (`contentBottom`), where only the number
    is; on today's blank page the three inks are between the marks, and
    all of it fits a 402pt phone with the moon showing. The marks stay
    put while pages turn. While a page is being written the layer over
    it covers them.
  - **The head of the page is as build 46 had it**: the date small at the
    top left, nothing at the top right, the first line 42pt under the
    status bar (build 48's 44pt bar is gone). One thing kept from 48: a
    month's opening page has the journal's name at the top left, where a
    day has its date (it was centered in 46).
  - What "on the bottom" meant was taken, not asked: the foot of the
    page, as icons. If the cards with their names and a line of words
    were what made sense, they'd go in the same band.
  - **Checked on the iPhone 17 Pro simulator**, light and dark: a written
    today with the two marks, and a blank today with the inks, the dot
    and the moon. In light: both marks opening their sheets, an older
    page. The Release configuration compiles. **Not seen:** the Duo (its
    cover was seen with build 48's bar, not this), a real phone,
    VoiceOver, large Dynamic Type.

- **The Journal tab is its pages** (build 46, November 14, 2026, a product
  brief from Ayush; screenshots in `docs/journal-pages-build46/`). Build
  45's book is kept and its cover is gone: the tab lands straight on
  today's page. **Where the next section (build 45) says otherwise about
  the cover, opening and shutting, the "+", the pull, the Letters and
  Prompts cards, the ribbon and the place marker, the order within a day,
  or where the date and the page's number sit, this section wins;** the
  kinds of page, the server and the widget are as that section says.
  Phone only: nothing on the server changed.
  - **Landing.** The tab is `BookView` itself, above the tab bar (no
    cover screen, and no overlay above the tabs). It lands on today's
    page **each time the tab is come to** from another (`HomeView` bumps
    `AppState.journalAsked`); a tap on the tab while it's showing turns
    back to today's page and fetches again. The journal is fetched as the
    tabs appear (`HomeView`'s task), so the tab opens on the page and not
    on blank paper that fills in.
  - **Today's page is the last page.** Pages are still bound oldest first,
    so a swipe to the right goes back through time and a swipe to the left
    comes forward to today. Within a day the order is now what was kept,
    what arrived, how the week was, and last the day's own page (it was
    first in build 45), so nothing lies after today's page.
  - **Today's page, blank**: ruled, the date at its head, a cursor drawn
    on the first line (blinking; still under Reduce Motion), and the three
    inks at the foot, which choose the ink it will start in (`InkWell`).
    **A tap anywhere on today's page begins writing**, blank or already
    written; older pages are edited from the long press, as before. **The
    keyboard isn't raised on arriving at the tab**: the brief's "a cursor
    waiting, ready to write immediately" is the drawn cursor and one tap.
    A keyboard coming up over the tab bar every time the tab is opened
    would be in the way of turning back. Not asked about as a product
    decision; make the page its own first responder if it should be
    otherwise.
  - **Writing in place** (`PageWriting` in `BookWriting.swift`; build
    45's full-screen cover is gone): a layer laid over the page with the
    same sheet, the date where it was, and a text view whose first line is
    exactly where the page's first line is, so nothing moves when the
    cursor arrives. Cancel and Done are on the date's line at the right,
    only while writing; the three inks are at the foot, where the page's
    number is when it's read, and ride up above the keyboard. Done keeps
    it (the haptic once the server has it); rubbing every word out of a
    kept page asks to tear it out; Cancel with changes asks first.
  - **Page furniture.** Top left, the date, small, in the hand (in the
    page's own ink on a written page; "Week of 9 November" on a
    reflection, in place of the printed small capitals; on a month's
    opening page the journal's name instead, centered). Top right,
    nothing. Bottom center, the page's number in small secondary type, or
    the inks on today's blank page. The date is no longer the first line
    of the writing (`BookType.written` is the day's words alone), and the
    small-capitals date over a photo or a letter is gone.
  - **The fore-edge** (`BookEdge`; `BookLayout.edge`, 18pt). The page
    stops 18pt short of the screen's right edge, and that strip is the
    rest of the book seen edge-on: a 2pt sliver of the next page in a
    slightly different tone, then the pages behind. It stays put while
    pages turn: the page controller's view is narrower than the view its
    gestures are on (`TurnerHost`), so a swipe begun at the very edge of
    the screen still turns a page. On it:
    - *The ribbon*: a thin strip in the accent down the edge, with a bead
      where you are: today at the top, the first page at the foot. **A
      drag up or down that begins within about 34pt of the right edge
      scrubs** through the pages with none turning between, and a small
      label beside the bead says the page's date. (A UIKit pan that
      begins only on an up-or-down drag there; the curl waits for it to
      fail.) Months are marked along it with a hairline, and with three
      letters set sideways where a month has 24pt to itself. VoiceOver
      has it as one adjustable thing, "Place in the journal".
    - *Two paper tabs* (**removed in build 48**; they're marks at the
      foot of the page now, above), 30% of the way down: 15 by 26pt, manila, a little
      shadow, with press targets that reach 44pt in over the page's
      margin. An envelope opens **Letters** as a sheet: the ones still
      sealed, **Opened** (each opened letter by who it's from and the day
      it was opened; a tap closes the sheet and turns to its page), and
      Write to someone. A question mark opens **Prompts**, the circle
      journal as a sheet (only with a circle). **The envelope has a dot of
      wax red while any letter to you is still sealed**, whether or not
      its day has come (the brief's "unopened sealed letter"); VoiceOver
      says which. A presence, never a number.
    - **A third tab on Sunday evenings** (a third mark at the foot of
      the page since build 49), above those two, in the accent
      with a moon: "How was your week?", which opens the reflection
      sheet. Only in the window (`ReflectionWindow`) and until the week's
      is written. The brief took away the screen the Sunday card was on
      and didn't say where it goes, and a reflection has to be written
      from somewhere. Not asked about; the card could go back to the You
      tab instead.
  - **The journal's name** is in Settings (a **Journal** group under
    Appearance: **Journal Title**, an alert with a field; empty is "My
    Journal") and, small in the hand, at the head of each month's opening
    page. `JournalName` in `Book.swift`; `BookCover.swift` is deleted.
  - **Paper.** Light `#FAF7F0` (it was `#FCF7EB`), dark `#141414`. A
    grain in both, barely there in the dark; rules very faint in daylight
    and 5% white in the dark; a shade at the spine and a fainter one at
    the outer edge. The page and the book's edge go on down behind the
    tab bar (`BookFoot`), so the bar sits on paper
    (`solidTabBar(_:floor:fades:)`).
  - **Gone with the cover:** the cover screen and the tap to open, the
    opening and shutting, the swipe down and the chevron that shut it,
    the "+", the pull to write, the Letters and Prompts cards, the ribbon
    that marked today, the place marker along the foot and its date
    picker (the ribbon is the way to a date now), "October 2026 –
    present", and renaming by a long press.
  - **Kept:** the curl (the system's own timing), the pinch to the grid,
    the long-press menus, every kind of page, `HeldViewer`, and the
    widget with its link (`stanley://journal?day=…`, which now selects the
    tab and goes to the day: `AppState.journalDay`).
  - **Fixed on the way.** A keyboard took room from the tab's
    `GeometryReader` whatever it was told to ignore (seen on iOS 26.5), so
    the page was measured again at half its height: the fore-edge
    squashed up, and every long day would have broken anew. The page
    keeps its size while a keyboard is up or something that brings one is
    showing (`BookView.held`). The reader also reports no bottom inset for
    the tab bar, only stops above it, so the foot under the bar is drawn
    taller than any bar.
  - **Checked on the iPhone 17 Pro simulator**, light and dark: today's
    page blank and written, a letter page, a reflection page, a month's
    opening page, the Sunday tab. In light only: writing in place with
    the keyboard up and with a hardware keyboard, a change of ink while
    writing, Done and the page as kept, the curl by swipe (from the middle
    of the page and from the screen's edge), the ribbon dragged, a photo
    page, the grid by pinch and a page picked from it, the long-press menu
    and tearing a page out, both sheets, an opened letter picked from
    Letters turning to its page, the week's sheet from the Sunday tab
    (`STANLEY_SUNDAY_EVENING=1`), leaving the tab and coming back to
    today's page, the widget's link (`STANLEY_OPEN_URL`), and Journal
    Title in Settings. **On the Duo's cover**, light: today's page and a
    turn back (the book stops at the dock's strip, which is the floor).
    The Release configuration compiles. **Not seen:** a real phone; the
    Duo's inner display; VoiceOver (the adjustable ribbon, the tabs);
    Reduce Motion (sliding pages, the still cursor); large Dynamic Type;
    iOS 17; a real Sunday evening; the widget on a real Home Screen; a
    day long enough to run over a page being written again in place (the
    writing shows the whole day from its top, not the part that was
    open).

- **The journal as a book** (build 45, November 14, 2026, a product brief
  from Ayush, "Part 1 of 2"; screenshots in `docs/journal-book-build45/`).
  **Build 46 took the cover away and made the tab the pages themselves
  (the section above, which wins where the two differ).** Kept here for
  the pages, the server and the widget, and as history. As built: the
  Journal tab is no longer a list. It opens to a book's cover; a tap
  opens the book over the whole app, and its pages turn sideways. Phone
  and server both; the server side is on Fly as v26 (below).
  - **The cover screen** (`MemoriesView`, `BookCover.swift`): a dateline
    and a "+" where Today has its own (the "+" writes today's page), then
    the cover, large: the journal's name in a hand (default "My Journal"),
    the person's name under it, and "October 2026 – present" in small
    capitals (the month of the earliest thing in the book). Cream card
    with a grain in daylight, deep charcoal (`#262421`) with the same
    specks barely showing in the dark; a shade and a crease down the left
    for the spine, a ruled frame, a shadow under it. **A tap opens the
    book; a long press on the name renames it** (an alert with a field;
    empty puts "My Journal" back; 60 characters). **Pulling the page down
    writes today's page** (iOS 18 and up, where a scroll view says how far
    it's pulled; "Pull to write today's page" fades in as it goes). The
    pull used to refresh; a tap on the Journal tab does that now. Under
    the cover: Sunday evening's "How was your week?" card when it's due,
    then two small cards, **Letters** and **Prompts**. Letters opens a
    page with the letters written to you that are still sealed
    ("Waiting") and "Write to someone" with the ones on their way (moved
    from the You tab); its line is words, never a number ("A letter is
    ready to open", "Sealed, waiting for their day", "Write to someone").
    Prompts opens the circle journal. **There is no Jar card: the
    gratitude jar doesn't exist.**
  - **The book** (`Book.swift`, `BookPages.swift`, `BookView.swift`):
    pages oldest first.
    - *Chapter pages*: a month's name large in a hand, the year under it,
      before the month's first page. No page number, as in a printed book.
    - *Written pages*: a day's page, on ruled paper (very faint rules in
      daylight, none in the dark), the date written at its head in the
      same ink, a line left, then the words. A day too long for a page
      runs on to the next: the words are laid out with TextKit at a fixed
      line (`Paginator`) and each page drawn with the same (`InkText`),
      so they sit on the rules and break where the page ends.
    - *Photo pages*: a photo you hold, pasted in a little crooked
      (daylight only) with a shadow under it, **its caption in a hand**
      (the brief's; Quiet Warmth's rule would set someone else's caption
      in plain type, and the book goes with the brief), then "From Jonah ·
      Griffy Lake" (the circle too, with more than one), and under your
      own photo what you wrote about the day. A tap opens it large
      (`HeldViewer`). A photo is on the day it was taken, so **the
      per-friend threads are gone**. A tombstone is a dashed frame, "A
      memory was here".
    - *Letter pages*: a letter written to you, once opened, lying on the
      page on its own cream paper (cream in the dark too): "From Theo" at
      its head, the words, the name signed at the foot, the day it was
      written. Long ones run on like a long day.
    - *Reflection pages*: "WEEK OF 9 NOVEMBER" small at the head, the
      words in black ink on ruled paper, and the week's photos that are
      still there under them when there's room. At the end of its week
      (or, written before the week was out, on the day it was written).
    - *Today's page* is always in the book, last: written, or blank with
      the date and "Tap to write today's page."
    - **There are no grid pages: there is no mood feature to draw them
      from** (the brief's "mood matrix"), and no morning pages; the
      written pages are the daily pages this build adds.
    Page numbers are small, in the outer corner: odd pages right, even
    left. The spine's shade is always on the left, since on a phone one
    page shows at a time and each turns on its left edge. The paper is
    `#FCF7EB` with a grain in daylight and `#141414` in the dark
    (`BookPaper`, shared with the widget), not the dark room's black.
  - **Turning pages** (`PageTurner`, a `UIPageViewController`): the
    system's page curl, spine on the left, which follows the finger and
    is the one page turn on iOS that behaves like paper. **Its timing is
    the system's, not the brief's 0.35s and damping 0.9**, which a curl
    that follows the finger has no setting for. With Reduce Motion on,
    pages slide. The curl's own tap-an-edge-to-turn is off, since it
    turned the page under taps meant for a photo or today's blank page.
  - **Gestures.** A pinch in lays the pages out small, two across and
    three down, six to a screen (each the top of its page, cut to a
    print's shape; the one that was open is ringed and scrolled to); a
    tap goes to a page, a pinch out or Done goes back. A long press on a
    page lifts it with a menu: **Edit, Change Ink, Delete** on a written
    page; Delete Reflection; Report Letter and Delete Letter; Open on a
    photo. Deletes ask first. A swipe straight down (or the small
    chevron, top left, for anyone who doesn't swipe) shuts the book.
  - **Finding your place.** Along the foot, a thin line with a dot: how
    far through the book. A tap on it opens a calendar and goes to the
    first page on or after the date picked. At the right edge a ribbon in
    the accent hangs from the top, longer on today's page; a tap on it
    turns to today from anywhere. **The book opens at the ribbon.**
  - **Opening and shutting** (`BookView.open`, `.close`): the cover grows
    from where it lies to the middle of the screen (a spring, 0.36s),
    swings open on its spine (0.4s) as the page comes up under it, and is
    gone; shutting is that backwards. Only a fade under Reduce Motion, or
    when there's no cover to grow from (the widget). The book is drawn as
    an overlay above the tab view (`HomeView`, `AppState.book`), not a
    sheet, so it covers the tab bar and the cover can be its own.
  - **Writing a page** (`BookWritingView`, `BookWriting.swift`): a ruled
    page with the cursor in it (a TextKit text view whose line is exactly
    the rules' pitch), the date at its head, Cancel and Done, and at the
    foot three small circles of ink: black `#1A1A1A`, blue `#2B4C7E`, red
    `#9B2C2C`; in the dark warm white `#F0EBE3`, `#7BA3D9`, `#E08585`
    (`Ink`). (**Since build 50 a page takes more than one ink**, above;
    as built:) A page is one ink; choosing another sets the whole page in
    it, and the last one used is the next page's (`InkWell`). No counter
    and no limit shown. Done keeps it (a light haptic once the server has
    it) at today's date; today's page written again is replaced. Rubbing
    every word out of a page that existed asks to tear it out.
  - **The server** (`journal_pages`, `users.journal_title`;
    `routes/journal.py`): `GET /me/journal` (the name, and pages oldest
    first, a hundred at a time with `after`), `PUT /me/journal/today`
    (the server says which day, from the zone the phone sends; an upsert,
    so one page a day), `PATCH /me/journal/pages/{id}` (words, ink, or
    both; the day stays), `DELETE /me/journal/pages/{id}`, `PUT
    /me/journal/title`. Three inks and no others (400 `bad_ink`); text
    cleaned as everywhere, lines kept; the journal's rate limit. **A page
    may be 50,000 characters** (`journal.PAGE_MAX`): the brief says no
    limit and the app shows none, but one request can't be any size, and
    the app stops typing there. Deleting an account deletes the pages and
    the name; the export carries both. A server from before build 45
    answers 404 and the app shows the book of what's kept, with no "+"
    and no blank page.
  - **The Journal widget** (a second widget, `StanleyJournalWidget`;
    `Shared/JournalWidget.swift`, `JournalWidgetFeed`): small is today's
    page, its first three lines in their ink on ruled paper with the
    page's number; medium is the book lying open, yesterday on the left
    and today on the right. A tap opens the journal at that day's page
    (`stanley://journal?day=…`, followed in `RootView.follow`). Like the
    circle's widget it makes no network calls: the app leaves the first
    240 characters of the last three days' pages, their inks and page
    numbers in the App Group folder (`journal.json`, not backed up).
    Only the person's own words; **nothing is left while no Journal
    widget is on the Home Screen, or with the app lock on** (it says
    "Locked"), and it's emptied on sign-out. Both documents say so.
  - **Fixed on the way.** Opened from the widget, the book could land on
    the page beside the one asked for: the rest of the book arrived
    after it opened and the page was kept by position. It's kept by name
    now (`currentID`). The letter reader closed itself as the last
    sealed letter was opened (its sheet hung from a section that had just
    emptied); the Letters page owns it.
  - **A Debug hook**: `STANLEY_OPEN_URL=stanley://journal?day=2026-11-13`
    at launch follows a widget's link on a simulator (the scheme isn't
    registered, so `simctl openurl` can't).
  - **Calls made that the brief didn't spell out** (none asked about):
    pages are kept on the server, like reflections, not only on the
    phone; the journal's name too; a photo page is dated by the day the
    photo was taken; the book opens at today, not where it was left; the
    Sunday card stays on the cover screen, since it's the only way a
    reflection gets written; "Write to someone" moved off the You tab.
  - **Checked on the iPhone 17 Pro simulator**, against the screenshot
    circle with ten days of pages seeded: the cover screen, the opening
    and shutting (frames from a screen recording), every kind of page,
    the curl by swipe, the grid, the ribbon, the date, the long-press
    menu and a change of ink, tearing a page out, writing a page and
    writing it again, renaming, the pull, the Letters page and a letter
    opened into a page, the widget's link, all in light; the cover, a
    written page, a letter page, a chapter page, the grid, writing, the
    Letters page and both widget sizes (Debug gallery) in dark too. **On
    the Duo's cover**, light: the cover screen and a written page (the
    writing stops short of the strip down the trailing side; found there
    and fixed). **Not seen:** a real phone; the Duo's inner display (it
    would show one page in a 520pt column, not a two-page spread);
    VoiceOver; Reduce Motion; large Dynamic Type (the hand scales from
    19pt up to 25pt and the pages re-break); iOS 17 (no pull); the widget
    on a real Home Screen; a Sunday reflection becoming a page (tests and
    a seeded one only).
  - **Part 2** was build 46's brief (above), which redrew the tab and
    asked for none of these. Still left for a decision: mood and its grid
    pages, the jar, a two-page spread on the inner display.

- **Capture** — one-a-day, 12h gap, EXIF-stripped, claim-slot-then-upload (no
  orphan blobs), caption ≤2000. The shot opens a preview with the filter pills
  under it, then Post; nothing uploads until Post. Today's photo is taken from
  a **"+" at the end of Today's masthead** (`NewPhotoButton`, build 29): a
  thin plus, light weight, 22pt (scaling with Dynamic Type) in a 44pt
  target, in the atmosphere's accent, with nothing around it, on the line
  with the circle's name where a navigation bar's button would be. It's
  always there: with today's photo already up, the sheet opens on it and
  says "Today's moment is out there. Come back tomorrow."; it's dimmed only
  while a queued capture holds the day. It replaced the **floating camera
  button** (`CaptureButton`), which sat over the photos: a solid disc in
  builds 16 to 27 that pilot users found heavy, an outline ring in build
  28, and before build 16 a gray disc they called outdated. Only the empty
  Today still draws that ring, at 44pt inside its sheet (build 31), as the
  page's one thing to do. With
  the floating camera gone, so went its Duo placement (`HomeView` drew it in
  the side dock's column) and its hiding while the keyboard was up;
  `SideDockReader` stays, so the tab bar's floor (`SolidTabBar`) knows
  when the bar is a side dock. The
  sheet (build 15) is laid out like composing
  a memory: before the photo, an empty print holding the day's
  prompt (tapping it opens the camera) and the rule in a line beneath;
  after it, the photo as a print (build 21; it had 20pt corners). Both are `PhotoShape` (3:4, the
  camera's own 4:3 held upright; build 17), as wide as the sheet allows and
  no taller than 55% of the screen, so the place and the pills show on the
  Duo's cover. Since build 31 it gives up height so nothing starts under
  the footer, before the shutter or after (the QA audit found "In your
  words" under Post): the photo is the sheet's height between the bar and
  the footer less what's beneath it, measured (`fittedPhotoHeight`, never
  under 260pt; the height is held while the caption is being typed). **The frame is the crop** (build 17): a photo of another
  shape (most library photos) fills it and drags to choose what's in it,
  and any photo pinches in closer (`Framing.swift`, the same arithmetic as
  the avatar crop). "Drag to frame it" shows until it's moved, and thirds
  while it moves. On Post the look goes on at full size and then exactly
  the frame is cut from it (`FilterRenderer.jpeg(_:_:crop:)`), so what's
  posted is what was framed; a camera shot left as it came posts the
  camera's own JPEG untouched. With more than one circle the sheet says whose
  day it is ("for Climbing Club"). **Where it was** sits right under the photo (build 16; on the card
  below the pills it was out of sight on the Duo's cover), then the filter
  pills, then the caption line, then who-was-there. The foot of the sheet
  is **Take photo**, a full-width accent button (`WideButton`, 52pt, the
  palette's ink, shared with setup), with **Choose from library** under it;
  after the photo it's **Post**, which holds a spinner while posting. A
  library photo (`LibraryPhoto.swift`) goes through the same preview,
  filters, place, caption and post. It's read with ImageIO's thumbnail path
  (upright, at most 4096px, never decoded at full size) and re-encoded from
  its pixels, so its metadata, GPS included, never leaves the phone. The
  picker is `PhotosPicker`, out of process, and needs no Photos permission.
- **Places** (client only, build 14; location since build 15) — the capture
  screen's place line, right under the photo, opens a picker (`Places.swift`) with a search bar,
  **Here** (where the phone is, with location allowed), **Favorites**
  (starred, at most 10), **Recent** (the last five used, favorites
  excluded), and search over the person's *own* places only. Anything new
  can be used exactly as typed. `PlaceBook` keeps them in UserDefaults keyed
  by user id, so a shared phone doesn't mix people, and an expired sign-in
  keeps them. Deleting the account erases them. A place is recorded when the
  photo posts or queues, not when it's picked. **After the shutter**, with
  location allowed (asked right then, the first time), the place fills in
  from where the phone is (`Whereabouts`): the landmark or campus Apple's
  geocoder names ("Indiana University"), else the neighborhood, else the
  town; only the town under approximate location. A **library photo** is
  named from the location in its own metadata instead (`Whereabouts.place
  (at:)`, no permission needed), never from where the phone is, since it
  could be from anywhere. It never overwrites a place already chosen. A
  filled place shows a pencil, and a location glyph while it's the
  suggestion; it stays the person's to edit or clear. Coordinates never reach Stanley's
  server: only the label on the photo does, as before, and GPS is still
  stripped from the image. No maps or places search.
- **Capture filters** — **removed in build 44** (Quiet Warmth, above). From
  build 9 to 43 there were four looks (Mono, Grain, Dusk, Clean) and None,
  as pills under the preview, baked into the pixels on Post. What's left:
  the server's `photos.filter` (`mono`/`grain`/`dusk`/`clean` or NULL, still
  accepted as the `filter` form field from older builds, an unknown name
  dropped rather than refused, in the photo payload and the export, purged
  with the caption), and on the phone `PhotoRender.swift`, which turns a
  shot upright, makes its preview and crops it to its frame. On the
  simulator, a `SampleCapture.jpg` or `.heic` in the app's Documents folder
  still stands in for the camera.
- **Today in pages** (the production audit) — `GET /feed/today?limit=20`
  answers twenty entries and a `next_cursor` (base64 of the last entry's time
  and id); the app asks for the next page when a spinner at the end comes
  into view (`AppState.loadMoreToday`), and a refresh asks for everything
  already showing in one request (`limit` = what's loaded, at most 200), so a
  like deep in the page never folds Today back to twenty. Moments are
  grouped before the page is cut. No `limit` is everything, as builds before
  this expect; the note and mosaic come with the first page only. Checked on
  the simulator with 33 entries.
- **Silent sign-in refresh** (the production audit) — `POST /auth/refresh`
  trades a working token for a fresh thirty days; the app asks at most once
  a day, at launch and on coming to the front (`refreshSignInIfDue`).
- **Today feed** (its look since build 44 is under Quiet Warmth, above:
  straight photos with 8pt corners, no paper, system bylines) — reverse-chronological, ambient fade rendered client-side from
  `decay_progress` (smoothstep, dark-mode-aware floor). Since build 17 it's a
  **shared journal, not a card feed** (pilot users said it was "just
  Instagram"). Since build 20 it opens like the morning paper, with no
  navigation bar: a **masthead** (`TodayMasthead`), the circle's name written
  large in a hand (`CircleSwitcher`, still the menu of circles, in ink not
  the accent), the paper's double rule, the date in small capitals and a
  hairline. The circle's board of sticky notes is on the first page. Each day
  has a mark written in a hand, "Today", "Yesterday", then the weekday, with
  the date beside it and the line ruled off (`JournalDay`, `DayMark`). Each
  photo is a **print laid on paper**: `PhotoShape` 3:4, filled and clipped,
  never letterboxed, inside a border of photo paper (`asPrint`, warm white;
  in dark mode a lamplit gray), cut nearly square, with a soft shadow. It
  lies up to 0.9° off square, decided by its id (`PrintTilt`). The bookmark
  and the heart sit in its bottom-right corner. Beneath it, in ink on the
  page: the poster's first name and the time in Noteworthy (`PrintByline`,
  `Font.hand`; a tap opens their profile; it was on a dark capsule on the
  photo until build 20), then caption, place, who was there, the stories and
  "What do you remember?", with no chrome. A day's entries are divided by a
  thin rule, the paper's, not by a gap. A shared moment is a run of signed
  prints under its place, written by hand. The mosaic and Returned are
  sheets of their own tucked into the journal (`paperInsert`, grained paper
  edged in a hairline), with their photos as prints. **The tab bar sits on
  the atmosphere's floor** (build 31, `SolidTabBar` in `StanleyApp.swift`):
  iOS 26's glass took on the light of the photo beneath it and the selected
  tab's ink vanished (the warm charcoal over a dark photo in light mode, the
  warm white over a light one in dark), and the glass ignores
  `toolbarBackground`. So each tab lays a band of its floor at 95% under the
  bar, the height of the page's bottom inset, fading into the page over its
  top 16pt; before iOS 26 the bar's own background takes the same floor.
  Not on the Duo's side dock, which the page clears. The bar no longer folds
  to the current tab as Today scrolls (it did from build 17,
  `tabBarMinimizeBehavior(.onScrollDown)`): folded, it was a small pill on
  an empty band. Checked on the 17 Pro over light and dark photos in both
  modes, and on the Duo's cover. **Each entry arrives as it's
  scrolled to** (build 24, `Entrance`): it fades in and settles up by 20pt
  over 0.3s, once per entry (a refresh keeps the entries it had, so they
  stay put; one scrolled far off and back arrives again), only a fade
  under Reduce Motion. Pilot users said the app felt light; this is weight
  without a feature.
- **Decay engine** — server-authoritative state machine, idempotent sweep,
  append-only audit log, 7-day tombstone, purge with blob deletion.
- **Held (anchoring)** (the tab is **Journal** since build 44, and resting
  is gone; see Quiet Warmth, above) — press-and-hold to keep (bookmark), owner-only "held by"
  faces, full-saturation archive, tombstones, "Held" tab + per-friend threads.
  Held gathers every circle a person is in; each memory carries its
  `circle_name`, shown as a small tag (`CircleTag`) once there's more than
  one circle to tell apart. Since build 20 the Held tab is **a photo album**:
  a masthead ("Held", "The one place nothing fades", Rested as a moon at its
  end), a section head per friend ("Kept from", their name in a hand, their
  face; your own photos are "Kept from Me" since the polish pass), and each memory a print on its photo paper exactly as in Today
  (`asPrint`: barely rounded, a soft shadow), staggered left and right and
  leaning with its side, left, right, left, by a Today print's slight
  amount, with its caption written beneath in a hand and the place and
  "held" date in small capitals. A tombstone is a blank print with "A memory
  was here" written on it. Builds 20 to 23 slipped each print into four
  black photo corners (`PhotoCorners`, since removed); pilot users called
  them cringe. The phone keeps swipe to rest; the Duo's inner display, two
  prints to a line, keeps the long press.
- **Likes** — double-tap heart, owner-only faces, decays with the photo. The
  heart bottom-right of each photo (the bookmark beside it, on the photo too,
  since build 17) is *your own* state only (filled if you
  liked it), never a signal to anyone else and never a number. Since build 12
  it is also a button, because real users reached for it, and a tap does what
  a double-tap does. A double-tap that likes plays a white heart in the
  middle of the photo, 0.8 → 1.2 → 1 in half a second and then faded out,
  like Instagram's (build 18; Reduce Motion drops the scale). It used to wash
  the whole photo pink, which pilot users found strange; the photo is never
  tinted now. A tap on the corner heart only fills it, and a double-tap on a
  photo already liked unlikes it without the pop.
- **Haptics** (build 21, `Haptics.swift`; refined in the polish pass, build
  28) — only the deliberate social gestures, never opening stories,
  scrolling, swiping the board, tab switches or navigation, each a quiet
  confirmation: a **soft** impact when the double-tap heart appears (not the
  corner heart's tap, nor an unlike); a medium one when a photo is held,
  however it's held (the long-press menu's Hold, the bookmark, Returned's
  Keep this; letting go is quiet); the system's success when today's photo
  is up (not when it's only queued); a light impact as a pull to refresh
  lets go (Today, Held, You, World), once; a light tap when your note is on
  the board, and one when your answer to the circle's question is in (both
  after the server says so, so a note or an answer that didn't save gets
  none). The long-press menu's light tap is the system's own, played as a
  context menu opens, so Stanley adds none. All five checked in the
  simulator's log in build 28. With System Haptics off, iOS
  keeps them silent. Each logs `haptic: …` at debug level (subsystem
  `com.ayushkapileshwar.stanley`, category `haptics`), which is how they're
  checked on a simulator, which has no haptic engine. **Long press is the
  menu:** on a print the context menu takes the press before the
  press-and-hold gesture can, so holding by long press means long press →
  Hold (checked: no anchor request without it). **The shutter** (`Shutter`,
  system sound 1108, silenced by the ring switch): the system camera plays
  its own at the moment of capture, so Stanley adds none to a camera photo
  (a second click after Use Photo would be seconds late); only the
  simulator's stand-in frame, which Stanley takes itself, plays it. A
  library photo is chosen, not taken: no sound.
- **A tap on the tab you're on** (build 22, `TabTaps.swift`) — Today, Held,
  You and World scroll back to their top, animated; already at the top, the
  tap runs the pull's own refresh (and feels like one: the same light
  impact). `HomeView`'s selection binding counts a re-tap into
  `AppState.tabTaps`, and each page watches its count (`onTabTap`, on the
  scroll view itself, with a `ScrollViewReader` scrolling to the masthead's
  id). Whether a page is at its top is read with `onScrollGeometryChange`,
  iOS 18 and up; on iOS 17 it's never known, so a tap only ever scrolls.
  Settings has nowhere to go. There's no way to show the pull's spinner
  from code, so the refresh is quiet. Checked on the Duo: Today scrolled
  back to its masthead on a tap with no haptic, and at the top a tap fetched
  the feed with the refresh haptic; Held the same.
- **Gesture icon size** — the heart and the bookmark share one size,
  `GestureIcon`: a 22pt glyph (about 24pt tall, roughly 40% up from build 11)
  inside a 44pt target, through `@ScaledMetric` so it follows Dynamic Type.
  It applies on Today's prints, shared-moment prints, the story sheet, and
  Returned's "Keep this". Each marker's whole 44pt square takes a tap.
- **Story-comments** — flat, chronological, part of the artifact. Today shows
  the first one on the card and the newest beneath it; any between sit
  behind "More stories" (never "2 more" — a tally is still a count) which
  opens the photo with the thread. **A tap on a story line's words opens
  the same sheet** (build 24; people tapped them expecting the thread): in
  Today each line's name and words carry a `stanley-stories://<photo id>`
  link (`StoryLine.link`), beside the mentions' own, and the card's
  `openURL` opens the sheet for one and a profile for the other. The
  colors are set on every run, so no word turns link-blue. The rest of the
  comment area, beside and between the lines, opens the sheet too, from a
  tap target laid behind the lines (never over them, so the words' own
  links stay theirs). The sheet's own
  lines and a profile's carry no such link. The newest is there so a story just added
  appears right above the field it was written in: with only the first
  shown, a second story vanished behind "More stories" the moment it posted
  and read as a story that wouldn't post. Return sends a story as Add does
  (it used to close the keyboard and leave the words unsent). A story that
  fails to send comes back into the field. The stories sheet shows what was
  just added even when it was opened from a profile's prints, whose copy of
  the photo Today's refresh never reaches.
  Every story line is `StoryLine.text`: the name **bold** in the primary
  color, two spaces, the words in the secondary color, so two people's lines
  never run together. The empty field asks "What do you remember?"
  (`StoryLine.prompt`; it used to say "Add to the story…", which read like
  Instagram Stories). **Mentions** (build 19, `Mentions.swift`): typing @ in
  a story offers the circle's people in a bar right above the keyboard
  (`MentionBar`, fed by `AppState.mentionOffer`; a keyboard `ToolbarItem`
  declared inside Today's lazy list never appeared). A pick shows "@Name" in
  the field and is sent as `@[<user id>]`, which the server stores as plain
  text, untouched. Every phone draws it back as the person's name, bold, in
  their own watercolor tone (ten: coral, sage, dusty blue, clay, gold,
  lavender, rose, slate teal, olive, plum, each with a deeper light-mode
  ink and a paler dark-mode one), as a link that opens their profile.
  Tones are assigned per circle on the phone (`MentionTones`, UserDefaults),
  everyone in the roster in join order, so the first ten never share one.
  Someone no longer in the circle reads as "someone". **Being mentioned
  sends nothing**: no push, no badge, nothing new on the server. A mention
  isn't a who-was-there tag.
- **Returned** — one quiet card atop Today; priority **rescue >
  anniversary > near-forgotten**; Keep / Dismiss (not now); tombstoned
  photos never resurface. **Rest-a-memory was removed from the app in
  build 44** (it had Rest, never again, and a Rested page with "let it
  return"); the server's rest routes and rows remain for older builds, and
  what was rested stays rested (see Quiet Warmth, above).
- **Circles** — circle-first onboarding (invite code), roster as avatar cluster,
  rotate invite, remove member (creator), leave (with creator succession).
  **More than one** (build 17): up to five, `GET /circles` lists them by
  name in join order (no counts), and the circle's name atop Today is a
  menu of them, with "Join another circle". That opens the circle gate as a
  sheet (`CircleGateView(another: true)`); Settings has it too, and a circle
  picker once there's more than one. Joining or starting one shows it. The
  gate is the journal's first page (build 31; the QA audit found it the one
  plain system form left): a masthead ("Your circle", or "Another circle"
  from inside the app), a line in a hand, then two slips taped into the
  page (`GateSlip`: `paperInsert` under `Tape`, a little off square; no
  tape in the dark room), "Join your circle" with the code written on a
  ruled line and **Join**, and, after an "or" between rules, "Start a
  circle" with its name and **Start it**, both `WideButton`s; Return sends
  either. Sign out (or Cancel) stays in the bar. The
  one on screen is remembered per account; leaving it brings up another, or
  the gate if none is left. A sixth is `too_many_circles`, said in words.
- **Profiles** — display name, username, multi-line bio, avatar (soft-square,
  crop), member profiles (A2-safe: no holds, likes or counts). Since build 19
  a member's profile is **a page of the shared journal** (`MemberProfileView`):
  the atmosphere's card color with a paper grain (`Paper.swift`), the name
  large in a hand (SF Rounded in build 19), "Member since October 2026" (of
  the circle on screen, else the first one you share) between hairlines in
  small capitals with "· organizer" on whoever started it, their words or
  "Still writing this part…" in a hand, then "Still in the light": up to
  twelve of their own photos still public in circles you share, newest first,
  as small prints that fade as they do in Today, each opening with its
  stories. All from `GET /members/{id}` (`member_since`, `is_organizer`,
  `photos`). **Type** (build 19): every personal name and page title
  (`Font.keepsake`) is SF Rounded; it was a serif, and serif now belongs to
  the World tab alone. **The You tab** (build 20) is the inside cover of the
  journal: a masthead ("You", "Kept since July 2026", Edit at its end), then
  a bookplate in a double rule ("This journal belongs to", your photo pasted
  in a little crooked, your name written on a line, @username in small
  capitals, your words in a hand), the moments line, the circle under a
  section head ("Kept with" and its name) as a cluster of friends
  (`CircleCards`, the polish pass): round 52pt faces overlapping 9pt at
  their edges, each ringed in a 1pt hairline of photo paper (the page's
  black in the dark room) so one reads against the next, a first name small
  in a hand beneath, "organizer" in small capitals on whoever started it,
  scrolling when there are more than fit. Each opens that person's profile.
  At the row's end is **Invite** (build 33, from the HCI audit): a
  face-sized ring in the accent with a plus and "Invite" in the hand, which
  opens the invite page as a sheet (`InviteSheet` around Settings'
  `InviteCodeView`: the code, Copy, Share, Reset for the organizer, Done).
  The section shows with nobody else in the circle yet, just the card. Copy
  says "Copied" on its own row, since the app's flash sits under a sheet.
  Milestones are slips tucked in (`paperInsert`), and what you've held is a
  page of small prints under "Only you see this · Held". **Setup**
  (`SetupView`, build 16) walks a new account through four screens between
  sign-in and the circle gate: "What should we call you?" (required, no
  Skip), "Pick a username" (live check, Skip), "Write a little about
  yourself" (Skip), "Add a photo of yourself" (Skip). Each saves as it goes
  (`patchProfile`, only that field) and starts from what the profile holds.
  The server says `new_account: true` on the sign-in that made the account;
  the phone keeps a per-account flag until setup's last step, so quitting
  halfway brings it back. Anyone with no name gets setup too, as the old
  name gate did (Apple gives a name only on the first authorization, and
  only if shared). A server without `new_account` reads as false. **Avatars**
  (`AvatarPicker.swift`, build 16): one `AvatarChooser` for the You tab's
  face, the edit sheet's photo row and setup. The crop is a full-screen
  "Move and Scale" (it was a sheet, whose drag-to-dismiss fought the photo's
  drag, and whose item was rebuilt on every redraw). Cancel and Choose are in
  a real navigation bar (build 17): drawn at the foot they were too low to
  tap on some phones, and a drawn top row put Choose under the Duo cover's
  front camera. Drag and pinch work at
  once, the photo clamped to always cover the window, and the framed square
  cut from the photo's own pixels at up to 1024px. Setup and the circle gate
  each have a plain **Sign out** in the top bar, because Settings is past
  both. There's no confirmation, the same as Settings. The
  username field's live availability check sends `u` as a query item. Until
  build 13 it was percent-encoded into the path and got a 404, so it never
  ran (the server still validates on save). A nameless member
  serializes as `UNNAMED` ("New member"); `DEPARTED` ("departed") now means
  only a genuinely deleted account.
- **The circle's board** (build 27; it was one shared line, the
  **community note**, last-writer-wins until then) — a board of sticky notes
  atop Today, under the masthead (`NoteBoard.swift`). Everyone in the circle
  can pin one note a day (≤200 characters, the word filter on it), and only
  its author can change it or take it down: there's no way to address
  anyone else's. It clears at the end of the author's local day and the
  sweep deletes it then (`decay.clear_notes`, every pass beside the photos'
  decay); the next day's is a new note. `circle_notes` (id, circle, author,
  body, created/updated, `expires_at`; one row per person per circle,
  yesterday's deleted before today's is written). `PUT /circles/{id}/notes/
  mine` pins or edits yours, `DELETE` takes it down, `GET /circles/{id}/notes`
  is the board, and Today's first page carries the same list as `notes`,
  newest first, minus anyone a block stands between. For builds before the
  board, `PUT /circles/{id}/note` writes the caller's own note and the
  feed's `note` is the newest one. `ensure_schema` moves the old table's
  line onto the board as its author's note and drops `community_notes`.
  Leaving a circle, or being removed, takes your note off its board;
  deleting the account takes them all. A note can be reported
  (`reports.note_id`, not a foreign key since a note outlives no day: the
  report keeps a copy of its words in `reason`), and `moderation.py note
  <id>` takes one down. **The look:** each note a pastel sticky (a pale
  paper with its author's mention tone at 15%; lamplit in dark mode, never
  black) under a strip of tape, tilted −3° to +3° by its id, with its words
  in a hand and "— Ruby" beneath. Since the polish pass (build 28) the board
  is **a row you swipe through**: one note in view, full width, with 20pt of
  the next showing on the right, every note as tall as the tallest, and a
  row of 6pt dots beneath in the atmosphere's accent (faint, the one in
  view stronger; past nine they slide with you). Yours comes first, or a
  yellow "Leave a note for your circle…" until it's written; then everyone
  else's, newest first. One note alone: no peek, no dots, nothing to
  swipe. A tap on yours (or the blank) writes; long press reports someone
  else's. Build 27's overlapping corkboard (`BoardLayout`) and its "See
  all notes" sheet (`AllNotesSheet`) are gone: the board took too much of
  a phone's screen, and the swipe reaches every note. No replies, no reactions, no notification, and
  nothing counts them.
- **Shared moments** — photos with the same location label on the same local day by
  2+ people group into one view-only card; each photo keeps its own decay/like/hold.
- **Daily prompt** (client only) — a deterministic-by-date whisper in the capture
  screen; optional, never tracked. **It turns at the phone's own midnight**
  (build 64, `LocalDay.number`, shared with build 63's page suggestions):
  until then it was `ordinality(of: .day, in: .era)`, which turns at
  midnight UTC, so in Bloomington the whisper changed at 7 PM (8 PM in
  daylight time) and a photo taken that evening had the next day's.
  `DailyPromptTests` (four) hold it, and fail on the old line.
- **Weekly mosaic** — the week's photos as an ephemeral card, creator's local
  Sun/Mon only, view-only.
- **Who-was-there tags** — optional member tags, faces on the photo and into Held,
  block-aware, self opt-out, purged/decayed with the photo. Not a mention.
- **Memory milestones** — private, ≤1/week, dismissable cards in the You tab
  (circle age, held counts, oldest kept, "[name] kept N of yours", first day).
- **Writing things down** (build 26; `journal.py` for the weeks and the
  forty questions, `routes/journal.py`, `Writing.swift`). Three kinds, all
  on the journal's paper in a hand, none counted or notified, the word filter
  and the stories' rate (a `journal` bucket at `rate_stories_per_hour`) on
  every write:
  - **A private journal entry** ("Anything else about today?"):
    `journal_entries`, one per photo, ≤1000. `PUT/GET/DELETE
    /photos/{id}/journal`, owner only (404 for anyone else, and for a photo
    deleted or purged); writing needs the photo in Today or held by its
    owner (410 `faded` otherwise). Right after a photo posts (not one sent
    later from the queue) a slip under the print asks, with "Not now";
    doing nothing skips it, and it's gone at the next launch
    (`AppState.journalOffer`). A written one shows a small book beside the
    faces button on your own print, and the photo's menu has Write in Your
    Journal / Your Journal Entry; both open `JournalEntrySheet` (read,
    rewrite, delete). In Held, your own held photo carries it beneath, "Only
    you see this" (`memory_payload`'s `journal`, owner only). It goes with
    the photo: `decay.scrub` deletes it (owner delete, redo, purge,
    takedown); at expiry `fade_journal` deletes it unless the *owner* holds
    the photo (someone else's hold keeps the photo, not the owner's words);
    the owner letting go of a faded photo takes it too.
  - **The weekly reflection** ("How was your week?"): `weekly_reflections`,
    one per person per week (409 `already_reflected`), ≤500, never fades.
    `POST /me/reflections` (the server sets the week: the Monday of the
    writer's own week, in the zone the phone sends, with Monday before 6am
    still the week just ended, so a send at 00:01 isn't filed under the new
    week), `GET /me/reflections` (newest first, cursor pages of 20),
    `GET /me/reflections/this-week` (the week's days, your own photos from
    it still in Today or held by you, and the reflection once written),
    `GET` and `DELETE /me/reflections/{id}` (the writer alone; delete is a
    long press, since a reflection never leaves otherwise). On Sunday from
    6pm to midnight on the phone's clock (`ReflectionWindow`; the server
    doesn't hold to the hour) the You tab opens with a slip, the week's
    photos as small prints, which opens `ReflectionSheet`; it leaves at
    midnight (a `TimelineView` checks each minute) and once it's written.
    Past ones are the **Journal** section at the foot of the You tab, each a
    page with the week's dates, the words, and that week's photos still
    there. A Debug build launched with `STANLEY_SUNDAY_EVENING=1` opens the
    window on any day, for the simulator.
  - **The circle's question of the week** (daily since build 85, its entry
    above; the weeks already answered are still read): `circle_prompts` (one per circle
    per UTC week, chosen the first time anyone asks, never one of its last
    thirty-nine) and `prompt_responses` (one each, ≤300, never edited).
    `GET /circles/{id}/prompt` (the question, your own answer, `revealed`),
    `POST /circles/{id}/prompt/respond` (409 `already_answered`, 409
    `question_closed` once open), `GET /circles/{id}/prompt/responses` (403
    `not_revealed` before Saturday 00:00 UTC; then everyone's, in the order
    written, minus anyone a block stands between), and `GET
    /circles/{id}/prompts`, the **circle journal** (every opened week from
    the one you joined in, newest first, weeks nobody wrote skipped). A
    slip under the note in Today (`QuestionSlip`): a line to answer on with
    Answer at its end (below it the keyboard hid it), then "You answered"
    behind a lock with your words, then "See what everyone said", a sheet
    with each name in its mention tone and the words in a hand. The reveal
    is said in the reader's own time, from `reveals_at`: "Your answer is
    private until Friday at 7 PM" in Bloomington, because "until Saturday"
    would be broken by hours there. The circle journal opens from the
    circle's name atop Today and from Settings → Circle. An answer can be
    reported once it can be read (`reports.response_id`, `moderation.py
    answer <id>`); deleting an account deletes its answers and detaches
    their reports.
  Deleting an account deletes all three; the export carries entries on your
  held photos, your reflections and your answers. Checked on the iPhone 17
  Pro simulator against a scratch copy of the screenshot circle, including a
  server clock moved to Saturday for the reveal, in light and dark.
- **Offline capture queue** (client) — no signal means the moment is kept
  locally and sent when the network returns (when Stanley answers again,
  `AppState.checkConnection`, or on Today's next pass; one send at a time),
  with a quiet "waiting to upload"
  card where it will land. The day law is claimed **locally** at the shutter,
  so a queued capture closes the camera exactly as a posted one does. A
  server refusal (another device used the slot) strands it honestly: the owner
  can save it to Photos or discard it, never a silent loss. Per circle since
  build 17: at most one waiting in each, each carrying its circle and sent
  there. One queued by an older build goes to the first circle joined.
- **Adaptive density** (client) — `Density(horizontalSizeClass)` in
  `Layout.swift` is the single source for every size that differs between the
  iPhone Duo's two displays: compact is the outer display (and every ordinary
  iPhone, which keeps today's behaviour exactly), regular is the inner one.
  Inner gets a 560pt journal column, a side-by-side shared moment, a two-column Held
  magazine, a horizontal profile header, a 600pt readable Settings column and a
  bigger Returned photo, and a readable column on onboarding as well as
  Settings. Only density and arrangement change — no feature is gated to either
  surface. `isLargeCanvas()` exists for enhancements that need real estate,
  never for gating, and is currently unused. Screen metrics come from
  `Density.canvasBounds()` — the window scene's own screen, not `UIScreen.main`,
  which on a two-display foldable names the primary display rather than the one
  the app is on.
- **Atmosphere** (**superseded in build 44**: two palettes, plain and Rain,
  chosen as Light, Dark or Rain; see Quiet Warmth, above. What follows is
  the history) — neutral by default, personality by choice (build 16).
  **Auto** is Stanley's own quiet look, no longer the season: warm paper
  (#F6F0E4 since build 20; it was #F8F6F1) and white cards in light mode, true black and a #1A1A1A card in
  dark, with a warm-charcoal / warm-white accent, so tabs and buttons are
  black and white with a little warmth. The five moods (Spring, Warm, Fall,
  Cool, Rain) are picked from a **menu** in Settings (a `Picker` with
  `.menu`; the pill row is gone). Each is a `Palette` (`Atmosphere.swift`):
  an `accent` (tab bar, buttons, bookmarks, edges), an `ink` for labels on
  an accent fill, an opaque per-mode `floor` (the root and every screen
  paint the same one, so overlaps are invisible), a `card` under every
  Today card, a `row` behind grouped-list rows (`.atmosphereRows()`, on
  every Form and List), and a `toggle` (the accent, except Auto's dark
  white, which would hide a switch's knob). Light mode mixes the tone into
  the system white. **Dark mode** is black with about 5% of the tone in the
  floor and 6% in the card (Rain 3% and 4%: fog, barely there); the mood
  lives in the accent. Pilot users called build 10–15's colored dark floors
  "terrible" and "artificial". Build 20 redrew the moods from real palette
  sources, each shifted off the obvious color so neighbors don't blur and
  none reads as a stock one: Spring is moss, not mint; Warm is honey, not
  amber; Fall is terracotta, not pumpkin; Cool is slate, not sky; Rain is
  fog on a window. Auto's accent and floor are a little warmer. Ambient
  only; never affects function. Since build 33, Spring's and Warm's light
  accents are darker in lightness alone, to 3:1 on their own card (moss
  `6F955B`, honey `B57C29`; they were 2.5:1), with their inks deepened so
  a label on the accent stays at 4.5:1. Dark accents unchanged.
  **The dark room** (build 24, `DarkRoom` in `Journal.swift`): pilot users
  kept saying dark mode looked bad, so dark mode stopped being the journal
  at night and is a photo gallery in a dark room. Pure black (#000000)
  floor and card in every mood, no paper and no grain anywhere
  (`PaperGrainView` draws nothing in dark); a photo is the card, bare on
  black with 4pt corners and no paper, shadow or lean (`asPrint` and
  `pastedFace` in dark); words in a warm white (#F0EBE3, `DarkRoom.ink`,
  set once at the root by `darkRoomInk()` and the only foreground change,
  so `.secondary` is that white at half strength); every rule, hairline and
  box in #2A2A2A (`DarkRoom.line`), barely there; a paper insert (mosaic,
  Returned, empty states, milestones) is the same black boxed in that rule;
  the sticky note keeps its lamplit yellow, without grain; Settings rows
  keep their step up from black. Only the tab bar and the accents carry the
  atmosphere. Light mode is the journal exactly as before: in light,
  `darkRoomInk()` hands back `.foreground` and every dark-room branch is
  off.
- **Spacing** (the polish pass, build 28, `Spacing` in `Layout.swift`) —
  one unit and its half and double, so every gap looks chosen: 8pt inside
  one thing, 16pt between sections (the masthead and the board, the board
  and the question, the question and the first day, any tucked-in card and
  what follows it, a day's mark and its first print, either side of the
  rule between two prints, a print and the next in Held, the grids on You),
  32pt before a new chapter (a new day in Today, a headed section on You, a
  friend's page in Held) and at the foot of every page above the tab bar
  (Today, Held, You, World). The page's side margin stays 20.
- **The journal's visual language** (**superseded in build 44** by Quiet
  Warmth, above; kept as history and for the screens' structure) (build 20, `Journal.swift`; in light
  mode since build 24, dark mode being the dark room above): the World
  tab's morning paper set the bar and every main page now matches it. Every
  page is paper (`atmosphereWash` lays the paper grain over the floor, so
  sheets, Settings' pages and the capture sheet are grained too). Main pages
  have a masthead (`JournalMasthead`) instead of a navigation bar
  (`journalPage()`, with a strip of the page under the status bar); pages
  pushed from them keep theirs. Every masthead (Today's, World's and the
  shared one) ends with 10pt of room under its hairline (build 22; pilot
  users wanted the title to breathe before the page begins). Thin rules (`Rule`) where other apps draw
  boxes; sections headed between a heavy rule and a hairline
  (`JournalSectionHead`); datelines and labels in small capitals
  (`smallCaps`). The paper keeps the serif; the journal writes in a hand
  (`Font.hand`, Noteworthy) for anything a person would write themselves:
  names, day marks, captions, bios, notes. Photos are prints on paper
  (`asPrint`, `PrintStock`), never cards. Only the look changed: every
  action, gesture and menu is where it was, Edit and Rested having moved
  into their mastheads. **Build 21 carried it to the edges:**
  - **Empty Today** (`TodayEmptyPage`): a sheet tucked into the page, "Nothing
    here yet." and "Your circle's first moment is waiting." in a hand, a
    rule, "Photos live for six days, then they're gone." in small capitals,
    with (since the QA audit, build 30) the camera inside the sheet; at
    90pt below it, it fell under the tab bar once the note row and the
    question were above it. Since build 31 it's shorter, so its foot clears
    the tab bar with a three-line question above it: "Nothing here yet.",
    then a 44pt camera ring with "Take today's photo" and "Your circle's
    first moment is waiting." beside it as one button, then the rule and
    the six days in small capitals, and 32pt of room beneath. Only once
    Today has answered (`todayLoaded`), so it never flashes up while photos
    load, and not while a capture waits to go up.
  - **Empty Held**: a sheet with a blank print (since build 24; four photo
    corners around nothing before) and "Nothing held yet. When you press
    and hold someone's moment, it lives here, long after it fades." The
    brief said "forever"; the subject wins
    on deletion, so it doesn't promise that. Shown only once Held has
    answered (`memoriesLoaded`); offline before that it says "Not here yet."
  - **Onboarding** (`OnboardingView`): the three pages, same words, on
    grained paper: "Stanley" in small capitals, a thing laid on the page (one
    print; three prints fading; four faces in watercolor tones), the
    headline in a hand on one line over the paper's double rule, the words
    beneath, ink dots for the page, and `WideButton` for Get started. The
    prints are an evening sky drawn in code, not photos.
  - **Today's photo already shared**: the capture sheet opens on the photo
    itself, a crooked print, and "Today's moment is out there. Come back
    tomorrow." with Done and no camera (`AppState.sharedToday`: your photo
    taken today still in Today in this circle). `slot_used` from the server
    says the same words (`APIError.sharedToday`); it used to say "You've
    already shared today's moment."
  - **Capture**: the frame is a print (photo paper, a hairline corner) before
    the shutter and after; the day's prompt and "One photo. This is today's."
    are in a hand; the place is written in a hand on a ruled line, and the
    caption is "In your words" in small capitals over a hand-written line,
    not boxed cards; "Who was there?" in small capitals with names in a hand.
- **Settings** (build 18), grouped the way iOS groups its own, every row in a
  group: **Circle** (Name, editable by the organizer through `PATCH
  /circles/{id}`; Members; **Invite Code**, one row opening its own page with
  the code, Copy Code, Share Invite and, for the organizer, Reset Code behind
  a confirmation; Join Another Circle; Leave Circle, red and last),
  **Appearance**, **Quiet** (the five notices, each with a line under it; the two reminders of build 39 each show a **Time** menu under them when on: Morning 9 AM, Afternoon 2 PM, Evening 6 PM, Night 9 PM, and show only when the server knows them; before build 39 it was the three notices, each with a line under it
  saying what it is, and the reason there are so few; Circle Posts shows
  only when the server knows it, `circle_posts_enabled` in `GET /me`), **Privacy & Security** (Require Face ID or Touch ID, whichever the
  phone has, Export My Memories, and About
  Your Account, a page with name, username and join date, then Sign Out,
  Blocked and Delete Account, one level down), and **About** (About Stanley,
  Terms of Use, Privacy Policy, Acknowledgements (Sentry's MIT notice, the
  production audit), and the version, "Stanley 0.2.0 (79)", at the
  foot). Build 26 put **Circle Journal** in Circle, under Members.
  Build 46 added a sixth group, **Journal**, under Appearance: Journal
  Title (shown only when the server keeps one).
  With more than one circle, a **Circle** picker heads the Circle group
  (build 30; documented earlier but missing until the QA audit).
  Since build 20 it sits on the journal's paper under its own masthead
  ("Settings", "Stanley, and how it's kept"), with section heads in small
  capitals; the rows themselves are unchanged.
- **Push** (build 18) — APNs directly, token auth (ES256 JWT, kept fifty
  minutes) over HTTP/2 (`httpx[http2]`), `apns.py`. `Notifier` logs each
  notice and hands it to the transport only **after the session commits**
  (`after_commit` on the sessionmaker), so a pass that rolls back sends
  nothing. `PushDelivery` sends to every phone the person signed in on
  (`push_tokens`, one row per token, `production` or `sandbox`) and deletes a
  token Apple calls dead (410, `BadDeviceToken`, `DeviceTokenNotForTopic`). A
  failed push is logged and missed, never retried into a second one. Without
  `APNS_KEY`/`APNS_KEY_ID`/`APNS_TEAM_ID` the notifier only logs. The app
  (`Push.swift`, an `AppDelegate` for the token) asks for permission **when a
  notice is turned on**, not at first launch, since both are off by default;
  if iOS refuses, the switch goes back off and a row opens iOS Settings. With
  permission, every launch and sign-in registers and sends the token (`POST
  /me/push-token`); sign-out removes it (`DELETE /me/push-token`), and a
  token follows whoever signed in on that phone last. Alerts are words only:
  no sound, no badge, priority 5. Checked on the simulator with `simctl push`
  of the server's own payload. **Circle Posts** (build 37) rides the same
  path with one difference: `send_circle_post_notices`, called from
  `POST /photos`, logs each notice with the photo and passes the request's
  `BackgroundTasks` as `later`, so `Notifier` hands it to APNs after the
  response (still only after the commit) instead of inside it; a circle of
  a hundred would otherwise hold the post open while every push went out.
  `users.circle_posts_enabled` (off, in the database too), `PATCH
  /me/settings`, cleared with the rest on account deletion.
- **Terms and Privacy** (build 18) — final copy, public at `/terms` and
  `/privacy` (plain HTML, no scripts; the privacy URL is the one App Store
  Connect wants), with `/support` beside them since build 34 (App Store
  Connect's Support URL: "Stanley Support", the contact address linked,
  "We'll get back to you within 48 hours", no effective date; server only,
  not in the app) and shown natively from Settings and from Welcome ("By
  signing in, you agree to the Terms of Use and the Privacy Policy", both
  links). One source, `server/stanley/legal.py`; the app's `Legal.swift`
  carries the same words and `test_legal.py` fails if they drift. About
  Stanley is the product story in three paragraphs. **Full versions**
  (build 18, effective November 1, 2026): the Privacy Policy in eleven
  numbered sections (about 1,950 words) and the Terms in eighteen (about
  2,050), the brief's seventeen plus Apple's minimum terms (section 17,
  before Contact). Lines may be `- ` list items or `## ` subheadings. Every
  claim is meant to be what the code does, checked against it when written:
  no email requested from Apple, the capture time the only metadata kept,
  coordinates only ever between the phone and Apple's geocoder, the town and
  country in headers and keyed by town, deletion immediate and out of the
  seven daily backups within seven days, held copies gone when the poster
  deletes, an exported copy beyond reach, the publisher's site when an
  article opens. Change the words with the code, and `PRIVACY_LABEL.md`.
  No straight double quotes or backslashes in the text (it's pasted into
  Swift literals). Not reviewed by a lawyer. **Set for reading, not in the
  journal look** (after build 25): legal text should look like legal text.
  In the app, `LegalDocumentView` is a plain white page (black in dark
  mode), no paper, grain or hand: the system font, a large title that folds
  into the bar, "Stanley" and the effective date under it, a divider, bold
  section headers, 5pt line spacing, a 680pt column, and the contact address
  (`Legal.contact`) a mailto link in the system's blue. On the web, `/terms`
  and `/privacy` (`legal.page`, the URLs App Store Connect links) are a white
  page with a 680px column, the system sans-serif at 16px, Stanley's name
  above the title, the effective date beneath it, bold headers, the contact
  address linked wherever it appears, a footer linking both documents, and
  a tighter layout under 480px. Still no scripts and nothing fetched from
  elsewhere; the CSP allows the inline stylesheet only. **Build 26** added
  the journal to both: entries and reflections only ever shown to you,
  answers sealed until Saturday at midnight UTC ("Friday afternoon or
  evening in the United States") and then read by the circle, from the week
  a member joined; how long each is kept; the export; and journal entries,
  reflections and answers as Content in the Terms (both effective November
  3, 2026, not yet deployed).
- **Errors in Stanley's voice** — no status code, server `detail` string or
  system description ever reaches the screen. `APIError` maps every server
  code and bare status to a sentence; `AppState.words(for:)` covers the rest
  (unreachable, undecodable, Apple sign-in). A failed upload says the day is
  still open, which is true: the server rolls the whole request back. No
  signal never fails at all — it queues. **An error is said over whatever
  is showing** (build 32, `Spoken` in `StanleyApp.swift`): a UIKit alert
  from the topmost view controller, tinted with the accent. It was a
  SwiftUI alert on the root, which closed any open sheet to show itself, so
  a note that didn't pin lost its words and a refused post would have lost
  its framed photo (the HCI audit's one critical finding). A sign-in the server turns down
  (a bare 401 on a request that carried a token: expired, secret rotated,
  account gone) signs out **automatically**. `APIClient.onTokenRejected`
  hands `AppState` the token that was refused, and the app signs out only if
  that's still the token it holds, so a late answer can't undo a fresh
  sign-in. It says why once (`APIError.signedOut`), and every other failure
  from the same cause stays quiet. It used to say "Sign out in Settings",
  which the name and circle gates can't reach.
  **Offline** (build 21) is a state, not an alert. A page that can't load for
  want of a connection (`AppState.missed`, every passive load) sets
  `AppState.offline`: each masthead says "Offline · it all catches up when
  you're back" under its dateline (`OfflineLine`), what was showing stays, and
  Held and World say they're waiting rather than empty. Something the person
  did (a story, a like) still says it didn't go through. While offline the app
  asks `GET /health` every 8 seconds, and when the network path or the app
  comes back to the front; once it answers, Today, the circle, Held and the
  profile load again, the paper if it's empty, anything queued goes up, and
  `reloads` tells the rest (member pages, Rested, milestones, Blocked, the
  Quiet switches, failed photos). Launched offline, it shows "Stanley can't be
  reached right now" and opens by itself: it used to fall through to the
  circle gate, as if the person had no circle, and stay there, and every tab
  raised the same alert, once per failed request.
- **The World Today** — the news in a **World** tab of its own (globe), the
  fourth of five: Today, Journal (Held until build 44), You, World, Settings. A morning paper on the
  counter, not a feed. Today is the circle's photos and nothing else. Since
  build 15 there are **two editions** (`server/stanley/news.py`), all
  keyless RSS, on by default, off with `STANLEY_NEWS=0`:
  - **National**, with summaries: **PBS News Hour**
    (`pbs.org/newshour/feeds/rss/headlines`) for a phone in the US, and for
    any phone that hasn't been located, since the pilot is in the US; **BBC
    World** (`feeds.bbci.co.uk/news/world/rss.xml`) for a phone located
    anywhere else. Twelve stories, each with the one- or two-sentence summary
    it was published with, trimmed to 60 words. `GET /news/today`, the
    country in an `X-Stanley-Country` header. Build 14 used Google News's top
    stories, which carry no summaries (Google's `<description>` is a cluster
    of other outlets' links), so an in-app reader had nothing to read. The
    country is never the region in Settings: on the simulators (and likely on
    the user's own phone) that's `en_IN`, and a student from abroad keeps
    their home region while living in Bloomington.
  - **Nearby**, headlines only: Google News's local feed for the town the
    phone is in (`news.google.com/rss/headlines/section/geo/<town>`, which
    redirects to that town's topic). Six stories, shown first as "Near
    Bloomington". `GET /news/nearby`, with the town ("Bloomington, IN",
    percent-encoded) in `X-Stanley-Town`. Only with location permission; no
    town, no section. Where the phone is goes in headers, never the query
    string, so it stays out of access logs. The server keys the cache by
    town, never by who asked, caps it at 50 towns, and drops a town nobody
    has asked about for a day.
  Each edition is one row of `news_editions` (key, fetched_at, articles;
  `news_cache` is dropped on startup), written by upsert. The background loop
  fills the US edition at startup and every 30 minutes; any other edition is
  fetched when someone asks and it's missing or 30 minutes old (a 5s
  timeout). Clients read only the server, so nobody but the server talks to
  the feeds. Parsing is ElementTree (no external entities, expat caps
  expansion), capped at 2 MB. Normalized once: text only, the outlet
  stripped from Google's headlines, http(s) links only (anything else
  crashes the Safari sheet), repeats dropped by link and by headline before
  counting. Each edition is its source's own pick, shown newest first. A
  failed fetch keeps the last good set; a set older than 6h is not served,
  and an empty tab says "No stories right now."
  **A morning paper** (build 19): no cards, no navigation bar, just a page.
  "The World Today" as a black serif masthead, "By Stanley" under it in
  small italic serif the way a paper names its publisher (build 22), then
  the heavy and hairline rules, the dateline ("SUNDAY, 1 NOVEMBER 2026 · PBS
  NEWS HOUR") in small caps, then the lead story across the full width (title-size bold serif,
  byline, summary), a rule, and the rest in columns (two on a phone, three on
  the Duo's inner display) split where the page is about half full, with
  hairline rules between stories and between columns. Nearby is a section
  under an italic "Near Bloomington" between rules. New York (the system
  serif) throughout, the only serif in Stanley; bylines in small caps.
  The page is the floor with paper grain, and a strip of floor sits under
  the status bar so the paper slides beneath the clock.
  **Reading in place** (build 15; build 18 for the two styles): a story with
  a summary (PBS, the BBC) shows the headline, outlet and time, the summary
  beneath, and a small italic "Read full article ↗"; the whole story opens
  `SFSafariViewController`. A headline-only story (Google's local feed) is
  the bold headline, the source line and "Read more ↗", with no empty space
  where a summary would be.
  Safari is presented by UIKit over whatever is on top (`StoryReader`): as a
  SwiftUI sheet, its Close forced a second dismissal that closed what was
  beneath it too. A notice boxed in a rule, under the masthead, asks once
  for location ("News from near you", Allow location / Not now) before the
  system sheet; "Not now" puts it away for good. The page names its outlet
  in the dateline and counts nothing. No likes, saves, shares, comments or
  notifications. News never
  appears in Today, Held, Returned, the export or any memory surface. It
  loads when the tab appears and on pull, never on a timer, and the pull
  runs as a separate `Task` because SwiftUI cancels a `.refreshable` task the
  moment the state it refreshes changes. The national stories don't wait for
  a location fix; if the fix finds the phone in another country, the
  national edition reloads once. The test suite turns news off by default,
  and an autouse guard fails any test that tries to reach a feed.
- **Safety/privacy** — bidirectional block (enforced on the feed, direct photo
  access, member profiles, **and the Held/Rested archive** — a blocked person's
  photos are hidden, never deleted; unblocking restores the thread intact),
  report (24h takedown), account deletion
  with cascading blob purge, signed URLs, a biometric app lock (off by default;
  named for the phone's own biometric since build 29, `Biometrics.kind` from
  `LAContext.biometryType`: Face ID with the faceid symbol, Touch ID with
  touchid on the Duo, no row at all without one unless the lock is already
  on, so it can still be turned off; the lock screen's Unlock says which, and
  the usage description is generic),
  memories export (zip). **In the app since build 18** (`SafetyViews.swift`;
  before, no build had ever called the server's report, block, photo delete
  or untag): every print has a quiet "…" at the end of its caption line
  (always drawn now), and its long-press menu and the stories sheet's
  toolbar carry the same rows: **Report Photo** on anyone else's, **Delete
  Photo** on yours, **Remove Me from This Photo** when you're tagged. A
  story's long-press menu has **Report Story** (not on your own). Reporting
  is one tap on a reason (seven since the production audit, which added "It
  sexualizes or endangers a child", plus Something else with your own
  words); the
  sheet says it goes to the person who runs Stanley, not the poster, and is
  read within a day, then offers to block them. A long press opens the menu
  without holding the photo (checked). **Block** sits at the foot of every
  member profile, behind an alert that says neither sees the other's photos
  or stories and they aren't told; **Settings → Privacy & Security → About
  Your Account → Blocked** (build 22; it was a row of Privacy & Security
  itself, more visible than something so rarely needed) lists the people you
  blocked (`GET /blocks`, faces and names, never who blocked you) with
  Unblock, next to Delete Account. Blocking refreshes Today only after
  its sheet has closed: refreshing under it removed the card that presented
  it and tore the sheet down. Delete's alert says whether it gives the day
  back, from `retake_on_delete` (owner-only, in the photo payload: today's
  photo with the redo unspent), never a guess. A report is logged as a
  WARNING ("A report is waiting for review: <id>"), which `fly logs` shows,
  and a story can only be reported by someone in its photo's circles.
  Account deletion leaves a bare row for
  tombstones and reports to point at, with no name, username, bio, Apple
  `sub`, avatar, time zone or settings, and takes the person's community
  note, notification log and Returned log with it (build 18; username, bio
  and those rows used to survive). Deleting a story detaches any report about
  it (`decay.delete_comments`, pointing the report at the photo instead):
  before, foreign keys refused, and one reported story made its photo's
  deletion, its purge and its author's account deletion fail.
- **The Home Screen widget** (build 40, November 12, 2026;
  `ios/StanleyWidgets/`, `ios/Shared/`, `WidgetFeed.swift`; screenshots in
  `docs/widget-build40/`). One WidgetKit widget, "Your circle", in three
  sizes, drawn on the atmosphere's paper (grained in light, the dark room's
  black in dark; light or dark is the Home Screen's, never the app's own
  Appearance setting, since build 41, below) in the journal's hand and
  small capitals:
  - **Small:** with a countdown running, the day's note as a torn slip
    under tape and the phase's words ("10 days for Home") over the circle's
    name; with none, the circle's name, the date, and "Today's moment"
    beside a ticked ring or "One photo waiting" beside a plus. A tap opens
    Stanley as it was left (`stanley://open`).
  - **Medium:** on the left your own newest photo still in the light (else
    the circle's newest) as a small tilted print; on the right the
    countdown's words and a clock of Days : Hours : Min, or, with no
    countdown, the circle's name and the newest note on its board. A tap
    opens Today (`stanley://today`, as the large one does).
  - **Large:** the countdown and its clock (the day's slip beside them), or
    the circle and its note, then a rule, then the circle's three newest
    photos as prints, each signed in the hand ("You" on yours), and the
    day's status at the foot.
  **Where it comes from.** The widget makes no network calls and holds no
  sign-in. The app (`WidgetFeeder`, a zero-size view behind the root)
  writes `widget.json` (`WidgetSnapshot`: circle name, atmosphere,
  countdown, the day today's photo went up, the newest note, up to four
  photos) and 480px copies of those photos into the App Group folder
  `group.com.ayushkapileshwar.stanley`, whenever what the widget shows
  changes and each time the app comes to the front or leaves it, then asks
  WidgetKit to reload. The copies come from `PhotoMemory` when Today has
  already shown the photo, else from the server's thumb; they're excluded
  from backups. The timeline (`StanleyTimeline`) re-reads the folder every
  30 minutes; in between it carries an entry for each whole minute of the
  next hour while a countdown's clock is running (the clock shows minutes,
  not seconds, and each entry is drawn as it reads a second in, so its
  minute is the app's), one at midnight, and one when the photos go stale.
  **What it won't keep** (the subject wins on deletion, as far as a widget
  that can't go online is able): photos are shown for at most 24 hours
  after the app last wrote them and never past their own six days, fading
  as Today fades them, and the widget deletes the files then; a note only
  on its own day; nothing of anyone's while the app lock is on (name,
  countdown and status only); the folder emptied on sign-out; and **no
  photos or note at all while no Stanley widget is on the Home Screen**
  (`WidgetCenter.getCurrentConfigurations`), since with no widget nothing
  would clear them. So a newly added widget says "Open Stanley to see your
  circle." until the app is next opened, and "Nothing in the light right
  now." only when the app's last look, within the day, found Today empty
  (`emptied(at:)`). Signed out, or in no circle, it's "Stanley" and a line.
  It counts nothing and names only first names, as Today does.
  **Shared code.** `ios/Shared/` is compiled into both targets:
  `Countdown.swift` (moved from the app), `AtmospherePalette.swift` (the
  palettes; the view modifiers stayed in `Atmosphere.swift`),
  `PaperGrain.swift`, `Hand.swift` (`Font.hand`, `Font.keepsake`),
  `JournalColors.swift` (`DarkRoom`, `PrintStock`), `NotePaper.swift`
  (the sticky paper, `Tape`, `TornEdge`), `WidgetSnapshot.swift` and
  `WidgetViews.swift`. The extension is `com.ayushkapileshwar.stanley.widgets`;
  both targets carry the App Group entitlement. The app answers the
  `stanley` URL scheme through `onOpenURL` (no scheme is registered in the
  plist; only the widget uses it): `today` switches to the Today tab
  underneath whatever sheet is open and closes nothing. A Debug build
  launched with `STANLEY_WIDGET_GALLERY=1` draws the three sizes in the
  app, from the same views. **Checked on the iPhone 17 Pro simulator** with
  the real widget on the Home Screen, all three sizes, light and dark,
  against a circle with the `india` countdown: the tap opening Today from
  the Held tab, the clock's minute matching the app's, the folder emptied
  with no widget installed and filled again once one was added and the app
  opened. Not seen: a real phone, the Duo, the Lock Screen (no accessory
  sizes exist), or a full day passing.
  **Build 41** (November 13, 2026; screenshots in `docs/widget-build41/`)
  fixed light mode. Build 40 drew the widget's content in the app's own
  Appearance when it was set to Light or Dark, but the system draws a
  widget's container background in the Home Screen's appearance whatever
  the content's environment says. With the app set to Dark on a light
  phone, the dark room's warm white words, black clock cards and bare
  photos landed on cream paper and couldn't be read
  (`before-app-dark-phone-light.jpg`). Now the widget follows the Home
  Screen alone: `WidgetSnapshot.appearance` is gone, and nothing overrides
  `colorScheme`. On paper, small capitals and asides are the ink at 70%
  (62% before), a sentence the widget says when it has nothing to show
  ("Open Stanley to see your circle.") at 85%, and the clock's cards are
  photo paper with a hairline and a print's soft shadow (they were the
  atmosphere's card color, all but the paper itself). The dark room's
  values are untouched. Checked on the 17 Pro simulator's real Home
  Screen: large, medium and small in light, large and medium in dark
  (the large one with the app still set to Dark, the case that broke),
  and the no-photos line with the app lock on.
- **Letters to the circle** (build 42, November 13, 2026;
  `circle_letters.py`, `routes/circle_letters.py`, `CircleLetters.swift`;
  screenshots in `docs/letters-build42/`). Once a month each person may
  write the whole circle one letter, unsigned, 500 characters at most. All
  of a month's letters open together when the month ends and are read for
  seven days, then deleted.
  - **Server.** `circle_letters` (id, circle, author, body, `month` as its
    first day, `revealed_at`, created/updated; one row per person per
    circle per month). `POST /circles/{id}/letters` writes or rewrites
    this month's (the month is the writer's own, from the zone the phone
    sends; the word filter and the journal's rate limit on it; 409
    `circle_letters_opened` once that month's are out). `GET
    /circles/{id}/letters/mine` is what Today's cards are drawn from: the
    month, `open`, `reveals_at`, your own `letter`, and `revealed` (the
    month that's out, when it opened and goes, and your own letter in it)
    while there's something to read. It is byte for byte the same whether
    or not anyone else has written. `GET /circles/{id}/letters/reveal`
    gives `{id, body}` for each letter, ordered by id (random, the same
    shuffle for everyone, nothing to do with when each was written), or
    403 `circle_letters_sealed` before the month ends and after the seven
    days. `DELETE /circles/{id}/letters/mine` takes yours back, this
    month's by default or `?month=2026-11` for one that has opened, which
    then goes for everyone.
  - **When they open** (`circle_letters.opens_at`,
    `decay.open_letters`): at the first moment the month is over for
    every member, by the time zone each phone last gave
    (`users.tz_last_seen`; a zone nobody can read is passed over, none at
    all is UTC). For a circle in one place that is local midnight as the
    last day ends. The brief said "midnight (user's local time)"; it is
    one moment and not each reader's own for the reason in the locked
    rule. `revealed_at` is stamped on the month's letters together, by
    the sweep and by any request about the circle's letters, and is the
    moment they opened, not when it was noticed; from then nothing about
    them changes but their deletion (`decay.clear_letters`, seven days
    on; reads stop on the hour without the sweep). Someone who joins after
    they opened doesn't read them.
  - **Leaving, deleting, reporting.** Leaving a circle (or being removed)
    takes a sealed letter and leaves an opened one. Deleting an account
    deletes every letter, opened ones included. A report
    (`reports.circle_letter_id`, not a foreign key) keeps the letter's
    words and its writer's id in `reason`, since the letter is gone
    within the week; the reporter is told nothing of whose it was.
    `moderation.py circle-letter <id>` takes one down, and `show` names its
    writer. The export carries your own letters that still exist.
  - **In Today**, where the week's question sits (`CircleLetterCards`):
    an envelope drawn in pen (`EnvelopeMark`) beside "Write something
    your circle should know" and "Anonymous. Revealed at the end of the
    month."; once yours is in, a wax seal in the accent on the envelope
    and "Your letter is sealed" behind a lock, with when it opens. The
    card is there all month; a tap opens `LetterWritingSheet` (the prompt
    as the line to write on, what becomes of it said plainly, Seal, and
    Take It Back once one is in). For the seven days after a month ends
    a second card sits above it, "Letters from your circle", its seal
    breaking and flap lifting as it comes onto the page.
  - **Reading them** (`OpenedLettersSheet`, `LetterSlip`): each letter
    starts as a sealed envelope and opens as it's scrolled to (the first
    few one after another): the seal breaks, the flap lifts, and the slip
    comes out and settles as the envelope goes; only a fade under Reduce
    Motion. Each is on a slip of barely tinted paper torn along the
    bottom, a little crooked and a little off the middle, its words in
    the hand. The paper, lean and tilt come from the letter's id
    (`CircleLetterPaper`), never from a person, and aren't the mention tones.
    The ink fades over the week as a photo does. A long press reports a
    letter (the sheet says the operator can see who wrote a reported
    letter, and offers no block, there being nobody to name) or, on your
    own, takes it back; the app knows which is its own person's only
    because `/letters/mine` said so. No counts, no replies, no reactions.
  - A light haptic when a letter is sealed (`Haptics.circleLetterSealed`).
  - **Checked on the iPhone 17 Pro simulator** against a scratch circle
    with a server whose clock was moved into December: writing, the
    sealed card, the reveal card, the letters opening one by one, a
    report reaching the database with the writer's id, taking one's own
    letter back, light and dark. Not seen: a real phone, the Duo,
    VoiceOver, a circle across time zones (tests only), or a month
    actually ending.
- **The polish pass** (build 39, November 11, 2026; `Polish.swift`,
  `HeldViewer.swift`; screenshots in `docs/polish-build39/`). No feature
  changed but the two reminders above; everything is quick, silent, and
  still under Reduce Motion.
  - **A held photo opens** (`HeldViewer`): a tap on a print in Held gives
    under the thumb (to 97%, `PressedPrint`) and lifts to the whole screen
    over black, by the system's zoom transition (iOS 18 and up,
    `matchedTransitionSource` on the print; a plain cover on 17). Under
    it: caption in the hand, place and date, "Held on … · From Ines" (or
    Yours), the circle when there's more than one, and on your own photo
    your journal entry. Swipe sideways through every held photo; pinch to
    4× and drag, double-tap in and out; swipe down, a tap on the dark, or
    the ✕ closes, and the print it goes back to is the one showing. The
    pages size themselves inside the safe areas by hand: the paging scroll
    view applied the top inset twice and pushed the words off the foot.
  - **A note is written on the note** (`NoteBoard`, `WritingNote`;
    `NoteEditor`'s form sheet is gone): a tap on yours, or the blank one,
    and the note straightens and takes a cursor, the words in the hand on
    its paper under its tape, Cancel and Done written along its foot. Done
    pins it once the server has it (the haptic then, as before); a note
    that didn't pin stays open. Rub out all of your note's words and Done
    reads Take Down (asked first); a long press on your note offers Edit
    and Take Down too. The board holds still while you write.
  - **A story's name is in its writer's tone** (`StoryLine.text`,
    `MentionDirectory.nameColor`): the same watercolor their mention has,
    given on first use, in Today, the stories sheet and profile sheets. The
    words stay secondary. Someone not in the circle on screen keeps ink.
  - **Small things:** the double-tap heart throws four small hearts up
    and out (`HeartBurst`); a photo drifts up to 7pt behind its print as
    Today scrolls (`Drift`, by `onGeometryChange`: `visualEffect` broke
    the tab bar, below); photos that haven't arrived shimmer in the card
    color, and Today's first load is two shimmering prints
    (`Shimmer`, `TodaySkeleton`); a loaded picture fades in over 0.2s;
    pull to refresh turns a sketched sun in the accent in place of the
    spinner (`sunRefreshable`, iOS 18 and up); a tab's page fades in over
    0.15s (`tabFade`); the "+" swells gently every five seconds until
    today's photo is up (`gentlePulse`); every face has a 1pt ring in the
    accent (`AvatarView`); the weekly question's top-right corner is
    folded over (`paperInsert(fold:)`, `SlipShape`, `FoldedCorner`); a
    sticky note has a second, softer shadow.
  - **The tab bar, again.** iOS 26's glass decides light or dark from the
    scrolling page under it, not from what's drawn over that page, so a
    near-black photo under the bar still turned it dark through build
    31's band (seen with this pass's test circle; it stayed dark). Each
    tab's page now stops a point short of the bar (`SolidTabBar`: a 1pt
    bottom padding, the floor behind it, a 20pt fade above), so nothing
    scrolls under the glass. Checked with a near-black photo at the bar's
    edge in light mode and a pale one in dark.
  - **Not done, and why:** sheets "sliding up with a bounce" and the
    page behind scaling to 0.98 are the system's own sheet presentation,
    which SwiftUI gives no control over short of replacing every sheet
    with a custom overlay (and losing swipe-to-dismiss, detents and
    keyboard handling); iOS already springs sheets and steps the page
    behind back. Left as the system's.
- **One circle's countdown** (build 35, a product decision on 2026-11-06;
  **in Today a flight path since build 74**, above, which wins over the
  route, words and flip clock described here; the widget still has them;
  for Ayush's circle going home to India for Thanksgiving). A flag, not a
  feature: `circles.countdown`, a JSON column, null for every circle but the
  one it was set on, returned by `/circles/mine` with the circle on screen.
  Set only by hand with `scripts/set_countdown.py` (`find`, `show`, `set`
  with the `india` preset or a JSON file, `clear`; standard library only, so
  it can be piped to Fly like `integrity_check.py`). Nothing in the app or
  the API creates one. Under Today's dateline the app draws `CountdownRoute`:
  a dotted route sketched edge to edge, a dot at the start, a ring at the
  end, a light SF `airplane` along it by how much of the wait since
  `start_date` has passed, and the phase's words in Noteworthy beneath, all
  in the secondary ink and not tappable. Phases (`Countdown.phase(at:)`,
  the words since build 36): before the day, "16 days for Home", two
  calendar days left "Almost Home", one left "Tomorrow", each over a
  **flip clock** (build 36) counting to the first second of the day in
  `target_tz`; the day itself, plane at the end ("Bags packed, hearts full.
  Let's go home.", no clock: the moment has come); then until `arrives_at`
  ("You're in for an awesome journey!"); then a drawn SF `house` in place of
  the route ("How's home?") until `home_until`, after which nothing is
  drawn. Which words is a matter of calendar days; the number in them is
  the clock's own whole days, so the two never disagree (Nov 6 at 7 PM CST
  is "16 days for Home" over 16 : 05 : 00 : 00, though Nov 23 is 17
  calendar days off). Landing and the end are stored with their own IST
  offsets (Nov 25 02:30 IST, which is Nov 24 15:00 CST, and the start of
  Nov 28 IST). **No emoji in the countdown** (build 36, a product
  decision): the plane and the house are drawn, `set_countdown.py` refuses
  a symbol in the label or a message, and a photo posted on the day itself
  gets a tiny drawn plane after the time in its byline (`PrintByline`'s
  `plane`; it was a ✈️). **The flip clock** (`FlipClock` in
  `CountdownRoute.swift`): Days, Hours, Min, Sec, each two digits on a
  little card of the atmosphere's card color with a hairline round it and
  one across the middle where a flip card splits (black boxed in the
  room's gray in the dark room), colons in the secondary ink between. The
  digits are SF Rounded semibold with even widths, 20pt since build 38
  (the centerpiece; 16pt in build 36), scaling with Dynamic Type up to
  24pt so the row still fits a 375pt phone; the labels are the hand, bold,
  10pt, in capitals beneath.
  Each digit flips on its own as it changes, a 0.3s rotation about its
  middle (`rotation3DEffect` on X with a little `scaleEffect`), the old one
  tipping away as the new one comes up; only a fade under Reduce Motion;
  silent. A `TimelineView` ticks on whole seconds while the clock counts
  and each minute after. VoiceOver reads the words and what's left to the
  minute, not a number every second. **Daily notes** (build 36 as trip
  reminders every three days; **one for every day since build 38**): the
  countdown's `reminders`, keyed by calendar days left, "0" being the day
  itself, a slow story from casual to excited: "17": "The countdown
  begins.", "16": "Start making lists.", "14": "Two weeks. Let that sink
  in.", "7": "One week. ONE WEEK.", "3": "Three days. Check your
  passport.", "1": "Tomorrow. TOMORROW." and "0": "Let's go home." (the
  rest in the preset). None carries an emoji now; the script still allows
  one in a reminder, never in the label or a message. On its day only, a
  `ReminderSlip` sits above the route: a scrap of the sticky note's paper
  (lamplit in the dark) torn along the bottom (`TornEdge`, from a seed of
  its words), as wide as its words up to 250pt (a longer note wraps at
  180pt onto two lines rather than stretching into a banner), under a
  small strip of `Tape`, 2° to 4° off square, the words in the hand at
  14pt in the note's ink. It fades in as it settles 8pt down onto the page
  each time the page shows it (just the fade under Reduce Motion). Nothing
  to dismiss, nothing that notifies. The day itself's note sits over "Bags
  packed, hearts full. Let's go home.", so the words repeat that day. A
  build before 38 shows the notes for 17 to 1 and skips the day itself's. It counts days, never people, so it sits outside "No
  counts"; a countdown would still break the rule for notifications. A
  countdown the app can't decode is dropped and never fails the circle
  (`CircleInfo.init(from:)`), and one written before build 36 (with
  `emoji`, without `reminders`) still reads.


- **The day's entry, up to three photos (build 81)**, a deliberate reversal
  of "one photo per person per circle per day" (CLAUDE.md, the first locked
  rule, with the reasoning). The entry is the existing `photos` row: its
  three keys are the first photo, and `photo_images` (`PhotoImage`, a
  position 1 or 2) holds the others, keyed `{photo_id}/{image_id}/orig.jpg`,
  `deriv.jpg`, `thumb.jpg`, the original encoded after the response as a
  capture's is. So the slot, the 12-hour gap, the redo, decay, keeps,
  hearts, stories, reports and the Circle Posts notice are the entry's with
  no change. `POST /photos/{id}/images` (multipart `file`, `tz`; the upload
  rate limit) adds one while the entry's `local_date` is the owner's day by
  the zone sent (409 `day_over` after, `entry_full` at three); nothing
  notifies and there are no words to filter. `DELETE
  /photos/{id}/images/{image_id}?tz=` takes one out (409 `last_photo` for
  the only one: deleting the entry is `DELETE /photos/{id}`, with its
  redo); taking out the first moves the next one's keys onto the entry's
  row, so the entry keeps its id and everything on it. The photo payload
  keeps `urls` (the first photo, the shape every build from 17 reads) and
  adds `images` (`{id, image, thumb}` in order, the first id the entry's)
  and `editable_today` (owner only: still their today by `tz_last_seen`).
  `scrub` takes every photo of the entry, so a delete and an unkept purge
  do; a kept entry keeps all of them. The R2 script's `referenced_keys`
  (so `reconcile` never deletes a further photo), `integrity_check.py`,
  the moderation tool's `preserve_photo` (each photo in a folder of its
  own) and the export (`more_images` beside `image`) name the further
  photos. Covers, the mosaic, milestones and the journal's pages use the
  first photo, unchanged (the cover rule was asked a fourth time and kept).
  On the phone: `Photo.images`/`editableToday`, `pictures` falling back to
  `urls`; `Scrapbook.swift` lays two or three photos out as placed prints
  (the first largest to one side, the second over its lower corner, the
  third tucked at the other edge; a lean of 3° to 5° with a degree of
  jitter from each photo's id; the whole page mirrored by the entry's id;
  later prints on top), never a grid; one photo draws as before. Double-tap,
  the heart, Hold and the bookmark act on the whole entry. The photo menu
  has "Add a Photo" (gone when the entry is full, never a number) and, on a
  pressed print while the day lasts, "Remove This Photo"; Add opens the
  camera in an add mode ("Add to today's.", no place or caption steps).
  Copy says "one post a day" (Welcome, Onboarding's "One day at a time.",
  About, the circle gate, Settings), and the Terms' rule line and the
  policy's paraphrase say the same; the Terms are dated November 19, 2026.
  **The Journal tab is the one the app opens to** (`StanleyApp`: `tab =
  .held`), a product decision in the same brief. Left as they were: the
  Held viewer, the mosaic, the returned card, the widget and the book's
  pages show an entry's first photo (all but the returned card show the
  whole day since build 84); the brand line "One Day, One Photo".
