import SwiftUI
import UIKit

// The journal's pages (build 46; a book with a cover in build 45). The
// Journal tab is the pages themselves: it lands on today's, and everything
// before it lies behind, a swipe to the right at a time. This file is the
// book before anything is drawn: how big a page is, what kinds of page
// there are, how a long day is broken across pages, and how the pages are
// put in order (oldest first, as a book is bound, so today's is the last
// and turning back goes back).
//
// Everything in it is the person's own, and nobody else ever sees it: the
// pages they wrote and kept to themselves, the photos they kept, the
// letters written to them and opened, and their weekly reflections. A page
// they've shared isn't in it (build 87): it's in that circle's book.

/// Which page the journal should be at when it's shown.
enum BookStart: Equatable {
    /// Today's page, where the tab lands.
    case today
    /// A day's page ("2026-11-14"), as the widget asks.
    case day(String)
    /// In the shared journal, the spread your own page of today is on:
    /// where a page just shared has landed.
    case own
    /// In the shared journal, the page with this id (build 87): an older
    /// page just shared, which has left your own book for this one.
    case shared(String)
}

/// Whether pages are ruled (build 52): off by default, so a page is blank
/// paper; on in Settings → Appearance → Ruled Paper, faint lines on every
/// written page of both books. The words sit where they would either way.
enum RuledPaper {
    static let key = "stanley.ruledPaper"
    static var on: Bool { UserDefaults.standard.bool(forKey: key) }
}

/// What the journal is called when nobody has named it, and how long a
/// name may be. The name is kept in Settings since build 46 (it was
/// written on a cover) and shows at the head of each month's opening page.
enum JournalName {
    static let fallback = "My Journal"
    /// Short enough to stay on the cover in the hand (build 76; it was 60).
    static let limit = 40

    static func shown(_ title: String?) -> String {
        let given = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return given.isEmpty ? fallback : given
    }
}

/// The size of a page and where things sit on it. One of these is made from
/// the room the Journal tab has; pages are broken and drawn from the same
/// one, so what the breaker fits is what the page shows.
struct BookLayout: Hashable {
    /// The strip down the right of the page that isn't page: the rest of
    /// the book seen edge-on, where the ribbon is.
    static let edge: CGFloat = 18

    /// How wide the page has to be for the shared journal to lie open as
    /// two pages side by side. No iPhone's page reaches it (the widest is
    /// about 422pt) and the Duo's inner display clears it either way: its
    /// 669pt leaves a page of 651pt, or about 561pt if the tab bar is a
    /// dock down its side as on the cover (not known: that display has
    /// never been seen). It was 600pt, which a dock would have defeated.
    static let spreadWidth: CGFloat = 500

    /// The page itself: from the screen's top to the tab bar, and from the
    /// left edge to where the fore-edge begins.
    let width: CGFloat
    let height: CGFloat
    /// The screen's own safe edges: the page runs under them, its words don't.
    let safeTop: CGFloat
    let safeBottom: CGFloat
    let safeLeading: CGFloat
    let safeTrailing: CGFloat
    /// The hand's size, following Dynamic Type as Apple's body does: 19 at
    /// the default size, where body is 17 (the hand's letters are a little
    /// smaller for their size), and 59 at the largest, where body is 53.
    /// Never under 17. It was held at 25 until the type scale report (build
    /// 93), which left the writing at half body's size at the largest
    /// size; a page that holds fewer lines is turned more often instead.
    let fontSize: CGFloat
    /// How far the labels at the head of the page (the date, where it's
    /// shared) have grown from their size at the default: Caption 2's
    /// growth, stopping at AX2 so the head leaves the page room to be
    /// written on. 1 at the default size and every size under it, so the
    /// page there is laid out exactly as it was before.
    let headScale: CGFloat
    /// Set for a page with no running head (build 101: the Journal's
    /// landing, where the book is named by the switcher at the top and by
    /// the card at the foot already). The head's own line goes and what
    /// was under it comes up by that line's height, so the first ruled
    /// line rises instead of sitting under a gap. The page keeps its top
    /// margin, its size and its line length.
    let headless: Bool

    init(
        size: CGSize, safeTop: CGFloat, safeBottom: CGFloat = 0, safeLeading: CGFloat = 0,
        safeTrailing: CGFloat = 0, headless: Bool = false
    ) {
        width = size.width
        height = size.height
        self.safeTop = safeTop
        self.safeBottom = safeBottom
        self.safeLeading = safeLeading
        self.safeTrailing = safeTrailing
        fontSize = max(17, UIFontMetrics(forTextStyle: .body).scaledValue(for: BookHand.size).rounded())
        headScale = min(Self.labelMost, UIFontMetrics(forTextStyle: .caption2).scaledValue(for: Self.label)) / Self.label
        self.headless = headless
    }

    /// The labels at the head of the page: Caption 2, Apple's smallest
    /// text, 11 at the default size, and 24 (its size at AX2) at the most.
    static let label: CGFloat = 11
    static let labelMost: CGFloat = 24

