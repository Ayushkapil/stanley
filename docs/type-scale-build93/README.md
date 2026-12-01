# Type scale and Dynamic Type (build 93)

December 1, 2026. Parts 2 and 3 of the brief "Add writing shapes to the page
editor, and check the type scale against Apple's". Parts 1 to 3 are the
report as it was made, before anything changed. Ayush then said to fix
what it found; what changed is under **After**, at the foot. The
handwriting face and the colours are out of scope; this is size and
spacing.

**How it was measured.** Stanley's sizes are read from the code. The hand's
metrics were measured with UIFont: Noteworthy Light at 19 has a line height
of 30.7 and an x-height of 10.2, while SF at 17 has 20.0 and 8.95. Apple's
numbers are its published iOS text styles at the default size (Large) and the
largest (AX5). Notes and Journal aren't installed on this simulator, so
neither app was opened. The comparison is with the styles Apple's own apps
use. The tap-target minimums are from the Human Interface Guidelines: 44×44
by default, 28×28 at the least. Text is 17 by default and 11 at the least.

| Apple's style | Large | AX5 |
|---|---|---|
| Large Title | 34 / 41 | 60 / 70 |
| Title 2 / Title 3 | 22 / 28, 20 / 25 | |
| Headline / Body | 17 / 22 | Body 53 / 62 |
| Callout / Subheadline | 16 / 21, 15 / 20 | |
| Footnote | 13 / 18 | 44 / 52 |
| Caption 1 / Caption 2 | 12 / 16, 11 / 13 | 43 / 51 |

## 2. The type scale at the default size

**The writing is not smaller or tighter than Apple's.** The hand on a page is
19pt with a ruled line every 31pt. Apple's body is 17pt on 22. The hand's
lowercase is taller (x-height 10.2 against 8.95), with 9pt more between
lines. Other text that matches Apple's or runs larger:

- headings on a page: bold hand at 24, against Title 3's 20;
- the weekday over the landing: hand 32, scaled like Large Title, about the
  same height as Apple's 34;
- the page number: Footnote 13, the same as Apple's.

**What is smaller is the text around the writing:**

