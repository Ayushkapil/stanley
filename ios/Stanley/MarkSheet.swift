import Foundation

/// The answer sheet's rules (build 65), apart from how it's drawn, so the
/// unit tests can hold them. One row a day of the month, five bubbles a
/// row, no labels and no numbers on them; one bubble filled marks the day.
///
/// Only today's row takes a mark, and today is the phone's own day
/// (`LocalDay`), turning at its own midnight. A day gone by stays as it
/// was, marked or not, for good: nothing fills in a missed day. Days still
/// to come are drawn faint and take nothing. Nothing here counts, totals,
/// averages, compares or says anything about the marks: the person reads
/// the pattern, and the sheet says nothing about it.
enum MarkSheet {
    enum When: Hashable { case past, today, future }

    struct Row: Hashable {
        /// As the server names days: "2026-11-15".
        let day: String
        let date: Date
        /// One of five, or none.
        let level: Int?
        let when: When

        /// Only today's row can be marked, or its mark changed or taken back.
        var takesAMark: Bool { when == .today }
    }

    /// Every day of the month `date` falls in, first to last, each with its
    /// mark and whether it's gone by, today, or still to come.
    static func rows(
        month date: Date, marks: [String: Int], now: Date = .now, calendar: Calendar = .current
    ) -> [Row] {
        let parts = calendar.dateComponents([.year, .month], from: date)
        guard let first = calendar.date(from: parts),
              let range = calendar.range(of: .day, in: .month, for: first) else { return [] }
        let today = LocalDay.number(of: now, calendar: calendar)
        return (0..<range.count).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: first) else { return nil }
            let number = LocalDay.number(of: day, calendar: calendar)
            let when: When = number < today ? .past : number == today ? .today : .future
            let name = LocalDay.text(of: day, calendar: calendar)
            // A mark is shown only on a day that's had one; one somehow
            // dated ahead of today is never drawn.
            return Row(day: name, date: day, level: when == .future ? nil : marks[name], when: when)
        }
    }

    /// The months the sheet can turn to (build 72), oldest first: from the
    /// month the person joined to this one, each as its first day. Nothing
    /// before they joined; nothing after this month. A join date that's
    /// missing, or somehow after now, leaves this month alone.
    static func months(joined: Date?, now: Date = .now, calendar: Calendar = .current) -> [Date] {
        guard let current = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) else { return [] }
        guard let joined, joined <= now,
              var month = calendar.date(from: calendar.dateComponents([.year, .month], from: joined)) else {
            return [current]
        }
        var all: [Date] = []
        while month <= current {
            all.append(month)
            guard let next = calendar.date(byAdding: .month, value: 1, to: month) else { break }
            month = next
        }
        return all
    }

    /// The last five days, oldest first and today last, each with its mark
    /// or none: the five bubbles on your journal's cover.
    static func lastFive(marks: [String: Int], now: Date = .now, calendar: Calendar = .current) -> [Int?] {
        let today = calendar.startOfDay(for: now)
        return (-4...0).map { back in
            guard let day = calendar.date(byAdding: .day, value: back, to: today) else { return nil }
            return marks[LocalDay.text(of: day, calendar: calendar)]
        }
    }

    /// What a tap on a bubble in today's row leaves: that bubble, or, on
    /// the one already filled, nothing (the day's mark taken back). Only
    /// today's row can be changed either way (build 66).
    static func afterTap(on at: Int, in row: Row) -> Int?? {
        guard row.takesAMark, (1...5).contains(at) else { return .none }
        return .some(row.level == at ? nil : at)
    }

    // MARK: what VoiceOver says (build 66)
    //
    // The sheet is unlabelled to the eye on purpose; to VoiceOver each
    // bubble is its day and its place along the five ("Sunday 15, 3 of 5"),
    // which is a position on the sheet, not a count of anything.

    /// "Sunday 15": a row's day, as VoiceOver reads it.
    static func spokenDay(_ date: Date, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = calendar.locale ?? .current
        formatter.setLocalizedDateFormatFromTemplate("EEEE")
        let weekday = formatter.string(from: date)
        return weekday + " " + String(calendar.component(.day, from: date))
    }

    /// "Sunday 15, 3 of 5": a bubble, by its day and its place.
    static func spokenBubble(_ date: Date, _ at: Int, calendar: Calendar = .current) -> String {
        "\(spokenDay(date, calendar: calendar)), \(at) of 5"
    }

    /// A day gone by with a page written (build 73): "Thursday 12, go to
    /// this day", a link to that day's page in your book.
    static func spokenGoTo(_ date: Date, calendar: Calendar = .current) -> String {
        "\(spokenDay(date, calendar: calendar)), \(goToDay)"
    }
    static let goToDay = "go to this day"

    /// What a day gone by with no mark reads as.
    static let notMarked = "not marked"

    /// How much ink a mark's square takes at the foot of the sheet: five
    /// neutral shades, lightest to darkest, the same ink throughout, with
    /// no colour that could read as good or bad. None is no ink at all.
    static func shade(_ level: Int?) -> Double {
        guard let level, (1...5).contains(level) else { return 0 }
        return [0.14, 0.30, 0.48, 0.66, 0.86][level - 1]
    }

    /// The one line written at the foot, in the hand.
    static let footLine = "the whole month, one mark a day"

    /// Written under the month's name at the head of the sheet (build 72),
    /// in the hand. A question, not a label: the five bubbles and the
    /// shades under it stay unlabelled.
    static let question = "How was the day?"
    /// The sheet, as VoiceOver names it.
    static let sheetName = "Your days. Only you see them."
    /// A bubble in today's row, after its day and place.
    static let todayHint = "Marks today. On the filled one, takes today's mark back."
    /// The chevrons either side of the month's name.
    static let previousMonth = "Previous month"
    static let nextMonth = "Next month"
    /// The card at the end of the covers (build 72), and the words under it.
    static let daysName = "Your days"
    static let daysLine = "Only you see them"
    static let daysHint = "Opens your month as a calendar"
    /// The cover's five bubbles.
    static let lastFewName = "Your last few days. Only you see them."
    static let lastFewHint = "Opens your month as a calendar"

    /// Everything the sheet and the cover's five bubbles say, on screen or
    /// to VoiceOver, but a day's date and a bubble's place ("3 of 5",
    /// `spokenBubble`), which the tests hold on their own. The unit tests
    /// read every one: no number, no count, no streak, no average, nothing
    /// about how anyone has been.
    static let words: [String] = [
        footLine, question, sheetName, notMarked, goToDay, todayHint, previousMonth, nextMonth,
        daysName, daysLine, daysHint, lastFewName, lastFewHint,
        MonthGrid.photograph, MonthGrid.today, MonthGrid.toCome, MonthGrid.beforeJoined,
        MonthGrid.nothingHere, MonthGrid.wrote, MonthGrid.opensDay, MonthGrid.opensRow,
        MonthGrid.mineName, MonthGrid.oursName, MonthGrid.todaysPage, MonthGrid.showMonth,
        MonthGrid.showMonthHint, MonthGrid.coverHint,
    ]
}

