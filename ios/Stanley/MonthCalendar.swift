import SwiftUI

// A book's month as a calendar (build 90, a product decision: the brief of
// 2026-11-30, "Merge the mood sheet and a month calendar into one screen").
// One surface, two kinds of record: each day of the month carries the
// day's photograph, where there is one the reader can still see, and, in
// your own book, the mark on your day. The calendar is the view; the five
// bubbles are the act: a tap on today in your own book opens today's row
// of the answer sheet under the grid, and only that row takes a mark. A
// day gone by with a page in this book opens it; a day missed stays empty
// for good, and days to come are faint and take nothing. In a circle's
// book the grid is the circle's month: the day's photograph from whoever
// posted, and the faces of who wrote along each day's foot, never how many.
// Nothing here says anything about the month (no streak, no average, no
// line about how it went), and no month before the reader's first day in
// the book can be turned to. The rules are `MonthGrid`, in MarkSheet.swift.

/// Which book's month is asked for: your own, or the circle on screen's.
struct MonthChoice: Identifiable, Hashable {
    /// The circle, for a circle's book; nil for your own.
    let circleId: String?
    /// The days with a page in this book: a day gone by among them opens.
    let pages: Set<String>
    /// The reader's first day in the book as far as the phone knows before
    /// the server says ("2026-06-11"): the account's, for your own.
    let first: String?

    var id: String { circleId ?? "mine" }
}

/// Where everything on the month's page lies (build 99), in the page's own
/// points: the month is drawn on the page it was pulled back from, so the
/// landing can find today's square before the month is ever shown and
/// shrink the page into it. Pure, so it's tested.
struct MonthPageLayout: Equatable {
    let size: CGSize
    /// The month's weeks: four to six rows.
    let weeks: Int
    /// The room kept under the grid for a row of the answer sheet (your own
    /// book; a circle's month takes no mark).
    let rowRoom: CGFloat

    static let side: CGFloat = 16
    static let headerTop: CGFloat = 10
    static let headerHeight: CGFloat = 44
    /// The weekday letters' middle.
    static let lettersY: CGFloat = 66
    static let gridTop: CGFloat = 80
    /// The foot: the book's name.
    static let foot: CGFloat = 60
    static let row: CGFloat = 150
    static var spacing: CGFloat { MonthGridView.spacing }

    init(size: CGSize, month: Date, inCircle: Bool, calendar: Calendar = .current) {
        self.size = size
        weeks = Self.weeks(in: month, calendar: calendar)
        rowRoom = inCircle ? 0 : Self.row
    }

    /// A day's square: as wide as seven share the page, a little taller
    /// than wide (a photograph is 3:4), never taller than that.
    var cell: CGSize {
        let width = max(1, (size.width - Self.side * 2 - Self.spacing * 6) / 7)
        let rows = CGFloat(max(weeks, 1))
        let room = size.height - Self.gridTop - Self.foot - rowRoom - Self.spacing * (rows - 1)
        return CGSize(width: width, height: max(28, min(width * 4 / 3, room / rows)))
    }

    var grid: CGRect {
        let cell = self.cell
        let rows = CGFloat(max(weeks, 1))
        return CGRect(
            x: Self.side, y: Self.gridTop,
            width: size.width - Self.side * 2, height: cell.height * rows + Self.spacing * (rows - 1)
        )
    }

    func rect(week: Int, slot: Int) -> CGRect {
        let cell = self.cell
        return CGRect(
            x: Self.side + CGFloat(slot) * (cell.width + Self.spacing),
            y: Self.gridTop + CGFloat(week) * (cell.height + Self.spacing),
            width: cell.width, height: cell.height
        )
    }

    /// A day's square in its month, laid out as `MonthGrid.weeks` lays it.
    func rect(of day: Date, calendar: Calendar = .current) -> CGRect {
        let place = Self.place(of: day, calendar: calendar)
        return rect(week: place.week, slot: place.slot)
    }

