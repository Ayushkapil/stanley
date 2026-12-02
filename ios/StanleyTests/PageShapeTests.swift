import UIKit
import XCTest

/// Build 93: the shapes a blank page can be begun in. A shape is plain
/// headings and the lines under them, and nothing is kept of which shape
/// it was. Compiled with `Models.swift` and `PageMarks.swift`.
final class PageShapeTests: XCTestCase {
    private let fontSize: CGFloat = 19
    private let pitch: CGFloat = 28

    private func text(_ shape: PageShape) -> NSAttributedString {
        PageText.build(
            shape.pieces(ink: .violet), photos: [], fontSize: fontSize, pitch: pitch, width: 300, most: 600,
            url: { _ in nil }, includeUnplaced: false, seed: "2026-12-01"
        )
    }

    func testOfferedInTheBriefsOrderWithTheBlankPageLast() {
        XCTAssertEqual(PageShape.allCases.map(\.title), [
            "Three things", "What happened / how it felt", "A letter to someone", "Nothing in particular",
        ])
    }

    func testNothingInParticularPutsNothingOnThePage() {
        XCTAssertTrue(PageShape.nothing.pieces(ink: .black).isEmpty)
        XCTAssertEqual(PageShape.nothing.caret, 0)
    }

    /// Headings and the breaks between them: no bold, no highlight, no
    /// photo, and every heading's words on a line of their own.
    func testHeadingsAndNothingElse() {
        for shape in PageShape.allCases where shape != .nothing {
            let pieces = shape.pieces(ink: .violet)
            var headings: [String] = []
            for piece in pieces {
                guard let words = piece.words else { return XCTFail("\(shape): a photo") }
                XCTAssertEqual(words.ink, Ink.violet.rawValue)
                XCTAssertFalse(words.bold, "\(shape)")
                XCTAssertFalse(words.highlight, "\(shape)")
                if words.heading {
                    XCTAssertFalse(words.text.contains("\n"), "\(shape): a heading over its line's end")
                    headings.append(words.text)
                } else {
                    XCTAssertEqual(words.text, "\n", "\(shape): words that aren't a heading")
                }
            }
            XCTAssertEqual(headings, shape.headings)
        }
    }

    /// What's kept is the headings: the same pieces any page with headings
    /// sends, no field for a shape, and no heading that names one.
    func testNothingKeptSaysWhichShape() {
        for shape in PageShape.allCases where shape != .nothing {
            let kept = PagePiece.canonical(shape.pieces(ink: .black))
            for piece in kept {
                XCTAssertTrue(Set(piece.json.keys).isSubset(of: ["ink", "text", "h"]), "\(shape): \(piece.json.keys)")
            }
            let body = PagePiece.text(kept).lowercased()
            XCTAssertFalse(body.contains(shape.title.lowercased()), "\(shape) names itself")
            XCTAssertFalse(body.contains(shape.rawValue.lowercased()), "\(shape) names itself")
        }
    }

    /// Laid in the editor and read back, a shape is the headings it put
    /// down: the same as if they'd been written and marked by hand.
    func testReadBackAsItWasLaid() {
        for shape in PageShape.allCases where shape != .nothing {
            let read = PageText.pieces(of: text(shape), pen: .black)
            XCTAssertEqual(PagePiece.canonical(read), PagePiece.canonical(shape.pieces(ink: .violet)), "\(shape)")
        }
    }

    /// The cursor goes on the empty line under the first heading, where
    /// the writing starts; a letter's after "Dear ", on the heading's line.
    func testTheCursorWhereTheWritingStarts() {
        for shape in PageShape.allCases where shape != .nothing {
            let laid = text(shape)
            let ns = laid.string as NSString
            XCTAssertLessThanOrEqual(shape.caret, ns.length)
            if shape == .letter {
                XCTAssertEqual(shape.caret, ns.length)
                XCTAssertNotNil(laid.attribute(.pageHeading, at: shape.caret - 1, effectiveRange: nil))
            } else {
                XCTAssertEqual(ns.character(at: shape.caret - 1), 0x0A, "\(shape)")
                XCTAssertEqual(ns.character(at: shape.caret), 0x0A, "\(shape): the line isn't empty")
                XCTAssertEqual(ns.substring(to: shape.caret - 1), shape.headings[0])
            }
        }
    }
}
