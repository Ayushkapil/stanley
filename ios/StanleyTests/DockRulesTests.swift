import XCTest

/// The flat dock's arithmetic (build 103): it lies where the system's bar
/// did, measured on the iPhone 17 Pro and both of the Duo's displays.
final class DockRulesTests: XCTestCase {
    private let phone = CGRect(x: 0, y: 0, width: 402, height: 874)
    private let pill = CGRect(x: 21, y: 791, width: 360, height: 62)
    private let phoneButtons = [25, 93, 162, 231, 300].map { CGRect(x: $0, y: 795, width: 77, height: 54) }

    private let cover = CGRect(x: 0, y: 0, width: 466, height: 678)
    private let side = CGRect(x: 394, y: 392, width: 48, height: 262)
    private let sideButtons = [394, 444, 494, 544, 594].map { CGRect(x: 396, y: $0, width: 44, height: 58) }

    func testAlongTheFootItIsTheFullWidthToTheBottom() {
        let frame = DockRules.frame(bar: pill, window: phone)
        XCTAssertEqual(frame, CGRect(x: 0, y: 791, width: 402, height: 83))
    }

    func testDownTheSideItIsTheBarItself() {
        XCTAssertTrue(DockRules.vertical(side))
        XCTAssertEqual(DockRules.frame(bar: side, window: cover), side)
    }

    func testTheSystemsTwoSetsOfButtonsAreOneSetOfSlots() {
        let slots = DockRules.slots(buttons: phoneButtons + phoneButtons, bar: pill, count: 5)
        XCTAssertEqual(slots, phoneButtons)
    }

    func testSlotsComeInOrderHoweverTheyArrive() {
        let slots = DockRules.slots(buttons: sideButtons.reversed(), bar: side, count: 5)
        XCTAssertEqual(slots, sideButtons)
    }

    func testTheWrongNumberOfButtonsDividesTheBarEvenly() {
        let slots = DockRules.slots(buttons: Array(phoneButtons.prefix(3)), bar: pill, count: 5)
        XCTAssertEqual(slots.count, 5)
        XCTAssertEqual(slots.first?.minX, 25)
        XCTAssertEqual(slots.last?.maxX ?? 0, 377, accuracy: 0.001)
        for (left, right) in zip(slots, slots.dropFirst()) {
            XCTAssertEqual(left.maxX, right.minX, accuracy: 0.001)
            XCTAssertEqual(left.width, right.width, accuracy: 0.001)
        }
    }

    func testNoButtonsDownTheSideDividesItDownwards() {
        let slots = DockRules.slots(buttons: [], bar: side, count: 5)
        XCTAssertEqual(slots.count, 5)
        for (upper, lower) in zip(slots, slots.dropFirst()) {
            XCTAssertEqual(upper.maxY, lower.minY, accuracy: 0.001)
            XCTAssertEqual(upper.minX, lower.minX)
        }
    }

    func testABarOffTheScreenIsNoDock() {
        let gone = pill.offsetBy(dx: 0, dy: 400)
        XCTAssertNil(DockRules.metrics(bar: gone, buttons: phoneButtons, window: phone, count: 5))
        XCTAssertNil(DockRules.metrics(bar: .zero, buttons: [], window: phone, count: 5))
    }

    func testThePhonesDockNamesItsTabsAndTheSideDockDoesNot() throws {
        let foot = try XCTUnwrap(DockRules.metrics(bar: pill, buttons: phoneButtons, window: phone, count: 5))
        XCTAssertFalse(foot.vertical)
        XCTAssertEqual(DockRules.words(foot), .under)
        let down = try XCTUnwrap(DockRules.metrics(bar: side, buttons: sideButtons, window: cover, count: 5))
        XCTAssertTrue(down.vertical)
        XCTAssertEqual(DockRules.words(down), DockRules.Words.none)
    }

    func testAShortBarAlongTheFootPutsTheNamesBeside() throws {
        let low = CGRect(x: 200, y: 338, width: 474, height: 48)
        let buttons = (0..<5).map { CGRect(x: 204 + 93 * CGFloat($0), y: 342, width: 93, height: 40) }
        let wide = CGRect(x: 0, y: 0, width: 874, height: 402)
        let metrics = try XCTUnwrap(DockRules.metrics(bar: low, buttons: buttons, window: wide, count: 5))
        XCTAssertEqual(DockRules.words(metrics), .beside)
        XCTAssertEqual(metrics.frame, CGRect(x: 0, y: 338, width: 874, height: 64))
    }

    func testAShortNarrowBarHasMarksAlone() throws {
        let low = CGRect(x: 100, y: 338, width: 208, height: 48)
        let buttons = (0..<5).map { CGRect(x: 104 + 40 * CGFloat($0), y: 342, width: 40, height: 40) }
        let small = CGRect(x: 0, y: 0, width: 408, height: 402)
        let metrics = try XCTUnwrap(DockRules.metrics(bar: low, buttons: buttons, window: small, count: 5))
        XCTAssertEqual(DockRules.words(metrics), DockRules.Words.none)
    }

    func testEverySlotIsInsideTheDock() throws {
        for (bar, buttons, window) in [(pill, phoneButtons, phone), (side, sideButtons, cover)] {
            let metrics = try XCTUnwrap(DockRules.metrics(bar: bar, buttons: buttons, window: window, count: 5))
            for slot in metrics.slots { XCTAssertTrue(metrics.frame.contains(slot)) }
        }
    }
}