    /// Which week and which column a day falls in, in its own month.
    static func place(of day: Date, calendar: Calendar = .current) -> (week: Int, slot: Int) {
        let first = calendar.date(from: calendar.dateComponents([.year, .month], from: day)) ?? day
        let lead = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        let at = lead + calendar.component(.day, from: day) - 1
        return (at / 7, at % 7)
    }

    static func weeks(in month: Date, calendar: Calendar = .current) -> Int {
        let first = calendar.date(from: calendar.dateComponents([.year, .month], from: month)) ?? month
        let lead = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        let days = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        return (lead + days + 6) / 7
    }
}

/// A book's month, drawn on its page (build 99; it was a sheet over the
/// tab, build 90): the page pulled back. The month between its chevrons in
/// the hand, the weekday letters, the grid, today's row of the answer
/// sheet under it in your own book, and at the foot the book's name, which
/// opens its cover. A swipe across turns the months.
struct MonthOnPage: View {
    @Environment(AppState.self) private var state
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let choice: MonthChoice
    @Binding var month: Date
    let size: CGSize
    /// "Mine · volume one": the book's name, at the foot.
    let bookName: String
    /// A day's page asked for: the landing opens it (or, today's, goes
    /// back to it).
    let open: (String) -> Void
    let openCover: () -> Void
    /// A drag up the month, as it goes (its height, negative) and as it
    /// ends (where it was headed): the landing zooms back to the page. The
    /// month hears its own touches, so the pull is passed up from here.
    let pull: (CGFloat) -> Void
    let release: (CGFloat) -> Void
    /// Raised: VoiceOver is taken to the month's name.
    let focusAsked: Bool

    /// The reader's first day in this book, once the server has said.
    @State private var first: String?
    /// Each month's days, as fetched ("2026-11" → its days).
    @State private var fetched: [String: MonthBook] = [:]
    /// Today's row of the answer sheet, open under the grid.
    @State private var rowOpen = false
    /// A day gone by's row, open to be read (nil: today's).
    @State private var pastRow: MarkSheet.Row?
    /// A day's entry, opened from a photograph with no page.
    @State private var entryOpen: Photo?
    @State private var heldOpen = false
    @State private var heldCurrent = ""
    /// The way the months last turned, for the way the grid slides.
    @State private var forward = true
    /// The way the drag under way was read, on its first move.
    @State private var dragAxis: Axis?
    @AccessibilityFocusState private var rowFocused: Bool
    @AccessibilityFocusState private var headerFocused: Bool
    /// Set while the drag is under way; it goes back by itself however
    /// the touch ends, `onEnded` or not.
    @GestureState private var dragging = false

    init(
        choice: MonthChoice, month: Binding<Date>, size: CGSize, bookName: String,
        focusAsked: Bool = false,
        open: @escaping (String) -> Void, openCover: @escaping () -> Void,
        pull: @escaping (CGFloat) -> Void = { _ in }, release: @escaping (CGFloat) -> Void = { _ in }
    ) {
        self.choice = choice
        _month = month
        self.size = size
        self.bookName = bookName
        self.focusAsked = focusAsked
        self.open = open
        self.openCover = openCover
        self.pull = pull
        self.release = release
        _first = State(initialValue: choice.first)
    }

    private var inCircle: Bool { choice.circleId != nil }
    private var months: [Date] { MonthGrid.months(first: first) }
    private var index: Int { months.firstIndex(of: month) ?? max(months.count - 1, 0) }

    /// The footer's words: the book's name and its volume.
    static func foot(_ name: String) -> String { "\(name) · volume one" }