    /// The same page with its head lower down: the editor's, when Cancel
    /// and Done have a line of their own above the date. Never headless:
    /// a page being written always says its day at the head, whichever
    /// page the editor was opened from.
    func lowered(by drop: CGFloat) -> BookLayout {
        BookLayout(
            size: CGSize(width: width, height: height), safeTop: safeTop + drop,
            safeBottom: safeBottom, safeLeading: safeLeading, safeTrailing: safeTrailing
        )
    }

    /// Build 103, the landing: this page made as tall as what's on it,
    /// `content` being how far that reaches down from the first line. No
    /// shorter than the empty day's four lines; it may come out taller
    /// than this page, which is then the most that shows, and it scrolls
    /// (`PageFit`). With no height to go by (a page laid out to fill the
    /// sheet), and off the landing, the page is as it was.
    func fitted(to content: CGFloat?) -> BookLayout {
        guard headless, let content else { return self }
        let tall = PageFit.height(for: content, top: contentTop, pitch: pitch) + safeBottom
        return BookLayout(
            size: CGSize(width: width, height: tall), safeTop: safeTop, safeBottom: safeBottom,
            safeLeading: safeLeading, safeTrailing: safeTrailing, headless: true
        )
    }

    /// The page as the Journal tab last drew it.
    @MainActor static var shown: BookLayout?

    /// The page for when a page's number is wanted and the journal hasn't
    /// been on screen yet this launch (the widget's): as the tab last drew
    /// it, or as near as can be told from the screen.
    @MainActor
    static func forScreen() -> BookLayout {
        if let shown { return shown }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        let insets = scene?.keyWindow?.safeAreaInsets ?? .zero
        let screen = Density.canvasBounds().size
        // A tab bar along the foot takes its own height above the home
        // indicator; a dock down the side (the Duo's cover) takes none.
        let foot = insets.right > 0 ? insets.bottom : insets.bottom + 49
        return BookLayout(
            size: CGSize(width: screen.width - insets.right - edge, height: screen.height - foot),
            safeTop: insets.top, safeLeading: insets.left
        )
    }

    var font: UIFont { BookHand.font(fontSize) }
    /// The ruled lines' pitch: the hand's own line.
    var pitch: CGFloat { ceil(font.lineHeight) }
    /// The page's side margin, inside the screen's safe sides. On a wide
    /// screen the column stops at a readable width and the margins take
    /// the rest.
    /// (`WritingPrompt.narrowestLine` counts on the 28, and on `edge`.)
    var margin: CGFloat { max(28, (width - safeLeading - safeTrailing - 520) / 2) }
    /// Where the writing starts and ends, from the page's left edge.
    var left: CGFloat { safeLeading + margin }
    var right: CGFloat { width - safeTrailing - margin }
    var textWidth: CGFloat { right - left }
    var middle: CGFloat { (left + right) / 2 }
    /// The date, small, at the head of the page: where its line's middle
    /// is. The safe area's top is under the navigation bar since the Duo
    /// brief made Letters the system's toolbar (or the status
    /// bar alone, with the toolbar in a rail down the side).
    /// Its lines and the gaps between them grow with the labels.
    var headY: CGFloat { safeTop + (16 * headScale).rounded() }
    /// The labels' size at the head: the date and the tag under it.
    var headLabel: CGFloat { Self.label * headScale }
    /// The hand's size for a writer's name at a shared page's foot.
    var headSize: CGFloat { fontSize - 4 }
    /// How much of the head's width the date may take in the editor, where
    /// Cancel and Done share its line at the default size. A page being
    /// read gives the date the whole width ("Mine" and "Ours" were at the
    /// head's right until they moved to the bar at the top).
    var headWidth: CGFloat { max(90, textWidth - 150) }
    /// Under the date: where a page says it's shared, and the writing view
    /// says where the page will land (build 51).
    var tagY: CGFloat { safeTop + (33 * headScale).rounded() - headDrop }
    /// How far the furniture under the head comes up on a headless page:
    /// the head line's own height, 17 at the default size.
    var headDrop: CGFloat { headless ? (17 * headScale).rounded() : 0 }
    /// Where the first line begins: under the date and that line.
    var contentTop: CGFloat { safeTop + (44 * headScale).rounded() - headDrop }
    /// Where the last line may end: above the page's number (or the inks).
    var contentBottom: CGFloat { height - safeBottom - footBand }
    var rows: Int { max(4, Int((contentBottom - contentTop) / pitch)) }
    var textHeight: CGFloat { CGFloat(rows) * pitch }
    /// How far above the foot of its line a rule is drawn: just under the
    /// letters' feet, where a ruled line sits.
    var ruleRise: CGFloat { max(0, -font.descender - 3) }
    /// The band along the foot that holds the page's number when it's read
    /// and the three inks when it's written, and since build 53 the "+" at
    /// its right (Letters moved to the bar at the top). Nothing
    /// on a page comes down into it, so what's pressed there is never over
    /// a photo or a letter.
    static let foot: CGFloat = 76
    /// That band on this page: the landing's (build 103) holds only the
    /// page's number, and is as short as that needs (`PageFit.foot`).
    var footBand: CGFloat { headless ? PageFit.foot : Self.foot }
    /// The middle of that band.
    var numberY: CGFloat { height - safeBottom - footBand / 2 }
    /// The ribbon down the fore-edge runs between these.
    var trackTop: CGFloat { safeTop + 18 }
    var trackBottom: CGFloat { height - safeBottom - 18 }

