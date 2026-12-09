import SwiftUI

// The Journal at rest (build 99, the brief of 2026-12-02, "Rebuild the
// Journal landing as one page and three gestures"; boards R1, R2 and R3).
// At rest the tab is a page and nothing else: the day written at its top in
// the hand, a sliver of the next book's paper at the right edge, and no tab
// bar. Three gestures, each with a visible twin, and each a VoiceOver action
// on the page:
//   across: the other books, each its own paper stock (the twin is the
//           book's name in the cover detail);
//   down:   the page pulled back into the month, the same surface moving
//           (the twin is a tap on the date);
//   up:     the sheet of what happened while you were away, bringing the tab
//           bar (the twin is the chevron over the day, there only when
//           something is new, and the grabber under the page).
// Nothing cross-fades. Everything moves on one spring.

/// The day in words, as the hand writes it at the top of the page:
/// "Wednesday", and under it "the second of December".
enum DayInWords {
    private static let ordinals = [
        "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth",
        "eleventh", "twelfth", "thirteenth", "fourteenth", "fifteenth", "sixteenth", "seventeenth",
        "eighteenth", "nineteenth", "twentieth", "twenty-first", "twenty-second", "twenty-third",
        "twenty-fourth", "twenty-fifth", "twenty-sixth", "twenty-seventh", "twenty-eighth",
        "twenty-ninth", "thirtieth", "thirty-first",
    ]

    static func weekday(_ date: Date, calendar: Calendar = .current) -> String {
        let symbols = calendar.weekdaySymbols
        return symbols[(calendar.component(.weekday, from: date) - 1) % symbols.count]
    }

    static func date(_ date: Date, calendar: Calendar = .current) -> String {
        let day = calendar.component(.day, from: date)
        let month = calendar.monthSymbols[calendar.component(.month, from: date) - 1]
        return "the \(ordinals[max(0, min(day - 1, ordinals.count - 1))]) of \(month)"
    }
}

/// The day at the top of the page, in the hand: the weekday in ink, the
/// date in words beneath it in the muted ink.
struct HandDay: View {
    let date: Date

    static let weekdaySize: CGFloat = 34
    static let dateSize: CGFloat = 20
    /// Where it's written on the page.
    static let top: CGFloat = 18
    /// How far past the written day a tap still means the date.
    static let reach: CGFloat = 14

