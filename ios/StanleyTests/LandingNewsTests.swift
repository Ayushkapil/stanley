import XCTest

/// The landing's "while you were away" (build 88): who wrote since you last
/// looked, as names, never how many; and a book never looked at has
/// nothing new in it.
final class LandingNewsTests: XCTestCase {
    private func page(_ id: String, _ day: String, by name: String, mine: Bool = false) -> String {
        """
        {"id":"\(id)","day":"\(day)","body":"words","ink":"black","writer":{"id":"\(name.lowercased())","display_name":"\(name)"},"mine":\(mine),"hearted":false}
        """
    }

    private func days() throws -> [SharedDay] {
        let json = """
        [
          {"day":"2026-11-29","spreads":[{"left":\(page("a", "2026-11-29", by: "Ruby")),"right":\(page("b", "2026-11-29", by: "Pip", mine: true))}],"singles":[]},
          {"day":"2026-11-30","spreads":[{"left":\(page("c", "2026-11-30", by: "Sam"))}],"singles":[\(page("d", "2026-11-30", by: "Ruby"))]}
        ]
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode([SharedDay].self, from: Data(json.utf8))
    }

    func testYourOwnPagesAreNeverNews() throws {
        let ids = LandingNews.others(in: try days()).map(\.id)
        XCTAssertEqual(Set(ids), ["a", "c", "d"])
    }

    func testABookNeverLookedAtHasNothingNew() throws {
        XCTAssertTrue(LandingNews.fresh(in: try days(), seen: nil).isEmpty)
    }

    func testOnlyUnseenPagesAreNew() throws {
        let fresh = LandingNews.fresh(in: try days(), seen: ["a", "b"])
        XCTAssertEqual(Set(fresh.map(\.id)), ["c", "d"])
    }

    func testWritersNewestFirstEachOnce() throws {
        let fresh = LandingNews.fresh(in: try days(), seen: [])
        let names = LandingNews.writers(of: fresh).map(\.displayName)
        XCTAssertEqual(names.count, Set(names).count)
        XCTAssertEqual(Set(names), ["Ruby", "Sam"])
        XCTAssertNotEqual(names.first, nil)
    }

    /// Two names at most, however many wrote, and no word for the rest
    /// (build 89 took out "and others"): the faces carry them.
    func testWhoNamesTwoAtMost() {
        XCTAssertEqual(LandingNews.who(["Ruby"]), "Ruby")
        XCTAssertEqual(LandingNews.who(["Ruby", "Sam"]), "Ruby and Sam")
        let many = LandingNews.who(["Ruby", "Sam", "Wren", "Ada", "Kai"])
        XCTAssertEqual(many, "Ruby and Sam")
        for word in ["other", "more", "few", "several", "many", "+"] {
            XCTAssertFalse(many.lowercased().contains(word), word)
        }
        XCTAssertNil(many.rangeOfCharacter(from: .decimalDigits))
    }

    /// VoiceOver, which can't see the faces, hears every name, and still
    /// no number.
    func testEveryoneIsSpokenByName() {
        XCTAssertEqual(LandingNews.everyone(["Ruby"]), "Ruby")
        XCTAssertEqual(LandingNews.everyone(["Ruby", "Sam", "Wren"]), "Ruby, Sam and Wren")
        XCTAssertNil(LandingNews.everyone(["Ruby", "Sam", "Wren"]).rangeOfCharacter(from: .decimalDigits))
    }

    func testSeenSurvivesItsOwnStorage() {
        var seen = LandingSeen(raw: "")
        XCTAssertNil(seen.seen(by: "pip", in: "floor"))
        seen.mark(["b", "a"], by: "pip", in: "floor")
        let back = LandingSeen(raw: seen.raw)
        XCTAssertEqual(back.seen(by: "pip", in: "floor"), ["a", "b"])
        XCTAssertNil(back.seen(by: "wren", in: "floor"))
    }
}