    /// A letter is its own sheet laid on the page, a little in from the
    /// page's margins, with its own margins inside.
    static let letterInset: CGFloat = 20
    var letterTextWidth: CGFloat { textWidth - Self.letterInset * 2 }
    var letterRows: Int { max(3, Int((textHeight - Self.letterInset * 2) / pitch)) }
}

/// One page of the book.
struct BookPage: Identifiable {
    enum Kind {
        /// A month's opening page.
        case chapter
        /// A day's page (or one part of a long day's).
        case written(DayPage)
        /// Today's page, still blank.
        case today
        /// A photo you kept.
        case photo(HeldPage)
        /// Where a photo you kept was, before whoever posted it took it back.
        case tombstone(Memory)
        /// A letter written to you, opened.
        case letter(Letter)
        /// How a week was.
        case reflection(Reflection)
        /// Two facing pages of the circle's shared journal (build 51): two
        /// people's pages from the same day. `oddOneOut` is a page left
        /// over when an odd number wrote: it's shown alone, centered.
        case spread(SharedSpread, oddOneOut: Bool)
        /// The shared journal with nothing in it yet.
        case oursEmpty
        /// A page shared with one person (build 52), to you or by you: a
        /// page of its own, never one of a pair.
        case single(SharedPage)
        /// A day's question in one of your circles, revealed (build 85):
        /// the question and everyone's answers, in the hand.
        case question(QuestionDay)
    }

    let id: String
    /// When it's from: what the book is ordered by.
    let date: Date
    let kind: Kind
    /// The words on it, already set in their hand and ink and cut to fit.
    var text: NSAttributedString?
    /// How tall those words stand.
    var textHeight: CGFloat = 0
    /// Which part of a long entry this is, from 0, and of how many.
    var part = 0
    var parts = 1
    /// How much of the page, above the words, its photos take (build 87):
    /// only on a day's first part, and only when its writer put some there.
    var band: CGFloat = 0
    /// Build 103, the landing only: how far what's on the page reaches
    /// down from its first line, which is how tall the landing's card is
    /// (`BookLayout.fitted`). Nil off the landing, where a page is the
    /// sheet's size whatever is on it.
    var natural: CGFloat? = nil
    /// The landing only, a spread whose two pages lie one over the other:
    /// how tall each stands (`SpreadView.fit`).
    var halves: SpreadFit? = nil

    /// Ruled paper: the pages that are written on.
    var lined: Bool {
        switch kind {
        case .written, .today, .reflection, .question: true
        // A spread, and a single, rule their own pages.
        default: false
        }
    }

    /// What's written small at the head of the page: its day; a
    /// reflection's week; nothing on a month's opening page.
    var heading: String? {
        switch kind {
        case .chapter: nil
        case .reflection(let reflection): BookType.weekTitle(reflection)
        case .oursEmpty: nil
        case .question(let day): day.circle.name
        default: BookType.dayTitle(date)
        }
    }

    /// The day's own page: the one that can still be written on by a tap.
    var isToday: Bool {
        switch kind {
        case .today: true
        case .written(let written): written.day == WidgetSnapshot.day(.now)
        default: false
        }
    }

    /// A few words for VoiceOver and the page grid.
    var name: String {
        let day = date.formatted(.dateTime.weekday(.wide).month(.wide).day().year())
        switch kind {
        case .chapter: return date.formatted(.dateTime.month(.wide).year())
        case .written: return parts > 1 ? "\(day), part \(part + 1)" : day
        case .today: return "Today's page, blank"
        case .photo(let held): return "Photo from \(held.friend.displayName), \(day)"
        case .tombstone: return "A memory was here, \(day)"
        case .letter(let letter): return "Letter from \(letter.sender?.displayName ?? "someone")"
        case .reflection: return "Reflection, week ending \(day)"
        case .spread(let spread, _):
            let names = [spread.left.writer.displayName, spread.right?.writer.displayName].compactMap { $0 }
            return "\(day). Shared pages by \(names.joined(separator: " and "))"
        case .oursEmpty: return "The shared journal, with nothing in it yet"
        case .question(let asked): return "\(day). The day's question in \(asked.circle.name)"
        case .single(let single):
            if single.mine { return "\(day). Your page, shared with \(single.to?.displayName ?? "one person")" }
            return "\(day). A page from \(single.writer.displayName), for you"
        }
    }
}

/// The whole book, in order.
struct Book {
    let pages: [BookPage]

    static let empty = Book(pages: [])

    /// Where the tab lands: today's own page, written or blank; with
    /// neither (a server that can't take a page), the last page there is.
    var todayIndex: Int {
        let today = WidgetSnapshot.day(.now)
        for (index, page) in pages.enumerated() {
            switch page.kind {
            case .today: return index
            case .written(let written) where written.day == today && page.part == 0: return index
            default: continue
            }
        }
        return max(0, pages.count - 1)
    }