    static var height: CGFloat {
        (BookHand.font(weekdaySize, bold: true).lineHeight + BookHand.font(dateSize).lineHeight).rounded(.up)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(DayInWords.weekday(date))
                .font(Font(BookHand.font(Self.weekdaySize, bold: true)))
                .foregroundStyle(Ink.black.pageColor)
            Text(DayInWords.date(date))
                .font(Font(BookHand.font(Self.dateSize)))
                .foregroundStyle(PagePaper.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Where everything at rest lies, from the screen and its safe edges with
/// the tab bar hidden. Pure, so it's tested.
struct RestGeometry: Equatable {
    /// The whole screen, safe edges included.
    let screen: CGSize
    /// The safe edges with the tab bar hidden.
    let insets: EdgeInsets

    static let side: CGFloat = 24
    static let gutter: CGFloat = 50
    static let widest: CGFloat = 560
    static let above: CGFloat = 34
    static let below: CGFloat = 62
    /// How much of the next book shows at the right edge.
    static let sliver: CGFloat = 10

    /// The page and its stack, as an object on the desk.
    var block: CGRect {
        let avail = screen.width - insets.leading - insets.trailing
        let width = max(120, min(avail - Self.gutter, Self.widest))
        let x = avail - Self.gutter > Self.widest
            ? insets.leading + (avail - width) / 2
            : insets.leading + Self.side
        let top = insets.top + Self.above
        let bottom = screen.height - (insets.bottom + Self.below)
        return CGRect(x: x, y: top, width: width, height: max(160, bottom - top))
    }

    /// The page itself: the block, but for the stack's reach.
    var page: CGSize {
        CGSize(width: block.width - PagePaper.reach.width, height: block.height - PagePaper.reach.height)
    }

    /// The page laid out with the day written over its writing.
    var layout: BookLayout {
        let probe = BookLayout(size: page, safeTop: 0)
        let wanted = HandDay.top + HandDay.height + 16
        return BookLayout(size: page, safeTop: max(0, wanted - 44 * probe.headScale))
    }

    /// The next book's left edge, at rest: a sliver in from the right,
    /// or, where the page is narrower than the screen (the Duo open, an
    /// iPad), a sliver just past the page's own edge, not across the desk.
    var sliverX: CGFloat {
        min(screen.width - insets.trailing - Self.sliver, block.maxX + 16)
    }
    /// Where the books stop showing: the sliver's far edge.
    var booksEnd: CGFloat { sliverX + Self.sliver }
    /// How far a book moves to come on or go off.
    var travel: CGFloat { sliverX - block.minX }
    /// The book before, at rest: off the left edge.
    var previousX: CGFloat { min(block.minX - travel, -block.width - 8) }
    /// The chevron over the day, and the grabber under the page.
    var chevronY: CGFloat { block.minY - 17 }
    var grabberY: CGFloat { block.maxY + 31 }
    /// The tab bar stands down the side, in the safe column there, as on
    /// the Duo's cover, rather than along the foot.
    var barOnSide: Bool { insets.trailing >= 44 }
}

/// A book on the landing's shelf, as the landing needs it.
struct RestBook: Identifiable {
    let id: String
    let name: String
    let stock: Tokens.Stock
}

/// The page pulled back into the month (board R3): one surface, moving. At
/// 0 the page fills the block; at 1 it has shrunk into today's square and
/// the month, which had been the page's own square blown up to fill it, is
/// at its size. The paper under both stays put.
struct ZoomStage<Page: View, Month: View>: View, Animatable {
    var progress: CGFloat
    let size: CGSize
    /// Today's square, in the page's points.
    let cell: CGRect
    /// The month is being pulled back: it keeps its touch until let go.
    var monthHeld = false
    let page: Page
    let month: Month

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let p = min(max(progress, 0), 1)
        let whole = CGRect(origin: .zero, size: size)
        let frame = Self.lerp(whole, cell, p)
        let s = frame.width / max(cell.width, 1)
        let k = frame.width / max(size.width, 1)
        let clip = frame.height / max(k, 0.0001)
        ZStack(alignment: .topLeading) {
            PaperSheet(size: size, lifted: true)
            month
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .scaleEffect(s, anchor: .topLeading)
                .offset(x: frame.minX - s * cell.minX, y: frame.minY - s * cell.minY)
                .opacity(p > 0 ? 1 : 0)
                .allowsHitTesting(p >= 1 || monthHeld)
                .accessibilityHidden(p < 1)
            page
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .frame(width: size.width, height: min(size.height, clip), alignment: .top)
                .clipShape(RoundedRectangle(cornerRadius: p > 0 ? 6 / max(k, 0.2) : 0, style: .continuous))
                .scaleEffect(k, anchor: .topLeading)
                .offset(x: frame.minX, y: frame.minY)
                // Settling into the square: the page goes as it lands.
                .opacity(p > 0.86 ? max(0, (1 - p) / 0.14) : 1)
                .allowsHitTesting(p <= 0)
                .accessibilityHidden(p > 0)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipShape(PagePaper.shape)
    }

    static func lerp(_ a: CGRect, _ b: CGRect, _ t: CGFloat) -> CGRect {
        CGRect(
            x: a.minX + (b.minX - a.minX) * t, y: a.minY + (b.minY - a.minY) * t,
            width: a.width + (b.width - a.width) * t, height: a.height + (b.height - a.height) * t
        )
    }
}

/// The sheet of what happened while you were away (board R2): glass from
/// the foot, the grabber, the rows, and under them the tab bar's room.
struct AwaySheet: View {
    let rows: [LandingRow]
    let width: CGFloat
    let barRoom: CGFloat
    /// The safe column at the trailing side, which the rows keep out of.
    var trailing: CGFloat = 0
    /// The most the rows may take; past it they scroll.
    let rowsRoom: CGFloat
    /// The rows' own height, as laid out (they wrap at the largest sizes).
    @Binding var rowsHeight: CGFloat
    /// Raised: VoiceOver is taken to the grabber, the sheet's first element.
    let focusAsked: Bool
    let tap: (LandingRow) -> Void
    let close: () -> Void
    @AccessibilityFocusState private var grabberFocused: Bool

    static let top: CGFloat = 26
    static let corner: CGFloat = 26

    /// A first guess at the rows' height, until they've been laid out.
    static func guess(rows: Int) -> CGFloat {
        CGFloat(rows) * LandingStrip.rowHeight()
    }

    static func height(rows: Int, rowsHeight: CGFloat, rowsRoom: CGFloat, barRoom: CGFloat) -> CGFloat {
        top + (rows > 0 ? min(rowsHeight, rowsRoom) + 12 : 0) + barRoom
    }

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(TextTone.label.opacity(0.35))
                .frame(width: 38, height: 4)
                .frame(width: 88, height: Self.top)
                .contentShape(Rectangle())
                .onTapGesture(perform: close)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(RestWords.closeSheet)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { close() }
                .accessibilityFocused($grabberFocused)
            if !rows.isEmpty {
                ScrollView {
                    LandingStrip(rows: rows, tap: tap)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rowsHeight = $0 }
                }
                .scrollDisabled(rowsHeight <= rowsRoom)
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(rowsHeight, rowsRoom))
                // No wider than the page, on a wide screen.
                .frame(maxWidth: RestGeometry.widest)
                .frame(maxWidth: .infinity)
                .padding(.leading, 16)
                .padding(.trailing, 16 + trailing)
                .padding(.bottom, 12)
            }
            Color.clear.frame(height: barRoom)
                .accessibilityHidden(true)
        }
        .frame(width: width, alignment: .top)
        .glass(in: UnevenRoundedRectangle(topLeadingRadius: Self.corner, topTrailingRadius: Self.corner, style: .continuous))
        .onChange(of: focusAsked) { _, asked in if asked { grabberFocused = true } }
    }
}

