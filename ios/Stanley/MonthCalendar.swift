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

/// The calendar, as a sheet over the Journal tab. `open` hands back a day
/// whose page was asked for; the tab opens the book there once the sheet
/// has gone.
struct MonthCalendarScreen: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    let choice: MonthChoice
    let open: (String) -> Void

    /// The month on screen, as its first day.
    @State private var month: Date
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
    @AccessibilityFocusState private var rowFocused: Bool

    init(choice: MonthChoice, open: @escaping (String) -> Void) {
        self.choice = choice
        self.open = open
        _first = State(initialValue: choice.first)
        _month = State(initialValue: MonthGrid.months(first: nil).last ?? .now)
    }

    private var inCircle: Bool { choice.circleId != nil }
    private var months: [Date] { MonthGrid.months(first: first) }
    private var index: Int { months.firstIndex(of: month) ?? max(months.count - 1, 0) }

    var body: some View {
        let ink = Ink.black.color
        let compact = verticalSizeClass == .compact
        NavigationStack {
            VStack(spacing: 0) {
                header(ink: ink, compact: compact)
                    .padding(.horizontal, 12)
                letters(ink: ink)
                    .padding(.horizontal, 16)
                    .padding(.top, compact ? 2 : 10)
                    .padding(.bottom, 4)
                TabView(selection: $month) {
                    ForEach(months, id: \.self) { date in
                        MonthGridView(
                            cells: cells(for: date),
                            days: days(for: date),
                            inCircle: inCircle,
                            pages: choice.pages,
                            opens: opens,
                            tap: tap
                        )
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                        .tag(date)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                if rowOpen, !inCircle, let shown = pastRow ?? todayRow {
                    TodaysRow(
                        row: shown,
                        mark: { level in Task { _ = await state.setMark(level) } },
                        openPage: pastRow == nil ? { open(shown.day) } : nil
                    )
                    .accessibilityFocused($rowFocused)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .frame(maxWidth: compact ? 720 : 560)
            .frame(maxWidth: .infinity)
            .background(BookPaper.page.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationBackground(BookPaper.page)
        .sheet(item: $entryOpen) { PhotoStoriesView(photo: $0) }
        .fullScreenCover(isPresented: $heldOpen) { HeldViewer(current: $heldCurrent) }
        .task(id: "\(MonthGrid.monthName(month))-\(state.reloads)") {
            await fetch(month)
        }
        .onChange(of: month) { _, _ in
            if rowOpen { withAnimation(.easeInOut(duration: 0.2)) { rowOpen = false } }
            pastRow = nil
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

    /// "November 2026" between its chevrons.
    private func header(ink: Color, compact: Bool) -> some View {
        HStack(spacing: 0) {
            chevron("chevron.left", label: MarkSheet.previousMonth, enabled: index > 0) {
                month = months[index - 1]
            }
            Spacer(minLength: 4)
            Text(month.formatted(.dateTime.month(.wide).year()))
                .font(.system(compact ? .title2 : .title, design: .rounded).weight(.medium))
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            chevron("chevron.right", label: MarkSheet.nextMonth, enabled: index < months.count - 1) {
                month = months[index + 1]
            }
        }
    }

    private func chevron(_ symbol: String, label: String, enabled: Bool, go: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.25)) { go() }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(enabled ? EInk.ink.color : EInk.pageEdge.color)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    /// The weekday letters over the columns. Each cell says its own
    /// weekday, so VoiceOver passes over these.
    private func letters(ink: Color) -> some View {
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
    private static let radius: CGFloat = EInk.corner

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
                        EInk.rule.color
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
                    // Over a photograph the number sits on a corner of
                    // paper, as the mark below already does, so it reads
                    // over any picture. Build 102: it used to be the
                    // off-white with a shadow under it, and the shadow is
                    // gone; nothing on an e-ink screen is legible by lift.
                    .padding(photo != nil ? .init(top: 1, leading: 3, bottom: 1, trailing: 3) : .init())
                    .background {
                        if photo != nil {
                            RoundedRectangle(cornerRadius: EInk.pageCorner, style: .continuous)
                                .fill(BookPaper.page)
                        }
                    }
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
                    RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                        .strokeBorder(ink, lineWidth: EInk.line)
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
        // On its corner of paper, so the page's own ink.
        if photo { return EInk.ink.color }
        if shade > 0.5 { return BookPaper.page }
        if shade > 0 || cell.row.when == .today { return ink }
        // A day with nothing in it: its number faint.
        return BookPaper.quiet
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
                .foregroundStyle(EInk.inkMuted.color)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background {
            RoundedRectangle(cornerRadius: EInk.corner, style: .continuous)
                .fill(EInk.room.color)
        }
        .overlay(alignment: .topLeading) { square(ink) }
        .overlay(alignment: .topTrailing) { square(ink) }
        .overlay(alignment: .bottomLeading) { square(ink) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(MarkSheet.spokenDay(row.date))
    }

    private func square(_ ink: Color) -> some View {
        Rectangle()
            .fill(EInk.hairline.color)
            .frame(width: Self.registration, height: Self.registration)
            .padding(5)
            .accessibilityHidden(true)
    }
}