    /// A day's written page, if it has one.
    func index(day: String) -> Int? {
        if day == WidgetSnapshot.day(.now) { return todayIndex }
        return pages.firstIndex { page in
            if case .written(let written) = page.kind { return written.day == day && page.part == 0 }
            return false
        }
    }

    func index(id: String) -> Int? { pages.firstIndex { $0.id == id } }

    /// The first page from a day, whatever is on it (build 90: a day
    /// tapped in the month's calendar): a day's page, a spread, a keep, a
    /// letter, a question. Never a month's opening page. Today, in your own
    /// book, is today's page, written or blank.
    func index(onDay day: String) -> Int? {
        if let written = index(day: day), pages.indices.contains(written) {
            switch pages[written].kind {
            case .written, .today: return written
            default: break
            }
        }
        return pages.firstIndex { page in
            switch page.kind {
            case .chapter, .oursEmpty: return false
            default: return page.part == 0 && LocalDay.text(of: page.date) == day
            }
        }
    }

    /// Every day this book has a page on (build 90): the days of the
    /// calendar that open somewhere.
    var days: Set<String> {
        Set(pages.compactMap { page in
            switch page.kind {
            case .chapter, .oursEmpty: return nil
            default: return LocalDay.text(of: page.date)
            }
        })
    }

    /// A page of the shared journal by the id of what's written on it: the
    /// spread it faces on, or the page of its own for one person.
    func index(sharedPage id: String) -> Int? {
        pages.firstIndex { page in
            switch page.kind {
            case .spread(let spread, _): spread.left.id == id || spread.right?.id == id
            case .single(let single): single.id == id
            default: false
            }
        }
    }

    /// In the shared journal, the spread your own page of today is on.
    var ownIndex: Int? {
        let today = WidgetSnapshot.day(.now)
        return pages.lastIndex { page in
            switch page.kind {
            case .spread(let spread, _):
                return [spread.left, spread.right].contains { $0?.mine == true && $0?.day == today }
            case .single(let single):
                return single.mine && single.day == today
            default:
                return false
            }
        }
    }
}

// MARK: - Breaking words across pages

/// Lays words out the way a page will draw them (TextKit, a fixed line) and
/// cuts them where one page ends and the next begins.
enum Paginator {
    struct Piece {
        let text: NSAttributedString
        let height: CGFloat
    }

    /// `first`, when given, is how tall the first page's words may stand:
    /// shorter than the rest when photos sit above them (build 87).
    static func split(_ text: NSAttributedString, width: CGFloat, height: CGFloat, first: CGFloat? = nil) -> [Piece] {
        guard text.length > 0, width > 10, height > 10 else { return [] }
        let storage = NSTextStorage(attributedString: text)
        let manager = NSLayoutManager()
        manager.usesFontLeading = false
        storage.addLayoutManager(manager)
        var pieces: [Piece] = []
        var laid = 0
        let total = manager.numberOfGlyphs
        // A day of fifty thousand characters is a few dozen pages; this
        // stops a page too small for any line from going round forever.
        while laid < total, pieces.count < 600 {
            let tall = pieces.isEmpty ? max(first ?? height, 10) : height
            let container = NSTextContainer(size: CGSize(width: width, height: tall))
            container.lineFragmentPadding = 0
            manager.addTextContainer(container)
            let glyphs = manager.glyphRange(for: container)
            guard glyphs.length > 0 else { break }
            let range = manager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
            let used = manager.usedRect(for: container).height
            // A photo too tall for what's left of the page would go over
            // whole and leave a gap; it's made smaller to fit, if it can
            // be (build 91), and the page laid again.
            let next = NSMaxRange(range)
            if next < storage.length, (storage.string as NSString).character(at: next) == 0xFFFC,
               let print = storage.attribute(.attachment, at: next, effectiveRange: nil) as? PagePrint,
               let smaller = print.fitting(tall - used) {
                let one = NSRange(location: next, length: 1)
                storage.beginEditing()
                storage.addAttribute(.attachment, value: smaller, range: one)
                storage.addAttribute(.paragraphStyle, value: PageMarks.lineStyle(smaller.line.height), range: one)
                storage.endEditing()
                manager.removeTextContainer(at: manager.textContainers.count - 1)
                continue
            }
            pieces.append(Piece(text: trimmed(storage.attributedSubstring(from: range), leading: !pieces.isEmpty), height: ceil(used)))
            laid = NSMaxRange(glyphs)
        }
        return pieces.filter { $0.text.length > 0 }
    }

    /// How tall some words stand, laid out the way a page draws them.
    static func height(_ text: NSAttributedString, width: CGFloat) -> CGFloat {
        guard text.length > 0, width > 10 else { return 0 }
        let storage = NSTextStorage(attributedString: text)
        let manager = NSLayoutManager()
        manager.usesFontLeading = false
        storage.addLayoutManager(manager)
        let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        manager.addTextContainer(container)
        manager.ensureLayout(for: container)
        return ceil(manager.usedRect(for: container).height)
    }

