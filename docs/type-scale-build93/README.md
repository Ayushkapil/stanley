# Type scale and Dynamic Type (build 93)

December 1, 2026. Parts 2 and 3 of the brief "Add writing shapes to the page
editor, and check the type scale against Apple's". **A report only: nothing
here has been changed.** The handwriting face and the colours are out of
scope; this is size and spacing.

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
| The writer's name under a shared page | 15, fixed | Subheadline 15 |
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

Nothing has been fixed yet. It's waiting on Ayush (`OPEN_ITEMS.md`).