/// A book's month as a calendar (build 90, a product decision: the brief of
/// 2026-11-30, "Merge the mood sheet and a month calendar into one
/// screen"). Seven columns, a cell a day; in your own book a cell carries
/// the day's photograph and its mark, in a circle's the day's photograph
/// and the faces of who wrote. The five bubbles stay the act: today's cell
/// opens today's row. Nothing here counts, totals or reads the month.
enum MonthGrid {
    /// What a cell holds, as far as the rules go.
    struct Cell: Hashable {
        let row: MarkSheet.Row
        /// Before the reader's first day in this book: drawn faint, takes
        /// no tap, and nothing in it.
        let before: Bool
        let photo: Bool
        /// Whose faces are along its foot (a circle's book only).
        let writers: [String]

        /// A day gone by, or today, after the reader's first: one that
        /// opens. Days to come, and days before, don't.
        var opens: Bool { !before && row.when != .future }
    }

    /// The month laid out in weeks of seven, the locale's first weekday
    /// first: nil for the blanks before the 1st and after the last day.
    static func weeks<T>(_ days: [T], first date: Date, calendar: Calendar = .current) -> [[T?]] {
        let weekday = calendar.component(.weekday, from: date)
        let lead = (weekday - calendar.firstWeekday + 7) % 7
        var slots: [T?] = Array(repeating: nil, count: lead) + days.map { Optional($0) }
        while slots.count % 7 != 0 { slots.append(nil) }
        return stride(from: 0, to: slots.count, by: 7).map { Array(slots[$0..<$0 + 7]) }
    }

    /// The weekday letters over the columns, in the same order as `weeks`.
    static func letters(calendar: Calendar = .current) -> [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return (0..<7).map { symbols[(start + $0) % 7] }
    }

    /// The months a book turns to, oldest first: from the month of the
    /// reader's first day in it to this one. `first` is a server day
    /// ("2026-06-11"); missing, only this month.
    static func months(first: String?, now: Date = .now, calendar: Calendar = .current) -> [Date] {
        MarkSheet.months(joined: first.flatMap { LocalDay.date($0, calendar: calendar) }, now: now, calendar: calendar)
    }