    /// A page that begins where a paragraph ended would open on a blank
    /// line; it opens on its first words instead. Trailing blank lines go
    /// from every page.
    private static func trimmed(_ piece: NSAttributedString, leading: Bool) -> NSAttributedString {
        let string = piece.string as NSString
        var start = 0
        var end = string.length
        let blank = CharacterSet.whitespacesAndNewlines
        if leading {
            while start < end, let scalar = UnicodeScalar(string.character(at: start)), blank.contains(scalar) { start += 1 }
        }
        while end > start, let scalar = UnicodeScalar(string.character(at: end - 1)), blank.contains(scalar) { end -= 1 }
        return piece.attributedSubstring(from: NSRange(location: start, length: end - start))
    }
}

// MARK: - Setting words in their hand

enum BookType {
    /// Ink on a letter's own paper, whatever the room: ink, by day.
    static let letterInk = Tokens.ink.resolved(dark: false)

    static func paragraph(_ pitch: CGFloat, alignment: NSTextAlignment = .natural) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.minimumLineHeight = pitch
        style.maximumLineHeight = pitch
        style.alignment = alignment
        return style
    }

    /// What every line of a page's writing carries: the hand, the ink, and
    /// a line exactly as tall as the rules are apart.
    static func writing(_ layout: BookLayout, ink: UIColor, bold: Bool = false, size: CGFloat? = nil) -> [NSAttributedString.Key: Any] {
        [
            .font: BookHand.font(size ?? layout.fontSize, bold: bold),
            .foregroundColor: ink,
            .paragraphStyle: paragraph(layout.pitch),
        ]
    }

    /// Something printed on the page, not written: small, even capitals.
    static func printed(_ layout: BookLayout, color: UIColor, alignment: NSTextAlignment = .natural) -> [NSAttributedString.Key: Any] {
        [
            .font: UIFont.systemFont(ofSize: 11, weight: .semibold),
            .foregroundColor: color,
            .kern: 1.2,
            .paragraphStyle: paragraph(layout.pitch, alignment: alignment),
        ]
    }

    static func dayTitle(_ date: Date) -> String {
        let thisYear = Calendar.current.isDate(date, equalTo: .now, toGranularity: .year)
        return thisYear
            ? date.formatted(.dateTime.weekday(.wide).month(.wide).day())
            : date.formatted(.dateTime.weekday(.wide).month(.wide).day().year())
    }

    /// "Week of November 9": a reflection's heading, where a day's page
    /// has its date.
    static func weekTitle(_ reflection: Reflection) -> String {
        let monday = WeekRange.day(reflection.weekStart)
        return "Week of " + (monday?.formatted(.dateTime.month(.wide).day()) ?? reflection.weekStart)
    }

    /// A day's page: the day, each stretch in the ink it was written in
    /// (build 50; a page was one ink before), with its marks and its
    /// photos where they were put (build 91). Its date is at the head of
    /// the page, small, not in the writing (build 46).
    static func written(_ page: DayPage, layout: BookLayout, url: (PagePhoto) -> URL?) -> NSAttributedString {
        PageText.build(
            page.laid, photos: placed(page.photos), fontSize: layout.fontSize, pitch: layout.pitch,
            width: layout.textWidth, most: layout.textHeight, url: url, includeUnplaced: false, seed: page.day
        )
    }

    /// Someone's page in the shared journal, each stretch in the ink they
    /// wrote it in: you see their blue, they see your red.
    static func shared(
        _ page: SharedPage, layout: BookLayout, width: CGFloat, most: CGFloat, url: (PagePhoto) -> URL?
    ) -> NSAttributedString {
        PageText.build(
            page.laid, photos: placed(page.photos), fontSize: layout.fontSize, pitch: layout.pitch,
            width: width, most: most, url: url, includeUnplaced: false, seed: page.day
        )
    }

    /// The photos that sit in a page's words. One from before build 91
    /// has no place there and is drawn over the words, in the band.
    static func placed(_ photos: [PagePhoto]?) -> [PagePhoto] { (photos ?? []).filter { $0.at != nil } }
    static func loose(_ photos: [PagePhoto]?) -> [PagePhoto] { (photos ?? []).filter { $0.at == nil } }

    /// A week's reflection: the words. Its week is at the head of the page.
    static func reflection(_ reflection: Reflection, layout: BookLayout) -> NSAttributedString {
        NSAttributedString(string: reflection.body, attributes: writing(layout, ink: Ink.black.pageUI))
    }

    /// A day's question and what each person said: the question in bold,
    /// then each answer under the name of who wrote it. The circle's name
    /// is at the head of the page.
    static func question(_ day: QuestionDay, layout: BookLayout) -> NSAttributedString {
        let text = NSMutableAttributedString(
            string: day.question.text + "\n",
            attributes: writing(layout, ink: Ink.black.pageUI, bold: true)
        )
        for answer in day.answers {
            text.append(NSAttributedString(
                string: "\n" + answer.author.displayName.uppercased() + "\n",
                attributes: printed(layout, color: PagePaper.secondaryUI)
            ))
            text.append(NSAttributedString(string: answer.body + "\n", attributes: writing(layout, ink: Ink.black.pageUI)))
        }
        if day.isPending {
            // Answered, and the day hasn't opened: yours alone, until it does.
            text.append(NSAttributedString(
                string: "\nOPENS WHEN EVERYONE HAS ANSWERED, OR WHEN THE DAY IS OVER\n",
                attributes: printed(layout, color: PagePaper.secondaryUI)
            ))
        }
        return text
    }

    /// A letter, as it was written: who it's from at its head, the words,
    /// and the name signed at the foot with the day it was written.
    static func letter(_ letter: Letter, layout: BookLayout) -> NSAttributedString {
        let sender = letter.sender?.displayName ?? "someone"
        let text = NSMutableAttributedString(
            string: "From \(sender)\n\n",
            attributes: writing(layout, ink: letterInk, bold: true, size: layout.fontSize + 1)
        )
        text.append(NSAttributedString(string: letter.body ?? "", attributes: writing(layout, ink: letterInk)))
        var signed = writing(layout, ink: letterInk, bold: true)
        signed[.paragraphStyle] = paragraph(layout.pitch, alignment: .right)
        text.append(NSAttributedString(string: "\n\n— \(sender)", attributes: signed))
        if let written = letter.createdAt {
            text.append(NSAttributedString(
                string: "\nWRITTEN " + written.formatted(date: .long, time: .omitted).uppercased(),
                attributes: printed(layout, color: letterInk.withAlphaComponent(0.6), alignment: .right)
            ))
        }
        return text
    }
}

