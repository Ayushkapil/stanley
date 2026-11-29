import XCTest

/// The two books are separate (build 87): your own holds only the pages
/// you've kept to yourself; a circle's shared journal holds only the pages
/// shared in it; and turning through either never comes into the other.
final class ShelfTests: XCTestCase {
    private func page(_ id: String, _ day: String, shared: Bool?, circle: String? = nil, to: String? = nil) -> DayPage {
        DayPage(
            id: id, day: day, body: "words of \(id)", ink: "black", runs: nil,
            shared: shared, circleId: circle, circleName: circle == nil ? nil : "Third Floor",
            recipient: to.map { UserBrief(id: $0, displayName: "Ruby", avatarUrl: nil) },
            createdAt: .now, updatedAt: .now
        )
    }

    /// What `GET /me/journal` sends: every page you wrote, each saying
    /// whether and where it's shared.
    private var written: [DayPage] {
        [
            page("p1", "2026-11-20", shared: false),
            page("c1", "2026-11-21", shared: true, circle: "circle"),
            page("p2", "2026-11-22", shared: nil),
            page("o1", "2026-11-23", shared: true, circle: "circle", to: "ruby"),
            page("p3", "2026-11-24", shared: false),
            page("c2", "2026-11-25", shared: true, circle: "circle"),
        ]
    }

    /// What `GET /circles/{id}/journal` sends: your shared pages and
    /// others', as spreads, and a page for one person.
    private func sharedDays() throws -> [SharedDay] {
        func shared(_ id: String, _ day: String, mine: Bool, to: Bool = false) -> String {
            """
            {"id": "\(id)", "day": "\(day)", "body": "w", "ink": "black", "runs": null,
             "writer": {"id": "\(mine ? "me" : "sam")", "display_name": "\(mine ? "Me" : "Sam")", "avatar_url": null},
             "mine": \(mine), "hearted": false, "hearts": null,
             "to": \(to ? #"{"id": "ruby", "display_name": "Ruby", "avatar_url": null}"# : "null")}
            """
        }
        let json = """
        [
          {"day": "2026-11-21", "spreads": [{"left": \(shared("c1", "2026-11-21", mine: true)), "right": \(shared("x1", "2026-11-21", mine: false))}], "singles": []},
          {"day": "2026-11-23", "spreads": [], "singles": [\(shared("o1", "2026-11-23", mine: true, to: true))]},
          {"day": "2026-11-25", "spreads": [{"left": \(shared("c2", "2026-11-25", mine: true)), "right": null}], "singles": []}
        ]
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode([SharedDay].self, from: Data(json.utf8))
    }

    func testYourOwnBookHoldsOnlyPrivatePages() {
        XCTAssertEqual(Shelf.mine(written).map(\.id), ["p1", "p2", "p3"])
    }

    func testACirclesPageNeverAppearsInYourOwnBook() throws {
        let mine = Set(Shelf.mine(written).map(\.id))
        let ours = Set(Shelf.ours(try sharedDays()))
        XCTAssertTrue(mine.isDisjoint(with: ours))
        // Shared with the whole circle or with one person in it: either
        // way it's the circle's book's, not yours.
        for id in ["c1", "c2", "o1"] { XCTAssertFalse(mine.contains(id), id) }
    }

    func testAPrivatePageNeverAppearsInTheCirclesBook() throws {
        let ours = Shelf.ours(try sharedDays())
        XCTAssertEqual(ours, ["c1", "x1", "o1", "c2"])
        for id in ["p1", "p2", "p3"] { XCTAssertFalse(ours.contains(id), id) }
    }

    func testTheAnswerSheetLeadsOnlyToDaysInYourOwnBook() {
        XCTAssertEqual(Shelf.writtenDays(written), ["2026-11-20", "2026-11-22", "2026-11-24"])
    }

    /// Turning back from the last page of each book, one page at a time,
    /// until there's no page before: every page come upon is that book's,
    /// and the turn stops at its first page rather than going on into the
    /// other's.
    func testTurningBackThroughEitherBookNeverCrossesIntoTheOther() throws {
        let mine = Shelf.mine(written).map(\.id)
        let ours = Shelf.ours(try sharedDays())
        for (book, other) in [(mine, ours), (ours, mine)] {
            var at = book.count - 1
            var seen = [book[at]]
            while let back = Shelf.turn(from: at, by: -1, count: book.count) {
                at = back
                seen.append(book[at])
            }
            XCTAssertEqual(at, 0)
            XCTAssertEqual(seen, book.reversed())
            XCTAssertTrue(Set(seen).isDisjoint(with: other))
            // And on, from the last page: nothing after it either.
            XCTAssertNil(Shelf.turn(from: book.count - 1, by: 1, count: book.count))
        }
    }

    // MARK: a page a day in each book (build 87)

    /// Writing a shared page never stops a private one the same day: each
    /// book has its own page of the day, and finding one never finds the
    /// other's.
    func testADayHasAPageInEachBook() {
        let today = [
            page("shared", "2026-11-29", shared: true, circle: "circle"),
            page("private", "2026-11-29", shared: false),
            page("other", "2026-11-29", shared: true, circle: "elsewhere", to: "ruby"),
        ]
        XCTAssertEqual(Shelf.page(on: "2026-11-29", in: nil, of: today)?.id, "private")
        XCTAssertEqual(Shelf.page(on: "2026-11-29", in: "circle", of: today)?.id, "shared")
        XCTAssertEqual(Shelf.page(on: "2026-11-29", in: "elsewhere", of: today)?.id, "other")
        XCTAssertNil(Shelf.page(on: "2026-11-28", in: nil, of: today))
        XCTAssertEqual(Shelf.writtenDays(today), ["2026-11-29"])
        // Only the shared page written: your own book's day is still free.
        XCTAssertNil(Shelf.page(on: "2026-11-29", in: nil, of: [today[0]]))
    }

    // MARK: the question days are the circle's (build 87)

    private func questionDays() throws -> QuestionDaysPage {
        let json = """
        {"days": [{"circle": {"id": "circle", "name": "Third Floor"},
                   "question": {"id": "q1", "day": "2026-11-27", "text": "What did you hear today?"},
                   "answers": [{"id": "a1", "author": {"id": "sam", "display_name": "Sam", "avatar_url": null},
                                "body": "rain", "created_at": "2026-11-27T10:00:00Z"}]},
                  {"circle": {"id": "elsewhere", "name": "Home"},
                   "question": {"id": "q2", "day": "2026-11-27", "text": "What did you eat?"},
                   "answers": [{"id": "a2", "author": {"id": "kim", "display_name": "Kim", "avatar_url": null},
                                "body": "soup", "created_at": "2026-11-27T10:00:00Z"}]}],
         "pending": [{"circle": {"id": "circle", "name": "Third Floor"},
                      "question": {"id": "q3", "day": "2026-11-29", "text": "What made you laugh?"},
                      "answer": {"id": "a3", "author": {"id": "me", "display_name": "Me", "avatar_url": null},
                                 "body": "the cat", "created_at": "2026-11-29T10:00:00Z"}}],
         "next_cursor": null}
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(QuestionDaysPage.self, from: Data(json.utf8))
    }