    var body: some View {
        let layout = MonthPageLayout(size: size, month: month, inCircle: inCircle)
        let grid = layout.grid
        ZStack(alignment: .topLeading) {
            header
                .frame(width: size.width - MonthPageLayout.side * 2 + 16, height: MonthPageLayout.headerHeight)
                .offset(x: MonthPageLayout.side - 8, y: MonthPageLayout.headerTop)
            letters
                .frame(width: grid.width, height: 16)
                .offset(x: grid.minX, y: MonthPageLayout.lettersY - 8)
            ZStack {
                MonthGridView(
                    cells: cells(for: month),
                    days: days(for: month),
                    inCircle: inCircle,
                    pages: choice.pages,
                    opens: opens,
                    tap: tap
                )
                .frame(width: grid.width, height: grid.height)
                .id(month)
                .transition(reduceMotion ? .identity : .asymmetric(
                    insertion: .move(edge: forward ? .trailing : .leading),
                    removal: .move(edge: forward ? .leading : .trailing)
                ))
            }
            .frame(width: grid.width, height: grid.height)
            .clipped()
            .offset(x: grid.minX, y: grid.minY)
            if rowOpen, !inCircle, let shown = pastRow ?? todayRow {
                TodaysRow(
                    row: shown,
                    mark: { level in Task { _ = await state.setMark(level) } },
                    openPage: pastRow == nil ? { open(shown.day) } : nil
                )
                .accessibilityFocused($rowFocused)
                .frame(width: grid.width)
                .offset(x: grid.minX, y: grid.maxY + 10)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            Button(action: openCover) {
                Text(Self.foot(bookName))
                    .font(Font(BookHand.font(17)))
                    .foregroundStyle(TextTone.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: size.width - 48, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(bookName)
            .accessibilityHint(MonthGrid.coverHint)
            .frame(width: size.width)
            .offset(y: size.height - MonthPageLayout.foot + 4)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .contentShape(Rectangle())
        // Across: the months. Up: back to the page, following the finger.
        .simultaneousGesture(
            DragGesture(minimumDistance: 14)
                .updating($dragging) { _, state, _ in state = true }
                .onChanged { value in
                    let t = value.translation
                    if dragAxis == nil { dragAxis = abs(t.width) > abs(t.height) ? .horizontal : .vertical }
                    if dragAxis == .vertical { pull(min(t.height, 0)) }
                }
                .onEnded { value in
                    defer { dragAxis = nil }
                    if dragAxis == .vertical {
                        release(min(value.predictedEndTranslation.height, 0))
                        return
                    }
                    let dx = value.translation.width
                    guard abs(dx) > abs(value.translation.height) * 1.4, abs(dx) > 50 else { return }
                    step(dx < 0 ? 1 : -1)
                }
        )
        .sheet(item: $entryOpen) { PhotoStoriesView(photo: $0) }
        .fullScreenCover(isPresented: $heldOpen) { HeldViewer(current: $heldCurrent) }
        .task(id: "\(MonthGrid.monthName(month))-\(state.reloads)-\(choice.id)") {
            await fetch(month)
        }
        // A drag the system took: the month settles back, as it is.
        .onChange(of: dragging) { _, now in
            guard !now else { return }
            DispatchQueue.main.async {
                guard dragAxis != nil else { return }
                let pulled = dragAxis == .vertical
                dragAxis = nil
                if pulled { release(0) }
            }
        }
        .onChange(of: focusAsked) { _, asked in if asked { headerFocused = true } }
        .onChange(of: month) { _, _ in
            if rowOpen { withAnimation(.easeInOut(duration: 0.2)) { rowOpen = false } }
            pastRow = nil
        }
    }

    /// A month on, or back, while there is one.
    private func step(_ by: Int) {
        let to = index + by
        guard months.indices.contains(to) else { return }
        forward = by > 0
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.82)) {
            month = months[to]
        }
    }

    // MARK: what's in it

    private func days(for date: Date) -> [MonthDay] {
        fetched[MonthGrid.monthName(date)]?.days ?? []
    }

    private func cells(for date: Date) -> [MonthGrid.Cell] {
        MonthGrid.cells(
            month: date, marks: inCircle ? [:] : state.moods, days: days(for: date), first: first
        )
    }

    /// Today, as a row of the answer sheet, while today is in the month on
    /// screen.
    private var todayRow: MarkSheet.Row? {
        MarkSheet.rows(month: month, marks: state.moods).first { $0.when == .today }
    }

    /// Whether a tap on a cell goes anywhere: today always (the row in your
    /// own book, today's page in a circle's); a day gone by wherever there's
    /// something in it. No day with something in it is inert (the brief's
    /// follow-up): a page opens the page; a photograph without one opens
    /// that day's entry; a mark alone opens that day's row, to be read.
    private func opens(_ cell: MonthGrid.Cell) -> Bool {
        MonthGrid.tap(cell, inCircle: inCircle, hasPage: choice.pages.contains(cell.row.day)) != nil
    }

    private func tap(_ cell: MonthGrid.Cell) {
        switch MonthGrid.tap(cell, inCircle: inCircle, hasPage: choice.pages.contains(cell.row.day)) {
        case .todaysRow: showRow(nil)
        case .page: open(cell.row.day)
        case .entry:
            if let id = days(for: month).first(where: { $0.day == cell.row.day })?.photoId { openEntry(id) }
        case .daysRow: showRow(cell.row)
        case nil: break
        }
    }

    /// Today's row, to mark; or a day gone by's, to read (`past`), which
    /// takes no mark.
    private func showRow(_ past: MarkSheet.Row?) {
        let same = rowOpen && pastRow?.day == past?.day
        withAnimation(.easeInOut(duration: 0.25)) {
            pastRow = past
            rowOpen = !same
        }
        if rowOpen {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { rowFocused = true }
        }
    }

    /// The day's entry: with its stories while it's in its public life;
    /// once it's faded (held, or the calendar wouldn't have it), as Held
    /// opens it.
    private func openEntry(_ id: String) {
        Task {
            guard let photo = await state.entry(id) else { return }
            if Self.publicStates.contains(photo.state) {
                entryOpen = photo
                return
            }
            await state.refreshMemories(unlessWithin: 60)
            if state.heldPages.contains(where: { $0.id == id }) {
                heldCurrent = id
                heldOpen = true
            } else {
                entryOpen = photo
            }
        }
    }

    private static let publicStates: Set<String> = ["LIVE", "FADING", "LAST_LIGHT"]

    private func fetch(_ date: Date) async {
        guard let book = await state.month(MonthGrid.monthName(date), circleId: choice.circleId) else { return }
        fetched[book.month] = book
        if first != book.first { first = book.first }
    }

    // MARK: the head

    /// "December" in the hand between its chevrons; the year under it
    /// only when it isn't this one.
    private var header: some View {
        let ink = Ink.black.color
        let thisYear = Calendar.current.isDate(month, equalTo: .now, toGranularity: .year)
        return HStack(spacing: 0) {
            chevron("chevron.left", label: MarkSheet.previousMonth, enabled: index > 0) { step(-1) }
            Spacer(minLength: 4)
            Text(month.formatted(thisYear ? .dateTime.month(.wide) : .dateTime.month(.wide).year()))
                .font(Font(BookHand.font(28, bold: true)))
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityLabel(month.formatted(.dateTime.month(.wide).year()))
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($headerFocused)
            Spacer(minLength: 4)
            chevron("chevron.right", label: MarkSheet.nextMonth, enabled: index < months.count - 1) { step(1) }
        }
    }

    private func chevron(_ symbol: String, label: String, enabled: Bool, go: @escaping () -> Void) -> some View {
        Button(action: go) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Ink.black.color.opacity(enabled ? 0.8 : 0.18))
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    /// The weekday letters over the columns. Each cell says its own
    /// weekday, so VoiceOver passes over these.
    private var letters: some View {
        HStack(spacing: MonthGridView.spacing) {
            ForEach(Array(MonthGrid.letters().enumerated()), id: \.offset) { _, letter in
                Text(letter)
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(BookPaper.quiet)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The grid

/// One month's grid: weeks of seven, the blanks before the 1st and after
/// the last left empty. The cells share the room, a little taller than wide
/// (a photograph is 3:4), never taller than that, so six weeks fit on the
/// Duo's cover and the iPhone alike.
struct MonthGridView: View {
    let cells: [MonthGrid.Cell]
    let days: [MonthDay]
    let inCircle: Bool
    /// The days that have a page in this book.
    let pages: Set<String>
    let opens: (MonthGrid.Cell) -> Bool
    let tap: (MonthGrid.Cell) -> Void

    static let spacing: CGFloat = 4

    var body: some View {
        let byDay = Dictionary(days.map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })
        let weeks = MonthGrid.weeks(cells, first: cells.first?.row.date ?? .now)
        GeometryReader { proxy in
            let width = (proxy.size.width - Self.spacing * 6) / 7
            let rows = CGFloat(max(weeks.count, 1))
            let height = max(28, min(width * 4 / 3, (proxy.size.height - Self.spacing * (rows - 1)) / rows))
            VStack(spacing: Self.spacing) {
                ForEach(weeks.indices, id: \.self) { week in
                    HStack(spacing: Self.spacing) {
                        ForEach(0..<7, id: \.self) { slot in
                            if let cell = weeks[week][slot] {
                                MonthCellView(
                                    cell: cell, day: byDay[cell.row.day], inCircle: inCircle,
                                    opens: opens(cell), hasPage: pages.contains(cell.row.day),
                                    width: width, height: height
                                ) { tap(cell) }
                            } else {
                                Color.clear
                                    .frame(width: width, height: height)
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .top)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(inCircle ? MonthGrid.oursName : MonthGrid.mineName)
        }
    }
}

/// A day. A photograph fills it, a little inset; a mark alone is its shade;
/// both, the photograph with the mark as a small dot in its corner; neither,
/// its number faint. Today is outlined. To VoiceOver it's one element: its
/// date and what it holds.
struct MonthCellView: View {
    @Environment(AppState.self) private var state
    let cell: MonthGrid.Cell
    let day: MonthDay?
    let inCircle: Bool
    let opens: Bool
    let hasPage: Bool
    let width: CGFloat
    let height: CGFloat
    let tap: () -> Void

    private static let inset: CGFloat = 2
    private static let radius: CGFloat = 5

    var body: some View {
        let ink = Ink.black.color
        let faint = cell.before || cell.row.when == .future
        let shade = MarkSheet.shade(cell.row.level)
        let photo = cell.photo ? day?.photoUrl.flatMap { state.api.absoluteURL($0) } : nil
        let number = cell.row.date.formatted(.dateTime.day())
        // A day that doesn't open is drawn, not a disabled button: a
        // disabled button dims its label, and a marked day gone by would
        // read fainter than one with a page (seen on the simulator).
        tappable {
            ZStack {
                if let photo {
                    SignedImage(url: photo) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        ink.opacity(0.06)
                    }
                    .frame(width: width - Self.inset * 2, height: height - Self.inset * 2)
                    .clipShape(RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
                } else if shade > 0 {
                    RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                        .fill(ink.opacity(shade))
                        .padding(Self.inset)
                }
                Text(number)
                    .font(.system(size: min(13, max(10, width * 0.27)), weight: cell.row.when == .today ? .semibold : .regular)
                        .monospacedDigit())
                    .foregroundStyle(numberInk(ink: ink, photo: photo != nil, shade: shade))
                    .shadow(color: photo != nil ? .black.opacity(0.55) : .clear, radius: 1.5, y: 0.5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: photo != nil ? .topLeading : .center)
                    .padding(photo != nil ? 5 : 0)
                if photo != nil, shade > 0, !inCircle {
                    // The mark, small, in the corner: in its shade, on a
                    // ring of paper so it reads over any photograph.
                    Circle()
                        .fill(BookPaper.page)
                        .frame(width: 11, height: 11)
                        .overlay(Circle().fill(ink.opacity(shade)).padding(2))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .padding(5)
                }
                if inCircle, let writers = day?.writers, !writers.isEmpty {
                    faces(writers)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 4)
                }
                if cell.row.when == .today {
                    RoundedRectangle(cornerRadius: Self.radius + 1, style: .continuous)
                        .strokeBorder(ink, lineWidth: 1.5)
                }
            }
            .frame(width: width, height: height)
            .contentShape(Rectangle())
        }
        .opacity(faint ? 0.32 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(MonthGrid.spoken(cell, inCircle: inCircle))
        .accessibilityHint(opens ? (MonthGrid.hint(cell, inCircle: inCircle, hasPage: hasPage) ?? "") : "")
        .accessibilityAddTraits(opens ? .isButton : [])
        .accessibilityRemoveTraits(opens ? [] : .isButton)
    }

    @ViewBuilder
    private func tappable<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        if opens {
            Button(action: tap, label: content).buttonStyle(.plain)
        } else {
            content()
        }
    }

    private func numberInk(ink: Color, photo: Bool, shade: Double) -> Color {
        if photo { return .white }
        if shade > 0.5 { return BookPaper.page }
        if shade > 0 || cell.row.when == .today { return ink }
        // A day with nothing in it: its number faint.
        return BookPaper.quiet.opacity(0.75)
    }

    /// Who wrote, as small faces overlapping along the foot: as many as
    /// the cell has room for, and never a number for the rest (VoiceOver
    /// names them all).
    private func faces(_ writers: [UserBrief]) -> some View {
        let size: CGFloat = 14
        let room = max(1, Int((width - 8 - size) / (size - 4)) + 1)
        return HStack(spacing: -4) {
            ForEach(Array(writers.prefix(room).enumerated()), id: \.offset) { _, writer in
                AvatarView(url: writer.avatarUrl, name: writer.displayName, size: size, circular: true)
                    .overlay(Circle().strokeBorder(BookPaper.page, lineWidth: 1))
            }
        }
    }
}

// MARK: - Today's row

/// Today's row of the answer sheet, opened from today in the calendar: the
/// question in the hand, today's date, and five bare bubbles, with a faint
/// registration square in three corners as the form has. A tap fills one;
/// on the filled one again, takes it back. Under it the way on to today's
/// page.
struct TodaysRow: View {
    let row: MarkSheet.Row
    let mark: (Int?) -> Void
    /// Today's page; nil for a day gone by with no page, whose row is
    /// opened to be read and takes no mark.
    let openPage: (() -> Void)?

    private static let registration: CGFloat = 6

    var body: some View {
        let ink = Ink.black.color
        VStack(spacing: 6) {
            if row.takesAMark {
                Text(MarkSheet.question)
                    .font(Font(BookHand.font(18)))
                    .foregroundStyle(BookPaper.quiet)
                    .accessibilityHidden(true)
            }
            HStack(spacing: 0) {
                Text(row.date.formatted(.dateTime.weekday(.abbreviated).day()).uppercased())
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .tracking(1.4)
                    .foregroundStyle(ink)
                    .frame(width: 64, alignment: .leading)
                    .accessibilityHidden(true)
                ForEach(1...5, id: \.self) { at in
                    if row.takesAMark {
                        Button {
                            guard let next = MarkSheet.afterTap(on: at, in: row) else { return }
                            if next != nil { Haptics.moodMarked() }
                            mark(next)
                        } label: {
                            Bubble(filled: row.level == at, size: 20, ink: ink, strength: 0.6)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(MarkSheet.spokenBubble(row.date, at))
                        .accessibilityHint(MarkSheet.todayHint)
                        .accessibilityAddTraits(row.level == at ? .isSelected : [])
                    } else {
                        // A day gone by: its mark to be read, never changed.
                        Bubble(filled: row.level == at, size: 20, ink: ink, strength: 0.6)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .accessibilityLabel(MarkSheet.spokenBubble(row.date, at))
                            .accessibilityAddTraits(row.level == at ? .isSelected : [])
                    }
                }
            }
            if let openPage {
            Button(action: openPage) {
                HStack(spacing: 4) {
                    Text(MonthGrid.todaysPage)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .accessibilityHidden(true)
                }
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(TextTone.label)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(ink.opacity(0.05))
        }
        .overlay(alignment: .topLeading) { square(ink) }
        .overlay(alignment: .topTrailing) { square(ink) }
        .overlay(alignment: .bottomLeading) { square(ink) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(MarkSheet.spokenDay(row.date))
    }

    private func square(_ ink: Color) -> some View {
        Rectangle()
            .fill(ink.opacity(0.2))
            .frame(width: Self.registration, height: Self.registration)
            .padding(5)
            .accessibilityHidden(true)
    }
}