// MARK: - Putting the book together

@MainActor
enum BookBuilder {
    private static var last: (key: Int, book: Book)?

    /// The book as it stands: every page, oldest first, a chapter page
    /// before each month's first. Built again only when something in it, or
    /// the page's size, has changed.
    static func book(_ state: AppState, layout: BookLayout, now: Date = .now) -> Book {
        let today = WidgetSnapshot.day(now)
        var hasher = Hasher()
        hasher.combine(layout)
        hasher.combine(today)
        hasher.combine(state.journalWritable)
        hasher.combine(state.journalPages)
        hasher.combine(state.threads)
        hasher.combine(state.lettersReceived.opened)
        hasher.combine(state.reflections)
        let key = hasher.finalize()
        if let last, last.key == key { return last.book }
        let made = build(state, layout: layout, now: now, today: today)
        last = (key, made)
        return made
    }

    private static var lastShared: (key: Int, book: Book)?

    /// Signed out: nothing laid out from one account is kept for the next.
    static func forget() {
        last = nil
        lastShared = nil
    }

    /// The circle's shared journal as a book (build 51): a page for each
    /// spread, oldest first, so the newest is the last and turning back
    /// goes back. With nothing in it, one page that says so.
    ///
    /// Since build 87 the circle's question days are here too, not in your
    /// own book: a day's question is made of the circle's answers. Each
    /// closes its day, after the pages shared that day; one you've
    /// answered that hasn't opened shows only your answer.
    static func shared(_ state: AppState, layout: BookLayout) -> Book {
        let circleId = state.circle?.id
        let questions = Shelf.questions(state.questionDays, in: circleId)
        // Today's page in this book, still blank (build 88): the landing
        // opens every book at today, the circle's as well as your own.
        let today = WidgetSnapshot.day(.now)
        let blankToday = circleId != nil && state.journalWritable
            && Shelf.page(on: today, in: circleId, of: state.journalPages) == nil
        var hasher = Hasher()
        hasher.combine(layout)
        hasher.combine(circleId)
        hasher.combine(state.sharedDays)
        hasher.combine(questions)
        hasher.combine(today)
        hasher.combine(blankToday)
        let key = hasher.finalize()
        if let lastShared, lastShared.key == key { return lastShared.book }
        var asked: [Date: [QuestionDay]] = [:]
        for day in questions {
            guard let date = LocalDay.date(day.question.day) else { continue }
            asked[Calendar.current.startOfDay(for: date), default: []].append(day)
        }
        // Build 103: on the landing a page is as tall as what's on it, so
        // each says how tall that is (`natural`), and a long day is one
        // page that scrolls, not several to turn through.
        let landing = layout.headless
        let api = state.api
        let url: (PagePhoto) -> URL? = { api.absoluteURL($0.url) }
        var days: [Date: [BookPage]] = [:]
        for day in state.sharedDays {
            guard let date = WeekRange.day(day.day) else { continue }
            var pages: [BookPage] = []
            for spread in day.spreads {
                // One page with nobody facing it: the odd one out when
                // others wrote that day too; the day's only writer otherwise.
                let odd = spread.right == nil && day.spreads.count > 1
                var page = BookPage(
                    id: "s-\(spread.left.id)", date: date, kind: .spread(spread, oddOneOut: odd)
                )
                if landing {
                    let fit = SpreadView.fit(spread, oddOneOut: odd, day: date, layout: layout, url: url)
                    page.natural = fit.natural
                    page.halves = fit.halves
                }
                pages.append(page)
            }
            // Then the day's pages for one person, each a page of its own.
            for single in day.singles {
                var page = BookPage(id: "o-\(single.id)", date: date, kind: .single(single))
                if landing { page.natural = SpreadView.fit(single: single, layout: layout, url: url) }
                pages.append(page)
            }
            days[Calendar.current.startOfDay(for: date), default: []] += pages
        }
        for (date, questionDays) in asked {
            for day in questionDays {
                let pieces = Paginator.split(
                    BookType.question(day, layout: layout), width: layout.textWidth,
                    height: landing ? .greatestFiniteMagnitude : layout.textHeight
                )
                days[date, default: []] += pieces.enumerated().map { part, piece in
                    BookPage(
                        id: "q-\(day.id)-\(part)", date: date, kind: .question(day),
                        text: piece.text, textHeight: piece.height, part: part, parts: pieces.count,
                        natural: landing ? piece.height : nil
                    )
                }
            }
        }
        var pages = days.keys.sorted().flatMap { days[$0] ?? [] }
        if blankToday {
            pages.append(BookPage(
                id: "today", date: Calendar.current.startOfDay(for: .now), kind: .today, natural: landing ? 0 : nil
            ))
        }
        if pages.isEmpty {
            var empty = BookPage(id: "ours-empty", date: Calendar.current.startOfDay(for: .now), kind: .oursEmpty)
            if landing {
                let fit = SpreadView.fit(nil, oddOneOut: false, day: .now, layout: layout, url: url)
                empty.natural = fit.natural
                empty.halves = fit.halves
            }
            pages = [empty]
        }
        let made = Book(pages: pages)
        lastShared = (key, made)
        return made
    }

