import XCTest

/// Build 87: a page has weight. Compiled with `PageWeight.swift`.
final class PageWeightTests: XCTestCase {
    private let width: CGFloat = 390

    func testThePaperRunsBehindTheFingerAndCatchesUp() {
        // One frame: closer, not there.
        let frame = PageWeight.follow(0, toward: -100, dt: 1.0 / 60)
        XCTAssertLessThan(frame, 0)
        XCTAssertGreaterThan(frame, -100)
        // A quarter of a second later it's as good as there.
        var shown: CGFloat = 0
        for _ in 0..<15 { shown = PageWeight.follow(shown, toward: -100, dt: 1.0 / 60) }
        XCTAssertEqual(shown, -100, accuracy: 0.5)
        // A frame of no time moves nothing.
        XCTAssertEqual(PageWeight.follow(12, toward: 80, dt: 0), 12)
    }

    func testTheEndsGiveALittleAndNoMore() {
        let small = PageWeight.resisted(40, width: width)
        let large = PageWeight.resisted(400, width: width)
        let huge = PageWeight.resisted(4000, width: width)
        // It gives: something, less than pulled, more the harder it's pulled.
        XCTAssertGreaterThan(small, 0)
        XCTAssertLessThan(small, 40)
        XCTAssertLessThan(large, 400)
        XCTAssertGreaterThan(large, small)
        XCTAssertGreaterThan(huge, large)
        // Never past half the page, however hard.
        XCTAssertLessThan(huge, width / 2)
        // The same either way.
        XCTAssertEqual(PageWeight.resisted(-400, width: width), -large)
        XCTAssertEqual(PageWeight.resisted(0, width: width), 0)
    }

    func testAShortDragSettlesBackAndAFlickTurns() {
        let settle = { (offset: CGFloat, velocity: CGFloat) in
            PageWeight.settle(offset: offset, velocity: velocity, width: self.width, hasNext: true, hasPrevious: true)
        }
        XCTAssertEqual(settle(-40, 0), 0)
        XCTAssertEqual(settle(40, 0), 0)
        // Past halfway, it goes.
        XCTAssertEqual(settle(-220, 0), -1)
        XCTAssertEqual(settle(220, 0), 1)
        // A short drag thrown hard goes too: it carries.
        XCTAssertEqual(settle(-40, -900), -1)
        XCTAssertEqual(settle(40, 900), 1)
        // Past halfway but thrown back: it comes back.
        XCTAssertEqual(settle(-220, 900), 0)
    }

    func testTheFirstAndLastPageNeverTurnPastTheBook() {
        XCTAssertEqual(PageWeight.settle(offset: -300, velocity: -2000, width: width, hasNext: false, hasPrevious: true), 0)
        XCTAssertEqual(PageWeight.settle(offset: 300, velocity: 2000, width: width, hasNext: true, hasPrevious: false), 0)
    }

    func testTheThrowIsHandedToTheSpringWithinReason() {
        // 600 pt/s with 300 pt to go: two lengths a second.
        XCTAssertEqual(PageWeight.springVelocity(-600, from: -90, to: -390), 2, accuracy: 0.0001)
        XCTAssertEqual(PageWeight.springVelocity(-99_999, from: -380, to: -390), 40)
        XCTAssertEqual(PageWeight.springVelocity(500, from: 0, to: 0.5), 0)
    }

    func testTheSpringIsTheDesignSystems() {
        XCTAssertEqual(PageWeight.stiffness, 194.9, accuracy: 0.1)
        XCTAssertEqual(PageWeight.dampingCoefficient, 22.9, accuracy: 0.1)
    }
}