    func testADayYouveAnsweredDecodesWithOnlyYourAnswer() throws {
        let page = try questionDays()
        XCTAssertEqual(page.pending?.count, 1)
        XCTAssertEqual(page.pending?.first?.answer.body, "the cat")
        XCTAssertTrue(page.days.allSatisfy { !$0.isPending })
        // A server before build 87 sends no `pending`.
        let old = #"{"days": [], "next_cursor": null}"#
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        XCTAssertNil(try decoder.decode(QuestionDaysPage.self, from: Data(old.utf8)).pending)
    }

    /// Question days are pages of the circle's book, the circle on screen's
    /// only, and never of your own; one waiting shows your answer alone.
    func testQuestionDaysAreInTheCirclesBookNotYourOwn() throws {
        let days = Shelf.questionDays(try questionDays())
        XCTAssertEqual(days.map(\.question.id), ["q3", "q1", "q2"])

        let ours = Shelf.questions(days, in: "circle")
        XCTAssertEqual(Set(ours.map(\.question.id)), ["q1", "q3"])
        XCTAssertFalse(ours.contains { $0.circle.id == "elsewhere" })
        let waiting = try XCTUnwrap(ours.first { $0.question.id == "q3" })
        XCTAssertTrue(waiting.isPending)
        XCTAssertEqual(waiting.answers.map(\.body), ["the cat"])
        // No circle on screen: no circle's book, and no question pages.
        XCTAssertTrue(Shelf.questions(days, in: nil).isEmpty)
    }

    /// A day that revealed between two loads isn't shown twice, waiting
    /// and opened: the opened one is the day.
    func testADayThatOpenedIsntAlsoWaiting() throws {
        let json = """
        {"days": [{"circle": {"id": "circle", "name": "Third Floor"},
                   "question": {"id": "q3", "day": "2026-11-29", "text": "What made you laugh?"},
                   "answers": []}],
         "pending": [{"circle": {"id": "circle", "name": "Third Floor"},
                      "question": {"id": "q3", "day": "2026-11-29", "text": "What made you laugh?"},
                      "answer": {"id": "a3", "author": {"id": "me", "display_name": "Me", "avatar_url": null},
                                 "body": "the cat", "created_at": "2026-11-29T10:00:00Z"}}],
         "next_cursor": null}
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601
        let days = Shelf.questionDays(try decoder.decode(QuestionDaysPage.self, from: Data(json.utf8)))
        XCTAssertEqual(days.count, 1)
        XCTAssertFalse(days[0].isPending)
    }
}