    private struct Leaf {
        let day: Date
        /// Within a day: what was kept, then what arrived, then how the
        /// week was, and last what was written about it. The day's own
        /// page closes the day, so today's is always the last page of the
        /// book and everything else is behind it (build 46; it opened the
        /// day in build 45, when the book was read from the front).
        let order: Int
        let moment: Date
        let pages: [BookPage]
    }

    private static func build(_ state: AppState, layout: BookLayout, now: Date, today: String) -> Book {
        let calendar = Calendar.current
        var leaves: [Leaf] = []
        // Build 103: on the landing a page is as tall as what's on it
        // (`BookPage.natural`, `BookLayout.fitted`).
        let landing = layout.headless

        // Only the pages kept to yourself (build 87): a shared page is in
        // the circle's book, not this one.
        for page in Shelf.mine(state.journalPages) {
            guard let date = WeekRange.day(page.day) else { continue }
            // Photos from before build 91 sit at the head of its first page,
            // and the words begin below them; since 91 a photo sits in the
            // words where it was put.
            let band = BookType.loose(page.photos).isEmpty ? 0 : PagePlacement.band(
                width: layout.textWidth, area: layout.textHeight, pitch: layout.pitch
            )
            let api = state.api
            // On the landing (build 103) a day is one page, as tall as
            // its words, which scrolls once it's taller than the room.
            let pieces = Paginator.split(
                BookType.written(page, layout: layout, url: { api.absoluteURL($0.url) }),
                width: layout.textWidth, height: landing ? .greatestFiniteMagnitude : layout.textHeight,
                first: band > 0 && !landing ? layout.textHeight - band : nil
            )
            let pages = pieces.enumerated().map { part, piece in
                BookPage(
                    id: "w-\(page.id)-\(part)", date: date, kind: .written(page),
                    text: piece.text, textHeight: piece.height, part: part, parts: pieces.count,
                    band: part == 0 ? band : 0,
                    natural: landing ? (part == 0 ? band : 0) + piece.height : nil
                )
            }
            leaves.append(Leaf(day: date, order: 8, moment: date, pages: pages))
        }

        for thread in state.threads {
            for memory in thread.memories {
                let moment = memory.takenAt ?? memory.anchoredAt ?? memory.date.flatMap(WeekRange.day) ?? .distantPast
                let kind: BookPage.Kind = memory.isTombstone || memory.urls == nil
                    ? .tombstone(memory)
                    : .photo(HeldPage(memory: memory, friend: thread.friend))
                var page = BookPage(id: "p-\(memory.id)", date: moment, kind: kind)
                if landing {
                    switch kind {
                    case .photo(let held): page.natural = stands(held, state: state, layout: layout)
                    // The dashed print where it was, and the room over it.
                    default: page.natural = 28 + (layout.textWidth * 0.62) / PhotoShape.aspect + 6
                    }
                }
                leaves.append(Leaf(day: calendar.startOfDay(for: moment), order: 1, moment: moment, pages: [page]))
            }
        }

        for letter in state.lettersReceived.opened where letter.body != nil {
            let moment = letter.openedAt ?? letter.deliveryDay ?? letter.createdAt ?? now
            let pieces = Paginator.split(
                BookType.letter(letter, layout: layout),
                width: layout.letterTextWidth, height: CGFloat(layout.letterRows) * layout.pitch
            )
            let pages = pieces.enumerated().map { part, piece in
                BookPage(
                    id: "l-\(letter.id)-\(part)", date: moment, kind: .letter(letter),
                    text: piece.text, textHeight: piece.height, part: part, parts: pieces.count,
                    // The letter's own sheet, its margins, and its lean.
                    natural: landing ? min(10 + piece.height + BookLayout.letterInset * 2 + 6, layout.textHeight) : nil
                )
            }
            leaves.append(Leaf(day: calendar.startOfDay(for: moment), order: 2, moment: moment, pages: pages))
        }

        for reflection in state.reflections {
            guard let weekEnd = WeekRange.day(reflection.weekEnd) else { continue }
            // At the end of its week; or, written before the week was out,
            // on the day it was written, not ahead of today.
            let sunday = min(weekEnd, calendar.startOfDay(for: reflection.createdAt))
            let pieces = Paginator.split(
                BookType.reflection(reflection, layout: layout), width: layout.textWidth,
                height: landing ? .greatestFiniteMagnitude : layout.textHeight
            )
            // The week's photos, small, under the last of the words.
            let thumbs = reflection.photos.isEmpty ? 0 : layout.pitch + 64
            let pages = pieces.enumerated().map { part, piece in
                BookPage(
                    id: "r-\(reflection.id)-\(part)", date: sunday, kind: .reflection(reflection),
                    text: piece.text, textHeight: piece.height, part: part, parts: pieces.count,
                    natural: landing ? piece.height + thumbs : nil
                )
            }
            leaves.append(Leaf(day: sunday, order: 3, moment: reflection.createdAt, pages: pages))
        }

        // (The circle's question days were here, order 4, until build 87:
        // they're in the circle's book now, `shared`.)

        // (The month's answer sheet was here, at the end of each month's
        // chapter, until build 72, then the Journal tab's own screen; since
        // build 90 each book's month is a calendar, `MonthCalendarScreen`,
        // and the five bubbles are today's row there.)
        let todayStart = calendar.startOfDay(for: now)
        leaves.sort { ($0.day, $0.order, $0.moment) < ($1.day, $1.order, $1.moment) }

        // Today's page is in the book, written or waiting. A page shared
        // today is the circle's book's, and leaves this one's day free
        // (build 87: one page a day in each book).
        if state.journalWritable, !Shelf.mine(state.journalPages).contains(where: { $0.day == today }) {
            let blank = BookPage(id: "today", date: todayStart, kind: .today, natural: landing ? 0 : nil)
            // After everything else: the book ends on the page being lived.
            leaves.append(Leaf(day: max(todayStart, leaves.last?.day ?? todayStart), order: 9, moment: now, pages: [blank]))
        }
        leaves.sort { ($0.day, $0.order, $0.moment) < ($1.day, $1.order, $1.moment) }

        var pages: [BookPage] = []
        var chapter: DateComponents?
        for leaf in leaves where !leaf.pages.isEmpty {
            let month = calendar.dateComponents([.year, .month], from: leaf.day)
            if month != chapter {
                chapter = month
                let first = calendar.date(from: month) ?? leaf.day
                pages.append(BookPage(
                    id: String(format: "c-%04d-%02d", month.year ?? 0, month.month ?? 0), date: first, kind: .chapter,
                    // The month and its year, with room about them.
                    natural: landing ? max(6 * layout.pitch, 160) : nil
                ))
            }
            pages.append(contentsOf: leaf.pages)
        }
        return Book(pages: pages)
    }