| Where | Stanley | Apple's equivalent |
|---|---|---|
| "PRIVATE ▾" / "SHARED WITH …" under a page's date (`PageTag`) | **9.5, fixed**, may shrink to 6.7 | Caption 2, 11 (the minimum) |
| The date over a page (`PageHeading`, small capitals) | 10, scales, may shrink to 7 | Caption 2, 11 |
| The date and book name over the landing (`LandingHeader`) | **11, fixed** | Footnote 13 / Caption 1 12 |
| The calendar and chevron glyphs beside them | 10 and 9, fixed | n/a |
| Cancel / Done over the editor | Subheadline 15 | Body 17 (a bar's buttons) |
| Mine / Ours | 15 | Body 17 |
| The landing's "while you were away" rows | Subheadline 15, may shrink to 11.25 | Body 17 (a list row) |
| The prompt over a blank page | hand 16, may shrink to 12.8 | Body 17 (a placeholder) |
| The writer's name under a shared page | hand 15, the hand's size less 4 (21 at most, while the hand stopped at 25) | Subheadline 15 |
| The formatting bar's symbols | 16, fixed | Body 17 |
| Book names on the landing's cards | hand 18, may shrink to 10.8 | Headline 17 |

**Tap targets.** Apple's minimum is 44×44, and 28×28 at the least.

Under 44:

- **Cancel and Done**: the row is 44 tall, but each button is only as big as
  its word. Done is about 38×20.
- **The prompt line**: it's one ruled line, 31 tall. The refresh arrow's
  frame is 44×44 inside that 31pt row, and its glyph is 12pt light.
- **The "PRIVATE ▾" menu**: its words are 9.5pt. Its hit area wasn't
  measured.

Meet 44:

- the formatting bar: 54 tall, each button 44×44. It has no Large Content
  Viewer, which Apple's bars show on a long press at the accessibility sizes;
- the inks: 20pt dots in 44pt frames;
- the book name over the landing: 44 tall;
- the strip's rows: 48;
- the book cards: 62.

## 3. Dynamic Type at the accessibility sizes

Screenshots in this folder:

- the landing: `landing-large.png`, `landing-ax1.png`, `landing-ax5.png`;
- the editor: `editor-large.png`, `editor-ax1.png`, `editor-ax5.png`,
  `editor-ax5-shape.png` (the Shape menu at AX5).

**At AX1** (the first accessibility size) it already starts to go:

- **Editor**: Cancel and Done grow and push the date off. It reads
  "TUESDAY, 1 DECEM…". The "PRIVATE ▾" tag doesn't grow.
- **Landing**: the strip cuts the circle's name ("…open in T…"). "Tuesday"
  doesn't grow from Large: the minimum scale factor absorbs it.

**At AX5** (the largest), the landing:

- The date and the book name don't grow (11, fixed).
- "Tuesday" grows only about 23%: it may shrink to 60% to stay on one line.
- "MINE · PAGE 2" is cut to "MINE · P…".
- **The writing and its placeholder stop at 25** (`Book.swift:89` caps the
  hand at 25), where Apple's body is 53. **The page number, in Footnote,
  grows past the writing it numbers.**
- The book names fill the fixed 62pt cards.
- The strip reads "Today's quest…": the circle's name is gone, the chevron is
  huge, and the "?" and envelope glyphs stay at 16.
- The tab bar's labels don't grow. That's iOS's own behaviour; it shows them
  in the Large Content Viewer on a long press.

**At AX5, the editor:**

- **Cancel and Done grow very large and run over "TUESDAY, 1 DECEMBER" and
  "PRIVATE"**, which don't grow. The text overlaps.
- The formatting bar's symbols stay at 16, and there's no Large Content
  Viewer.
- The hand is capped at 25 and the headings at 32.
- The system's own pieces scale correctly: the Shape menu, the "Leave this
  page unwritten?" alert, and the keyboard.

## After

Ayush said to fix what the report found. Only sizes, spacing and layout
changed. The hand is still Noteworthy, and every colour is as it was.

**The small labels** (part 2's table):

- **The date over a page and "PRIVATE ▾" / "SHARED WITH …"** are Caption 2:
  11 at Large, growing with the text size up to 24 (reached at AX2). The
  head of the page grows with them (`BookLayout.headScale`), and neither
  shrinks below 90% of its size.
- **The date and book name over the landing** are Caption 1, 12 at Large
  and up to 24. Their glyphs grow with them. At the accessibility sizes
  the book's name goes under "Tuesday" instead of beside it.

**Words and targets**:

- **Cancel and Done** are Body, with 44×44 targets. Past Large they get a
  line of their own over the date, and the page's head moves down to make
  room. They stop growing at xxxL, and a long press shows them in the Large
  Content Viewer, as iOS's own bars do.
- **Mine / Ours** are Body, stop at xxxL, and show in the Large Content
  Viewer.
- **The "while you were away" rows** are Body. At the accessibility sizes
  they wrap instead of cutting the circle's name, and their glyphs, faces
  and chevron grow with them, within bounds.
- **The formatting bar's symbols** grow from 16 to 22, and a long press
  shows each one in the Large Content Viewer.
- **The suggestion's arrow** grows from 12 to 24. Its target is 44 wide,
  and at least as tall as a ruled line.
- **The book cards** grow from 62 to 124 at the accessibility sizes, with
  their names on up to two lines.
- **The writer's name under a shared page** stops at 21, as it did when the
  hand stopped at 25.

**The writing**:

- **The hand has no cap now.** It follows Body: 19 at Large, about 31 at
  AX1, 59 at AX5 (Body there is 53). It never goes below 17. Its ruled
  lines widen with it, about 96 apart at AX5.
- **"What happened today?"** may take two ruled lines. At AX5 it reads in
  full instead of "What happened tod…". At Large it's where it always was.
- **The page number** stops growing at AX2, so it no longer outgrows the
  writing it numbers.
- **The suggestion over a new page.** At Large nothing changed: one line,
  and a suggestion that doesn't fit one line isn't offered (22 of the 40
  didn't; since build 95 all forty are shortened to fit, and a test holds
  them to it). At the accessibility sizes it may take up to three lines, but
  only as many as leave a line to write on above the inks and the keyboard.
  So it's chosen once the page has settled with the keyboard up. On an
  iPhone 17 Pro with the keyboard up:
  - AX1: one or two lines;
  - AX2: one line;
  - AX3 to AX5: none, since a ruled line there is 73 to 96 tall and only
    about one fits above the keyboard.

  The first fix let three lines run under the inks and the keyboard at
  AX5, with the cursor on top of the first; this one is what replaced it.

**The landing at the accessibility sizes scrolls.** The day, the page (at
least four lines of writing), the books and every row of the strip are
there in turn. A drag up the page scrolls, and a drag across still turns
it. A drag down no longer shuts the book on the landing, where there's no
book to shut.

**Left as it was:**

- the `SmallCaps` default of 10, which other screens use;
- the "PRIVATE ▾" menu's target, which is the whole head band, 44 or more
  tall;
- the tab bar's labels, which are iOS's own.

**Checked.** The app builds (`-scheme Stanley`). On the iPhone 17 Pro
simulator at Large, AX1 and AX5:

- At Large the landing and the editor are as they were, apart from the
  labels at 11 and 12 and Cancel and Done at 17.
- At AX1 the date isn't cut off, the strip wraps and the landing scrolls.
- At AX5 nothing overlaps or is cut off, on the landing or in the editor.

After screenshots:

- the landing: `landing-large-after.png`, `landing-ax1-after.png`,
  `landing-ax1-after-scrolled.png`, `landing-ax5-after.png`;
- the editor: `editor-large-after.png`, `editor-ax1-after.png`,
  `editor-ax5-after.png`.

