import XCTest

/// Build 103: the landing's page is as tall as what's on it. The
/// arithmetic of that, which is all `PageFit` is.
final class PageFitTests: XCTestCase {
    private let pitch: CGFloat = 26
    private let top: CGFloat = 27

    /// An empty day: the prompt's line and three more, and the foot.
    func testAnEmptyDayIsFourLines() {
        XCTAssertEqual(PageFit.rows(for: 0, pitch: pitch), 4)
        XCTAssertEqual(PageFit.height(for: 0, top: top, pitch: pitch), top + 4 * pitch + PageFit.foot)
    }

    /// Nothing written, or a line or two, is never shorter than that.
    func testAShortEntryIsNoShorterThanTheEmptyDay() {
        for lines in 0...4 {
            XCTAssertEqual(PageFit.rows(for: CGFloat(lines) * pitch, pitch: pitch), 4, "\(lines) lines")
        }
    }

    /// It grows a line at a time as the entry does.
    func testItGrowsALineAtATime() {
        var last = PageFit.height(for: 4 * pitch, top: top, pitch: pitch)
        for lines in 5...40 {
            let tall = PageFit.height(for: CGFloat(lines) * pitch, top: top, pitch: pitch)
            XCTAssertEqual(tall - last, pitch, accuracy: 0.001, "\(lines) lines")
            last = tall
        }
    }

    /// Never taller than what's on it: under one line of slack, ever.
    func testNeverALineTallerThanItsContents() {
        for content in stride(from: CGFloat(4) * pitch, through: 2000, by: 7.3) {
            let rows = PageFit.rows(for: content, pitch: pitch)
            XCTAssertGreaterThanOrEqual(CGFloat(rows) * pitch, content - 0.5, "\(content)")
            XCTAssertLessThan(CGFloat(rows) * pitch - content, pitch, "\(content)")
        }
    }

    /// A height that lands on a line stays on it: a rounding hair over
    /// doesn't cost a whole empty line.
    func testAHairOverALineIsThatLine() {
        XCTAssertEqual(PageFit.rows(for: 7 * pitch + 0.25, pitch: pitch), 7)
        XCTAssertEqual(PageFit.rows(for: 7 * pitch + 1, pitch: pitch), 8)
    }

    /// Nonsense in is the empty day out, not a crash or a page of no size.
    func testNonsenseIsTheEmptyDay() {
        XCTAssertEqual(PageFit.rows(for: -40, pitch: pitch), 4)
        XCTAssertEqual(PageFit.rows(for: .infinity, pitch: pitch), 4)
        XCTAssertEqual(PageFit.rows(for: .nan, pitch: pitch), 4)
        XCTAssertEqual(PageFit.rows(for: 300, pitch: 0), 4)
        XCTAssertEqual(PageFit.height(rows: 0, top: top, pitch: pitch), top + 4 * pitch + PageFit.foot)
    }

    /// Up to the room there is, and then it scrolls.
    func testItStopsAtTheRoomAndScrolls() {
        let room: CGFloat = 480
        let short = PageFit.height(for: 5 * pitch, top: top, pitch: pitch)
        XCTAssertEqual(PageFit.shown(short, room: room), short)
        XCTAssertFalse(PageFit.scrolls(short, room: room))

        let long = PageFit.height(for: 60 * pitch, top: top, pitch: pitch)
        XCTAssertEqual(PageFit.shown(long, room: room), room)
        XCTAssertTrue(PageFit.scrolls(long, room: room))

        // Exactly the room is not a scroll.
        XCTAssertEqual(PageFit.shown(room, room: room), room)
        XCTAssertFalse(PageFit.scrolls(room, room: room))
        XCTAssertEqual(PageFit.shown(300, room: -10), 0)
    }

    /// Two pages one over the other: each its own height while both fit.
    func testFacingPagesKeepTheirOwnHeightsWhenBothFit() {
        let fit = PageFit.stacked(left: 120, right: 200, room: 500, gap: 13)
        XCTAssertEqual(fit.left, 120)
        XCTAssertEqual(fit.right, 200)
    }

    /// When they don't, the short one keeps its height and the long one
    /// has the rest; two long ones halve the room.
    func testFacingPagesShareTheRoomWhenTheyDoNot() {
        let room: CGFloat = 500, gap: CGFloat = 13
        let shortRight = PageFit.stacked(left: 900, right: 100, room: room, gap: gap)
        XCTAssertEqual(shortRight.right, 100)
        XCTAssertEqual(shortRight.left, room - gap - 100)

        let shortLeft = PageFit.stacked(left: 100, right: 900, room: room, gap: gap)
        XCTAssertEqual(shortLeft.left, 100)
        XCTAssertEqual(shortLeft.right, room - gap - 100)

        let both = PageFit.stacked(left: 900, right: 700, room: room, gap: gap)
        XCTAssertEqual(both.left, both.right)
        XCTAssertLessThanOrEqual(both.left + gap + both.right, room)
    }

    /// Whatever the two are, together they never pass the room.
    func testFacingPagesNeverPassTheRoom() {
        let room: CGFloat = 430, gap: CGFloat = 13
        for left in stride(from: CGFloat(60), through: 900, by: 37) {
            for right in stride(from: CGFloat(60), through: 900, by: 41) {
                let fit = PageFit.stacked(left: left, right: right, room: room, gap: gap)
                XCTAssertLessThanOrEqual(fit.left + gap + fit.right, room + 0.001, "\(left), \(right)")
                XCTAssertLessThanOrEqual(fit.left, left)
                XCTAssertLessThanOrEqual(fit.right, right)
                XCTAssertGreaterThan(fit.left, 0)
                XCTAssertGreaterThan(fit.right, 0)
            }
        }
    }

    /// A page with nobody facing it has the room to itself.
    func testOnePageAloneHasTheRoom() {
        let alone = PageFit.stacked(left: 900, right: 0, room: 500, gap: 13)
        XCTAssertEqual(alone.left, 500)
        XCTAssertEqual(alone.right, 0)
        let short = PageFit.stacked(left: 140, right: 0, room: 500, gap: 13)
        XCTAssertEqual(short.left, 140)
    }
}