    /// "From Ines · Collins · Climbing Club": whose a kept photo was,
    /// where, and the circle once there's more than one to tell apart.
    static func photoLine(_ held: HeldPage, state: AppState) -> String {
        let mine = state.myId != nil && held.friend.id == state.myId
        var parts = [mine ? "Yours" : "From \(held.friend.displayName)"]
        if let place = held.memory.location, !place.isEmpty { parts.append(place) }
        if state.circles.count > 1, let circle = held.memory.circleName { parts.append(circle) }
        return parts.joined(separator: " · ")
    }

    /// Where a kept photo's print is cut on its page: the lone print's
    /// width, and the several photos' page's. `room` is the height the
    /// print is cut to; it gives up height to the words under it.
    static func print(room: CGFloat, layout: BookLayout) -> (width: CGFloat, page: CGFloat) {
        (
            min(layout.textWidth * 0.84, (room * 0.6) * PhotoShape.aspect),
            min(layout.textWidth * 0.94, room * 0.6 * Placement.pageAspect)
        )
    }

    /// Build 103, the landing: how far a kept photo's page reaches down,
    /// the print and what's written under it (`BookPageView.photo`, whose
    /// arithmetic this follows).
    private static func stands(_ held: HeldPage, state: AppState, layout: BookLayout) -> CGFloat {
        let memory = held.memory
        let cut = print(room: layout.textHeight, layout: layout)
        let picture = memory.pictures.count > 1 ? cut.page / Placement.pageAspect : cut.width / PhotoShape.aspect
        func lines(_ words: String, _ font: UIFont, most: Int) -> CGFloat {
            let box = (words as NSString).boundingRect(
                with: CGSize(width: max(cut.width, 40), height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil
            )
            return min(ceil(box.height), ceil(font.lineHeight) * CGFloat(most))
        }
        var words = lines(photoLine(held, state: state), .preferredFont(forTextStyle: .footnote), most: 2)
        if let caption = memory.caption, !caption.isEmpty {
            words += lines(caption, layout.font, most: 3) + 4
        }
        if let journal = memory.journal, !journal.isEmpty {
            words += lines(journal, BookHand.font(layout.fontSize - 2), most: 5) + 4 + 6
        }
        // Its top margin, the print, the gap, the words, and a little for
        // the print's lean.
        return 14 + picture + 14 + words + 8
    }
}
