import XCTest

/// Build 87: photos on a page are placed, not gridded. Compiled with
/// `PagePlacement.swift`.
final class PagePlacementTests: XCTestCase {
    private let band = CGSize(width: 320, height: 220)

    func testTheBandIsWholeLinesAndLeavesRoomForWords() {
        let pitch: CGFloat = 30
        let height = PagePlacement.band(width: 320, area: 600, pitch: pitch)
        XCTAssertGreaterThan(height, 0)
        XCTAssertEqual(height.truncatingRemainder(dividingBy: pitch), 0)
        XCTAssertLessThanOrEqual(height, 600 - 3 * pitch)
        // Never taller than the column is wide, near enough.
        XCTAssertLessThanOrEqual(height, 320 * 0.78 + pitch)
    }

    func testNoBandWhereThereIsNoRoomForAPhoto() {
        XCTAssertEqual(PagePlacement.band(width: 320, area: 120, pitch: 30), 0)
        XCTAssertEqual(PagePlacement.band(width: 0, area: 600, pitch: 30), 0)
    }

    func testOnePhotoFitsAndSitsOffTheMiddle() {
        let frames = PagePlacement.frames(aspects: [0.75], in: band, flip: false)
        XCTAssertEqual(frames.count, 1)
        let frame = frames[0]
        XCTAssertTrue(CGRect(origin: .zero, size: band).contains(frame))
        XCTAssertNotEqual(frame.midX, band.width / 2, accuracy: 1)
    }

    func testTwoPhotosAreDifferentSizesOverlapAndFit() {
        for aspects: [CGFloat] in [[0.75, 0.75], [1.5, 0.75], [0.75, 1.5], [2.5, 2.5]] {
            let frames = PagePlacement.frames(aspects: aspects, in: band, flip: false)
            XCTAssertEqual(frames.count, 2)
            let page = CGRect(origin: .zero, size: band).insetBy(dx: -0.5, dy: -0.5)
            XCTAssertTrue(frames.allSatisfy { page.contains($0) }, "\(aspects)")
            // Not a grid: one larger than the other, the smaller lower,
            // their edges overlapping.
            XCTAssertGreaterThan(frames[0].height, frames[1].height * 1.2)
            XCTAssertGreaterThan(frames[1].minY, frames[0].minY)
            XCTAssertTrue(frames[0].intersects(frames[1]), "\(aspects)")
        }
    }

    func testFlippingMirrorsThePlacement() {
        let plain = PagePlacement.frames(aspects: [0.75, 1.33], in: band, flip: false)
        let flipped = PagePlacement.frames(aspects: [0.75, 1.33], in: band, flip: true)
        for (a, b) in zip(plain, flipped) {
            XCTAssertEqual(a.minX, band.width - b.maxX, accuracy: 0.001)
            XCTAssertEqual(a.minY, b.minY, accuracy: 0.001)
        }
    }

    func testAPageIsPlacedTheSameWayEveryTime() {
        XCTAssertEqual(PagePlacement.flips("page-1"), PagePlacement.flips("page-1"))
        let ids = (0..<20).map { "page-\($0)" }
        XCTAssertEqual(Set(ids.map(PagePlacement.flips)).count, 2)
    }

    func testAThirdIsNeverPlaced() {
        XCTAssertEqual(PagePlacement.frames(aspects: [1, 1, 1], in: band, flip: false).count, 2)
        XCTAssertTrue(PagePlacement.frames(aspects: [], in: band, flip: false).isEmpty)
    }
}
