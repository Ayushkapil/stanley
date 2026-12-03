import XCTest

/// A book's month as a calendar (build 90): weeks of seven from the
/// locale's first weekday; a cell holds a photograph, a mark, both or
/// neither; only today and days gone by after the reader's first open; it
/// never turns back before that first day; and what VoiceOver reads is the
/// date and what the day holds, never a count.
final class MonthGridTests: XCTestCase {
    private func english(_ zone: String, firstWeekday: Int = 1) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        calendar.locale = Locale(identifier: "en_US")
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    private func at(_ month: Int, _ day: Int, _ hour: Int = 12, in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    private func photo(_ day: String, writers: [String]? = nil) -> MonthDay {
        MonthDay(
            day: day, photoId: "p-\(day)", photoUrl: "/blobs/\(day)",
            writers: writers?.map { UserBrief(id: $0, displayName: $0, avatarUrl: nil) }
        )
    }

    // MARK: the grid

    func testNovember2026StartsOnASundayInASundayFirstWeek() {
        let us = english("America/New_York")
        let first = at(11, 1, in: us)
        let weeks = MonthGrid.weeks(Array(1...30), first: first, calendar: us)
        XCTAssertEqual(weeks.first?.first ?? nil, 1)
        XCTAssertTrue(weeks.allSatisfy { $0.count == 7 })
        XCTAssertEqual(weeks.count, 5)
        XCTAssertEqual(weeks.flatMap { $0 }.compactMap { $0 }, Array(1...30))
    }

    func testAMondayFirstWeekLeadsWithSixBlanksBeforeASunday() {
        let europe = english("Europe/London", firstWeekday: 2)
        let weeks = MonthGrid.weeks(Array(1...30), first: at(11, 1, in: europe), calendar: europe)
        XCTAssertEqual(weeks[0].prefix(6).filter { $0 == nil }.count, 6)
        XCTAssertEqual(weeks[0][6], 1)
        XCTAssertEqual(weeks.count, 6)
        XCTAssertEqual(MonthGrid.letters(calendar: europe).first, "M")
        XCTAssertEqual(MonthGrid.letters(calendar: english("America/New_York")).first, "S")
    }

    // MARK: what a cell holds

    func testACellHoldsAPhotoAMarkBothOrNeitherAndTheFutureHoldsNothing() {
        let us = english("America/New_York")
        let now = at(11, 15, 20, in: us)
        let cells = MonthGrid.cells(
            month: now,
            marks: ["2026-11-10": 2, "2026-11-12": 4, "2026-11-20": 5],
            days: [photo("2026-11-11"), photo("2026-11-12"), photo("2026-11-20")],
            first: "2026-11-01", now: now, calendar: us
        )
        func cell(_ day: Int) -> MonthGrid.Cell { cells[day - 1] }
        XCTAssertEqual(cells.count, 30)
        XCTAssertEqual(cell(10).row.level, 2); XCTAssertFalse(cell(10).photo)
        XCTAssertNil(cell(11).row.level); XCTAssertTrue(cell(11).photo)
        XCTAssertEqual(cell(12).row.level, 4); XCTAssertTrue(cell(12).photo)
        XCTAssertNil(cell(13).row.level); XCTAssertFalse(cell(13).photo)
        // A day to come carries nothing, even if something says otherwise.
        XCTAssertNil(cell(20).row.level); XCTAssertFalse(cell(20).photo)
        XCTAssertFalse(cell(20).opens)
        XCTAssertTrue(cell(15).opens)
        XCTAssertEqual(cell(15).row.when, .today)
        XCTAssertTrue(cell(14).opens)
    }

    func testDaysBeforeYouJoinedHoldNothingAndDontOpen() {
        let us = english("America/New_York")
        let now = at(11, 15, 20, in: us)
        let cells = MonthGrid.cells(
            month: now, marks: ["2026-11-03": 3], days: [photo("2026-11-04")],
            first: "2026-11-05", now: now, calendar: us
        )
        XCTAssertTrue(cells[2].before); XCTAssertNil(cells[2].row.level); XCTAssertFalse(cells[2].opens)
        XCTAssertTrue(cells[3].before); XCTAssertFalse(cells[3].photo)
        XCTAssertFalse(cells[4].before); XCTAssertTrue(cells[4].opens)
    }

    func testTodayIsThePhonesOwnDay() {
        // 8 PM on the 15th in Indianapolis is the 16th in UTC.
        let indy = english("America/Indiana/Indianapolis")
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let now = utc.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 1))!
        let cells = MonthGrid.cells(month: now, marks: [:], days: [], first: nil, now: now, calendar: indy)
        XCTAssertEqual(cells.filter { $0.row.when == .today }.map(\.row.day), ["2026-11-15"])
        XCTAssertFalse(cells[15].opens)
    }

    // MARK: how far back

    func testTheCalendarTurnsBackToTheFirstDayAndNoFurther() {
        let us = english("America/New_York")
        let now = at(11, 15, in: us)
        let months = MonthGrid.months(first: "2026-08-20", now: now, calendar: us)
        XCTAssertEqual(months.map { MonthGrid.monthName($0, calendar: us) }, ["2026-08", "2026-09", "2026-10", "2026-11"])
        XCTAssertEqual(MonthGrid.months(first: nil, now: now, calendar: us).count, 1)
        XCTAssertEqual(MonthGrid.months(first: "2027-01-01", now: now, calendar: us).count, 1)
    }

    // MARK: VoiceOver

    func testACellReadsItsDateAndWhatItHolds() {
        let us = english("America/New_York")
        let now = at(11, 20, 20, in: us)
        let cells = MonthGrid.cells(
            month: now, marks: ["2026-11-15": 3], days: [photo("2026-11-15")],
            first: "2026-11-01", now: now, calendar: us
        )
        XCTAssertEqual(MonthGrid.spoken(cells[14], inCircle: false, calendar: us), "the fifteenth of November, a photograph, a mark")
        XCTAssertEqual(MonthGrid.spoken(cells[11], inCircle: false, calendar: us), "the twelfth of November, nothing here")
        XCTAssertEqual(MonthGrid.spoken(cells[19], inCircle: false, calendar: us), "the twentieth of November, today, nothing here")
        XCTAssertEqual(MonthGrid.spoken(cells[21], inCircle: false, calendar: us), "the twenty-second of November, still to come")
        XCTAssertEqual(MonthGrid.hint(cells[19], inCircle: false, hasPage: false), MonthGrid.opensRow)
        XCTAssertEqual(MonthGrid.hint(cells[14], inCircle: false, hasPage: true), MonthGrid.opensDay)
        XCTAssertEqual(MonthGrid.hint(cells[14], inCircle: false, hasPage: false), MonthGrid.opensEntry)
        XCTAssertNil(MonthGrid.hint(cells[21], inCircle: false, hasPage: false))
    }

    func testACirclesCellNamesWhoWroteAndNeverHowMany() {
        let us = english("America/New_York")
        let now = at(11, 20, 20, in: us)
        let cells = MonthGrid.cells(
            month: now, marks: ["2026-11-15": 3],
            days: [photo("2026-11-15", writers: ["Ruby", "Sam"]),
                   MonthDay(day: "2026-11-16", photoId: nil, photoUrl: nil, writers: [UserBrief(id: "r", displayName: "Ruby", avatarUrl: nil)])],
            first: "2026-11-01", now: now, calendar: us
        )
        XCTAssertEqual(MonthGrid.spoken(cells[14], inCircle: true, calendar: us), "the fifteenth of November, a photograph, Ruby and Sam wrote")
        XCTAssertEqual(MonthGrid.spoken(cells[15], inCircle: true, calendar: us), "the sixteenth of November, Ruby wrote")
        XCTAssertEqual(MonthGrid.spoken(cells[16], inCircle: true, calendar: us), "the seventeenth of November, nothing here")
        // A circle's month carries no mark, even one of your own.
        XCTAssertFalse(MonthGrid.spoken(cells[14], inCircle: true, calendar: us).contains("mark"))
        XCTAssertEqual(MonthGrid.hint(cells[19], inCircle: true, hasPage: false), MonthGrid.opensDay)
    }

    // MARK: no day with something in it is inert

    func testEveryDayWithSomethingInItOpensSomething() {
        let us = english("America/New_York")
        let now = at(11, 20, 20, in: us)
        let mine = MonthGrid.cells(
            month: now, marks: ["2026-11-10": 2, "2026-11-15": 3], days: [photo("2026-11-15"), photo("2026-11-12")],
            first: "2026-11-01", now: now, calendar: us
        )
        // A photograph and no page: the day's entry. With a page: the page.
        XCTAssertEqual(MonthGrid.tap(mine[11], inCircle: false, hasPage: false), .entry)
        XCTAssertEqual(MonthGrid.tap(mine[14], inCircle: false, hasPage: false), .entry)
        XCTAssertEqual(MonthGrid.tap(mine[14], inCircle: false, hasPage: true), .page)
        // A mark alone: that day's row, to be read.
        XCTAssertEqual(MonthGrid.tap(mine[9], inCircle: false, hasPage: false), .daysRow)
        XCTAssertEqual(MonthGrid.tap(mine[8], inCircle: false, hasPage: true), .page)
        // Nothing in it, still to come: nowhere. Today: the row.
        XCTAssertNil(MonthGrid.tap(mine[8], inCircle: false, hasPage: false))
        XCTAssertNil(MonthGrid.tap(mine[21], inCircle: false, hasPage: true))
        XCTAssertEqual(MonthGrid.tap(mine[19], inCircle: false, hasPage: false), .todaysRow)

        let ours = MonthGrid.cells(
            month: now, marks: ["2026-11-10": 2],
            days: [photo("2026-11-15"),
                   MonthDay(day: "2026-11-16", photoId: nil, photoUrl: nil, writers: [UserBrief(id: "r", displayName: "Ruby", avatarUrl: nil)])],
            first: "2026-11-01", now: now, calendar: us
        )
        XCTAssertEqual(MonthGrid.tap(ours[14], inCircle: true, hasPage: false), .entry)
        XCTAssertEqual(MonthGrid.tap(ours[15], inCircle: true, hasPage: false), .page)
        // A circle's month carries no mark, so a marked day there is empty.
        XCTAssertNil(MonthGrid.tap(ours[9], inCircle: true, hasPage: false))
        XCTAssertEqual(MonthGrid.tap(ours[19], inCircle: true, hasPage: false), .page)
    }

    func testNothingSpokenIsANumber() {
        let us = english("America/New_York")
        let now = at(11, 30, 20, in: us)
        let marks = Dictionary(uniqueKeysWithValues: (1...29).map { (String(format: "2026-11-%02d", $0), ($0 % 5) + 1) })
        let cells = MonthGrid.cells(month: now, marks: marks, days: [photo("2026-11-15", writers: ["Ruby"])],
                                    first: "2026-11-01", now: now, calendar: us)
        for cell in cells {
            for inCircle in [false, true] {
                var line = MonthGrid.spoken(cell, inCircle: inCircle, calendar: us)
                // Build 100: the day is in words, so nothing spoken is a number.
                XCTAssertNil(line.rangeOfCharacter(from: .decimalDigits), line)
                XCTAssertFalse(line.contains("of 5"), line)
            }
        }
    }

    func testTheCalendarsWordsCountNothingAndJudgeNothing() {
        let refused = ["streak", "average", "count", "total", "in a row", "trend", "best", "worst", "good", "bad",
                       "mood", "score", "missed", "keep it up", "you've been", "%", "people", "entries"]
        let words = [
            MonthGrid.photograph, MonthGrid.today, MonthGrid.toCome, MonthGrid.beforeJoined, MonthGrid.nothingHere,
            MonthGrid.mark, MonthGrid.wrote, MonthGrid.opensDay, MonthGrid.opensRow, MonthGrid.mineName, MonthGrid.oursName,
            MonthGrid.todaysPage, MonthGrid.showMonth, MonthGrid.showMonthHint, MonthGrid.coverHint,
        ] + RestWords.words + CoverDetailWords.words   // build 99: the landing, the cover
        for line in words {
            XCTAssertNil(line.rangeOfCharacter(from: .decimalDigits), line)
            for word in refused { XCTAssertFalse(line.lowercased().contains(word), "\(line) says \(word)") }
        }
    }
}