/// The Journal at rest: the page, the books beside it, the month it pulls
/// back into and the sheet under it.
struct JournalRest<Page: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let geometry: RestGeometry
    let books: [RestBook]
    let at: Int
    /// Today's page of the book chosen, laid out at `geometry.layout`.
    let page: Page
    let month: MonthChoice
    @Binding var monthDate: Date
    let rows: [LandingRow]
    /// How tall the tab bar is, under the sheet's rows.
    let barRoom: CGFloat
    /// The sheet, 0 (down) to 1 (up).
    @Binding var sheet: CGFloat
    /// The month, 0 (the page) to 1 (the month).
    @Binding var zoom: CGFloat
    let floor: Color
    /// A book along, by one either way; the new book's page is on when it
    /// returns.
    let switchBook: (Int) async -> Void
    let openDay: (String) -> Void
    let openCover: () -> Void
    let tapRow: (LandingRow) -> Void

    @State private var dx: CGFloat = 0
    @State private var axis: Axis?
    @State private var toward: Toward?
    @State private var baseZoom: CGFloat = 0
    @State private var baseSheet: CGFloat = 0
    @State private var switching = false
    /// The month being pulled back up to the page by its own drag.
    @State private var monthPulled = false
    @AppStorage("stanley.landingHints") private var hintsShown = false
    @State private var hinting = false
    @AccessibilityFocusState private var dayFocused: Bool
    /// VoiceOver asked to the sheet's grabber, or the month's name.
    @State private var sheetFocus = false
    @State private var monthFocus = false
    /// The rows' height as laid out, for the sheet's.
    @State private var rowsHeight: CGFloat = 0
    /// Set while a drag is under way; it goes back by itself when the
    /// touch ends, or when the system takes it (when `onEnded` isn't called).
    @GestureState private var dragging = false

    private enum Toward { case month, sheet }

    private var spring: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.82)
    }

    private var book: RestBook? { books.indices.contains(at) ? books[at] : nil }
    private var many: Bool { books.count > 1 }
    /// The rows take at most about half the screen; past that they scroll.
    private var rowsRoom: CGFloat { max(LandingStrip.rowHeight() * 2, geometry.screen.height * 0.5) }
    private var sheetHeight: CGFloat {
        let laid = rowsHeight > 0 ? rowsHeight : AwaySheet.guess(rows: rows.count)
        return AwaySheet.height(rows: rows.count, rowsHeight: laid, rowsRoom: rowsRoom, barRoom: barRoom)
    }
    private var zoomTravel: CGFloat { max(160, geometry.page.height * 0.5) }
    private var stock: Tokens.Stock { Tokens.stock(at: at, of: max(books.count, 1)) }

    var body: some View {
        let g = geometry
        let block = g.block
        ZStack(alignment: .topLeading) {
            floor
                .frame(width: g.screen.width, height: g.screen.height)
                .accessibilityHidden(true)
            ZStack(alignment: .topLeading) {
                if many {
                    neighbour(by: -1)
                        .offset(x: previousX, y: block.minY)
                    neighbour(by: 1)
                        .offset(x: g.sliverX + min(dx, 0), y: block.minY)
                }
                current
                    .offset(x: block.minX + dx, y: block.minY)
            }
            .frame(width: g.screen.width, height: g.screen.height, alignment: .topLeading)
            // The books stop at the sliver's far edge: the safe edge on a
            // phone (on the Duo's cover, with the status down its side, the
            // next book is still a sliver, not the whole column under the
            // status), and just past the page where the screen is wider.
            .mask(alignment: .topLeading) {
                Rectangle().frame(width: g.booksEnd, height: g.screen.height)
            }
            if !rows.isEmpty {
                chevron
                    // Over the day's first letter: the glyph is about 13pt wide.
                    .position(x: block.minX + g.layout.left + 10, y: g.chevronY)
                    .opacity(zoom == 0 && sheet == 0 ? 1 : 0)
                    // Unseen is unheard: VoiceOver doesn't find it over the month.
                    .accessibilityHidden(zoom != 0 || sheet != 0)
                    .allowsHitTesting(zoom == 0 && sheet == 0)
            }
            grabber
                .position(x: g.screen.width / 2, y: g.grabberY)
                .opacity(zoom == 0 ? 1 : 0)
                .accessibilityHidden(zoom != 0 || sheet != 0)
                .allowsHitTesting(zoom == 0)
            if sheet > 0 {
                Color.black.opacity(0.25 * sheet)
                    .frame(width: g.screen.width, height: g.screen.height)
                    .contentShape(Rectangle())
                    .onTapGesture { settleSheet(0) }
                    .accessibilityHidden(true)
            }
            if hinting {
                hints
                    .frame(width: block.width)
                    .offset(x: block.minX, y: block.midY - 60)
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
            AwaySheet(
                rows: rows, width: g.screen.width, barRoom: barRoom, trailing: g.insets.trailing,
                rowsRoom: rowsRoom, rowsHeight: $rowsHeight, focusAsked: sheetFocus,
                tap: { row in
                    settleSheet(0)
                    tapRow(row)
                },
                close: { settleSheet(0) }
            )
            .offset(y: g.screen.height - sheetHeight * sheet)
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape) { settleSheet(0) }
            .accessibilityHidden(sheet == 0)
            .allowsHitTesting(sheet > 0)
        }
        .frame(width: g.screen.width, height: g.screen.height, alignment: .topLeading)
        // First call on a touch: a swipe on the page mustn't also be the
        // page's tap (it opened the writing under a rising sheet). A
        // touch that doesn't move fails the drag and reaches the page.
        .highPriorityGesture(drag)
        .task { await hintOnce() }
        // A drag the system took: `onEnded` never came, so it settles here.
        .onChange(of: dragging) { _, now in
            guard !now else { return }
            DispatchQueue.main.async { cancelDrag() }
        }
        // Whenever the page is back, the month behind it is this one, so
        // the next pull lands on today's square (a day opened from an
        // earlier month, or a tab tap, leaves it where it was).
        .onChange(of: zoom) { _, now in
            if now == 0, !monthPulled { resetMonth() }
        }
    }

    // MARK: the book in hand

    private var current: some View {
        let g = geometry
        let today = Date.now
        let cell = MonthPageLayout(size: g.page, month: today, inCircle: month.circleId != nil).rect(of: today)
        return ZStack(alignment: .topLeading) {
            PaperStack(size: g.page)
            ZoomStage(
                progress: zoom, size: g.page, cell: cell, monthHeld: monthPulled,
                page: pageLayer,
                month: MonthOnPage(
                    choice: month, month: $monthDate, size: g.page, bookName: book?.name ?? "Mine",
                    focusAsked: monthFocus,
                    open: { day in
                        if day == LocalDay.text(of: .now) { closeMonth() } else { openDay(day) }
                    },
                    openCover: openCover,
                    pull: { h in
                        monthPulled = true
                        zoom = clamp(1 + h / zoomTravel)
                    },
                    release: { h in
                        monthPulled = false
                        if clamp(1 + h / zoomTravel) < 0.5 { closeMonth() } else { settleZoom(1) }
                    }
                )
                .accessibilityAction(named: Text(RestWords.closeMonth)) { closeMonth() }
                .accessibilityAction(.escape) { closeMonth() }
            )
        }
        .frame(width: g.block.width, height: g.block.height, alignment: .topLeading)
        .environment(\.paperStock, stock)
    }

    /// Today's page with the day written at its top.
    private var pageLayer: some View {
        ZStack(alignment: .topLeading) {
            page
                .restActions(actions)
            HandDay(date: .now)
                .frame(width: geometry.layout.width - geometry.layout.left * 2, alignment: .leading)
                // The hand's descenders run past its line heights: the tap
                // reaches a little beyond the ink on every side.
                .padding(.vertical, HandDay.reach)
                .contentShape(Rectangle())
                .offset(x: geometry.layout.left, y: HandDay.top - HandDay.reach)
                .onTapGesture { settleZoom(1) }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(dayLabel)
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(MonthGrid.showMonthHint)
                .accessibilityAction { settleZoom(1) }
                .restActions(actions)
                .accessibilityFocused($dayFocused)
                .accessibilitySortPriority(10)
        }
    }

    private var dayLabel: String {
        let now = Date.now
        let name = book?.name ?? "Mine"
        return "\(DayInWords.weekday(now)), \(DayInWords.date(now)), \(name)"
    }

    /// The page's VoiceOver actions: every gesture, by name.
    private var actions: [RestAction] {
        var list: [RestAction] = []
        if many {
            list.append(RestAction(name: RestWords.nextBook) { turnBook(1) })
            list.append(RestAction(name: RestWords.previousBook) { turnBook(-1) })
        }
        list.append(RestAction(name: RestWords.openMonth) { settleZoom(1) })
        list.append(RestAction(name: rows.isEmpty ? RestWords.showTabs : RestWords.showNew) { settleSheet(1) })
        return list
    }

    // MARK: the books beside it

    private var previousX: CGFloat {
        let g = geometry
        guard dx > 0 else { return g.previousX }
        return g.previousX + (g.block.minX - g.previousX) * min(1, dx / max(g.travel, 1))
    }

    /// A book either side: blank paper of its stock with the day on it, and
    /// nothing to read; decorative, so hidden.
    private func neighbour(by: Int) -> some View {
        let g = geometry
        let n = books.count
        let index = ((at + by) % n + n) % n
        return ZStack(alignment: .topLeading) {
            PaperStack(size: g.page)
            PaperSheet(size: g.page, lifted: true)
                .clipShape(PagePaper.shape)
            HandDay(date: .now)
                .offset(x: g.layout.left, y: HandDay.top)
        }
        .frame(width: g.block.width, height: g.block.height, alignment: .topLeading)
        .environment(\.paperStock, Tokens.stock(at: index, of: n))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: the twins

    private var chevron: some View {
        Button { settleSheet(1) } label: {
            Image(systemName: "chevron.up")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(TextTone.label)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(RestWords.showNew)
        .accessibilityHint(RestWords.newHere)
    }

    private var grabber: some View {
        Capsule()
            .fill(TextTone.label.opacity(0.35))
            .frame(width: 38, height: 4)
            .frame(width: 88, height: 44)
            .contentShape(Rectangle())
            .onTapGesture { settleSheet(1) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(rows.isEmpty ? RestWords.showTabs : RestWords.showNew)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { settleSheet(1) }
    }

    private var hints: some View {
        VStack(alignment: .leading, spacing: 10) {
            hint("arrow.left.and.right", RestWords.hintAcross, shown: many)
            hint("arrow.down", RestWords.hintDown, shown: true)
            hint("arrow.up", RestWords.hintUp, shown: true)
        }
        .font(.footnote)
        .foregroundStyle(TextTone.label)
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .glass(in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func hint(_ symbol: String, _ words: String, shown: Bool) -> some View {
        if shown {
            Label(words, systemImage: symbol)
        }
    }

    /// The three swipes, once, briefly, and never again.
    private func hintOnce() async {
        guard !hintsShown else { return }
        hintsShown = true
        try? await Task.sleep(for: .seconds(1))
        withAnimation(.easeOut(duration: 0.25)) { hinting = true }
        try? await Task.sleep(for: .seconds(3.5))
        withAnimation(.easeIn(duration: 0.25)) { hinting = false }
    }

    // MARK: the gestures

    private var drag: some Gesture {
        DragGesture(minimumDistance: 14)
            .updating($dragging) { _, state, _ in state = true }
            .onChanged { value in
                guard !switching else { return }
                let t = value.translation
                if axis == nil {
                    axis = abs(t.width) > abs(t.height) ? .horizontal : .vertical
                    baseZoom = zoom
                    baseSheet = sheet
                    toward = baseSheet > 0 ? .sheet : baseZoom > 0 ? .month : (t.height > 0 ? .month : .sheet)
                    // A new month may have begun since the page was last pulled.
                    if toward == .month, baseZoom == 0 { resetMonth() }
                    if hinting { withAnimation(.easeIn(duration: 0.2)) { hinting = false } }
                }
                switch axis {
                case .horizontal:
                    guard baseZoom == 0, baseSheet == 0 else { return }
                    dx = many ? t.width : t.width * 0.2
                case .vertical:
                    switch toward {
                    case .month: zoom = clamp(baseZoom + t.height / zoomTravel)
                    case .sheet: sheet = clamp(baseSheet - t.height / sheetHeight)
                    case nil: break
                    }
                case nil: break
                }
            }
            .onEnded { value in
                defer {
                    axis = nil
                    toward = nil
                }
                guard !switching else { return }
                let t = value.translation
                let ahead = value.predictedEndTranslation
                switch axis {
                case .horizontal:
                    guard baseZoom == 0, baseSheet == 0 else { return }
                    let g = geometry
                    let far = abs(t.width) > g.travel * 0.25 || abs(ahead.width) > g.travel * 0.5
                    if many, far { turnBook(t.width < 0 ? 1 : -1) } else { withAnimation(spring) { dx = 0 } }
                case .vertical:
                    switch toward {
                    case .month: settleZoom(clamp(baseZoom + ahead.height / zoomTravel) > 0.5 ? 1 : 0)
                    case .sheet: settleSheet(clamp(baseSheet - ahead.height / sheetHeight) > 0.5 ? 1 : 0)
                    case nil: break
                    }
                case nil: break
                }
            }
    }

    private func clamp(_ x: CGFloat) -> CGFloat { min(max(x, 0), 1) }

    /// A book along: the page slides off, the next comes in from its
    /// sliver, and once it's there it is the book in hand.
    private func turnBook(_ by: Int) {
        guard many, !switching, zoom == 0, sheet == 0 else { return }
        switching = true
        let g = geometry
        withAnimation(spring) {
            dx = by > 0 ? -g.travel : g.travel
        } completion: {
            Task { @MainActor in
                await switchBook(by)
                var instant = Transaction()
                instant.disablesAnimations = true
                withTransaction(instant) { dx = 0 }
                switching = false
                focusDay()
            }
        }
    }

    /// A drag that ended without `onEnded`: everything back where it
    /// rests, nearest first.
    private func cancelDrag() {
        guard axis != nil else { return }
        axis = nil
        toward = nil
        guard !switching else { return }
        withAnimation(spring) { dx = 0 }
        if zoom != 0, zoom != 1 { settleZoom(zoom > 0.5 ? 1 : 0) }
        if sheet != 0, sheet != 1 { settleSheet(sheet > 0.5 ? 1 : 0) }
    }

    private func settleZoom(_ to: CGFloat) {
        // Nothing comes over a book still turning.
        guard to == 0 || !switching else { return }
        if to == 1, zoom == 0 { resetMonth() }
        withAnimation(spring) { zoom = to }
        if to == 1 {
            monthFocus = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { monthFocus = true }
        } else {
            monthFocus = false
        }
    }

    /// The month behind the page goes back to this one, at once.
    private func resetMonth() {
        let now = MonthGrid.months(first: nil).last ?? monthDate
        guard monthDate != now else { return }
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { monthDate = now }
    }

    /// Back to today's page, from whatever month was being looked at: the
    /// month on screen goes back to this one first, so the page returns to
    /// today's square.
    private func closeMonth() {
        resetMonth()
        monthFocus = false
        withAnimation(spring) { zoom = 0 }
        focusDay()
    }

    private func settleSheet(_ to: CGFloat) {
        guard to == 0 || !switching else { return }
        withAnimation(spring) { sheet = to }
        sheetFocus = false
        if to == 1 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { sheetFocus = true }
        } else {
            focusDay()
        }
    }

    private func focusDay() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { dayFocused = true }
    }
}

/// A gesture as a VoiceOver action.
struct RestAction {
    let name: String
    let act: () -> Void
}

private struct RestActions: ViewModifier {
    let actions: [RestAction]

    func body(content: Content) -> some View {
        actions.reduce(AnyView(content)) { view, action in
            AnyView(view.accessibilityAction(named: Text(action.name), action.act))
        }
    }
}

extension View {
    func restActions(_ actions: [RestAction]) -> some View {
        modifier(RestActions(actions: actions))
    }
}