    /// "2026-11", as the server names a month.
    static func monthName(_ date: Date, calendar: Calendar = .current) -> String {
        String(LocalDay.text(of: date, calendar: calendar).prefix(7))
    }

    /// The cells of a month: each day with its mark (your own book only),
    /// whether it has a photograph, and who wrote.
    static func cells(
        month date: Date, marks: [String: Int], days: [MonthDay], first: String?,
        now: Date = .now, calendar: Calendar = .current
    ) -> [Cell] {
        let byDay = Dictionary(days.map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })
        return MarkSheet.rows(month: date, marks: marks, now: now, calendar: calendar).map { row in
            let before = first.map { row.day < $0 } ?? false
            let day = before || row.when == .future ? nil : byDay[row.day]
            return Cell(
                row: MarkSheet.Row(day: row.day, date: row.date, level: before ? nil : row.level, when: row.when),
                before: before,
                photo: day?.photoUrl != nil,
                writers: (day?.writers ?? []).map(\.displayName)
            )
        }
    }

    /// What a cell is to VoiceOver (build 100): its day in words and what
    /// is on it, never a count. "the fifteenth of November, a photograph";
    /// "the twelfth of November, a mark"; in a circle's book "the fifteenth
    /// of November, a photograph, Ruby and Sam wrote". Faces are named,
    /// never counted, and a mark is only there or not: its shade is for the
    /// eye, and no place along the five is read out.
    static func spoken(_ cell: Cell, inCircle: Bool, calendar: Calendar = .current) -> String {
        var parts = [DayInWords.date(cell.row.date, calendar: calendar)]
        if cell.row.when == .today { parts.append(today) }
        if cell.before { return (parts + [beforeJoined]).joined(separator: ", ") }
        if cell.row.when == .future { return (parts + [toCome]).joined(separator: ", ") }
        if cell.photo { parts.append(photograph) }
        if inCircle {
            if !cell.writers.isEmpty { parts.append(LandingNews.everyone(cell.writers) + " " + wrote) }
            if !cell.photo && cell.writers.isEmpty { parts.append(nothingHere) }
        } else if cell.row.level != nil {
            parts.append(mark)
        } else if !cell.photo {
            parts.append(nothingHere)
        }
        return parts.joined(separator: ", ")
    }

    /// What a tap on a cell does, read after it.
    /// Where a tap on a cell goes. No day with something in it is inert
    /// (build 90's follow-up): today, the row in your own book and the page
    /// in a circle's; a day gone by, its page where there is one, else its
    /// entry where there's a photograph, else (your own book) its row, to be
    /// read. A day with nothing in it, to come, or before, goes nowhere.
    enum Tap: Equatable { case todaysRow, page, entry, daysRow }

    static func tap(_ cell: Cell, inCircle: Bool, hasPage: Bool) -> Tap? {
        guard cell.opens else { return nil }
        if cell.row.when == .today { return inCircle ? .page : .todaysRow }
        if hasPage || (!cell.photo && !cell.writers.isEmpty) { return .page }
        if cell.photo { return .entry }
        if !inCircle, cell.row.level != nil { return .daysRow }
        return nil
    }

    static func hint(_ cell: Cell, inCircle: Bool, hasPage: Bool) -> String? {
        switch tap(cell, inCircle: inCircle, hasPage: hasPage) {
        case .todaysRow: return opensRow
        case .page: return opensDay
        case .entry: return opensEntry
        case .daysRow: return opensMark
        case nil: return nil
        }
    }

    static let photograph = "a photograph"
    static let mark = "a mark"
    static let today = "today"
    static let toCome = "still to come"
    static let beforeJoined = "before you joined"
    static let nothingHere = "nothing here"
    static let wrote = "wrote"
    static let opensDay = "Opens this day in the book"
    static let opensRow = "Opens today's row, to mark the day"
    static let opensEntry = "Opens the day's photograph"
    static let opensMark = "Shows the day's mark"
    /// The calendar, as VoiceOver names it, in each kind of book.
    static let mineName = "Your month. Only you see the marks."
    static let oursName = "The circle's month"
    /// Beside today's row: the way on to today's page.
    static let todaysPage = "Today's page"
    /// The date over the Journal tab's page, which opens the calendar.
    static let showMonth = "Show the month"
    static let showMonthHint = "Opens this book's month as a calendar"
    /// The month's foot, the book's name (build 99): the way to its cover.
    static let coverHint = "Opens this book's cover"
}
