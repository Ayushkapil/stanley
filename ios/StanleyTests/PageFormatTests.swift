import UIKit
import XCTest

/// Build 91: a page's words with their marks and photos, as the editor holds
/// them (an attributed string, counted in UTF-16), as the phone sends them
/// (pieces) and as the server keeps them (plain words and ranges counted in
/// Unicode scalars). The pages are `PageFormatCases.json`, the same file the
/// server's `tests/test_page_format.py` saves and reads back, so both sides
/// are held to the same characters. Compiled with `Models.swift` and
/// `PageMarks.swift`.
///
/// Strings are compared scalar by scalar throughout: Swift's `==` on
/// `String` treats a composed and a decomposed accent as equal, which is
/// exactly the difference these tests are for.
final class PageFormatTests: XCTestCase {
    private struct Case {
        let name: String
        let written: [PagePiece]
        let pieces: [PagePiece]
        let piecesJSON: [[String: Any]]
        let body: String
        /// Kind, start, end (scalars), and the characters it covers.
        let marks: [(String, Int, Int, String)]
        /// Photo name to its offset (scalars) and the characters before it.
        let photos: [String: (Int, String)]
    }

    private lazy var cases: [Case] = {
        let url = Bundle(for: PageFormatTests.self).url(forResource: "PageFormatCases", withExtension: "json")!
        let data = try! Data(contentsOf: url)
        let root = try! JSONSerialization.jsonObject(with: data) as! [String: Any]
        return (root["cases"] as! [[String: Any]]).map { c in
            func decoded(_ key: String) -> [PagePiece] {
                let raw = try! JSONSerialization.data(withJSONObject: c[key]!)
                return try! JSONDecoder().decode([PagePiece].self, from: raw)
            }
            return Case(
                name: c["name"] as! String,
                written: decoded("written"),
                pieces: decoded("pieces"),
                piecesJSON: c["pieces"] as! [[String: Any]],
                body: c["body"] as! String,
                marks: (c["marks"] as! [[Any]]).map { ($0[0] as! String, $0[1] as! Int, $0[2] as! Int, $0[3] as! String) },
                photos: (c["photos"] as! [String: [Any]]).mapValues { ($0[0] as! Int, $0[1] as! String) }
            )
        }
    }()

    // MARK: Helpers

    /// A piece as something that compares scalar by scalar.
    private func shape(_ pieces: [PagePiece]) -> [String] {
        pieces.map { piece in
            switch piece {
            case .photo(let id): return "photo \(id)"
            case .words(let w):
                let scalars = w.text.unicodeScalars.map { String($0.value, radix: 16) }.joined(separator: " ")
                return "\(w.ink) b\(w.bold ? 1 : 0) hl\(w.highlight ? 1 : 0) h\(w.heading ? 1 : 0) log:\(w.log?.rawValue ?? "-") [\(scalars)]"
            }
        }
    }

    private func scalars(_ s: String) -> [UInt32] { s.unicodeScalars.map(\.value) }

    /// A photo for each name in a case, so the editor has something to set.
    private func photos(_ c: Case) -> [PagePhoto] {
        c.photos.keys.sorted().map { PagePhoto(id: $0, url: "", width: 300, height: 400, turn: 0) }
    }

    /// The page as the editor holds it: words in their marks, each photo
    /// an attachment on a line of its own (with the breaks put in for it).
    private func editor(_ pieces: [PagePiece], _ c: Case) -> NSAttributedString {
        PageText.build(
            pieces, photos: photos(c), fontSize: 19, pitch: 30, width: 320, most: 300,
            url: { _ in nil }, includeUnplaced: true, seed: "2026-11-30"
        )
    }

    /// What the phone sends from what the editor holds.
    private func saved(_ text: NSAttributedString) -> [PagePiece] {
        PagePiece.canonical(PageText.pieces(of: text, pen: .black))
    }

    // MARK: Tests

    func testTheFixtureHasTheCharactersItIsFor() {
        let all = cases.map(\.body).joined()
        XCTAssertTrue(all.unicodeScalars.contains { $0.value == 0x1F327 }, "an emoji")
        XCTAssertTrue(all.unicodeScalars.contains { $0.value == 0xFE0F }, "its variation selector")
        XCTAssertTrue(all.unicodeScalars.contains { $0.value == 0x0307 }, "a combining mark that stays combining")
        XCTAssertTrue(all.unicodeScalars.contains { $0.value == 0x200D }, "a zero-width joiner")
        XCTAssertTrue(cases.contains { c in c.written.contains { $0.words?.text.unicodeScalars.contains { $0.value == 0x0301 } ?? false } },
                      "an accent written decomposed")
        // Scalars count each page differently from UTF-16, or from characters,
        // or both (a combining accent is one character of two scalars, all in
        // UTF-16's first plane), which is why the phone sends pieces and never
        // offsets.
        for c in cases {
            let n = c.body.unicodeScalars.count
            XCTAssertTrue(n != c.body.utf16.count || n != c.body.count, c.name)
        }
        XCTAssertTrue(cases.contains { $0.body.unicodeScalars.count != $0.body.utf16.count }, "UTF-16 differs")
        XCTAssertTrue(cases.contains { $0.body.unicodeScalars.count != $0.body.count }, "characters differ")
    }

    func testThePiecesCodeExactlyAsTheServerSendsThem() throws {
        for c in cases {
            let data = try JSONEncoder().encode(c.pieces)
            let back = try JSONSerialization.jsonObject(with: data) as! [[String: Any]]
            XCTAssertEqual(back.count, c.piecesJSON.count, c.name)
            for (a, b) in zip(back, c.piecesJSON) {
                XCTAssertEqual(Set(a.keys), Set(b.keys), c.name)
                if let t = a["text"] as? String, let u = b["text"] as? String {
                    XCTAssertEqual(scalars(t), scalars(u), c.name)
                }
                XCTAssertEqual(a["photo"] as? String, b["photo"] as? String, c.name)
                XCTAssertEqual(a["ink"] as? String, b["ink"] as? String, c.name)
            }
            XCTAssertEqual(shape(try JSONDecoder().decode([PagePiece].self, from: data)), shape(c.pieces), c.name)
        }
    }

    /// What's written, decomposed accent and all, is sent as the server
    /// will keep it: composed, alike neighbours joined.
    func testWhatIsWrittenIsSentInTheServersForm() {
        for c in cases {
            XCTAssertEqual(shape(PagePiece.canonical(c.written)), shape(c.pieces), c.name)
            XCTAssertEqual(shape(PagePiece.canonical(c.pieces)), shape(c.pieces), c.name)
        }
    }

    /// The editor counts in UTF-16 and cuts its words at its attributes; what
    /// it saves is the same pieces, never a surrogate or a joiner astray.
    func testTheEditorSavesThePiecesItWasGiven() {
        for c in cases {
            XCTAssertEqual(shape(saved(editor(c.pieces, c))), shape(c.pieces), c.name)
            XCTAssertEqual(shape(saved(editor(c.written, c))), shape(c.pieces), c.name)
        }
    }

    /// Counted in scalars, as the server counts, the pieces the phone saves
    /// put every mark and every photo over the very characters the server
    /// keeps them over.
    func testMarksAndPhotosLandOverTheSameCharacters() {
        for c in cases {
            let pieces = saved(editor(c.written, c))
            var body: [UInt32] = []
            var marks: [(String, Int, Int)] = []
            var photoAt: [String: Int] = [:]
            for piece in pieces {
                switch piece {
                case .photo(let id): photoAt[id] = body.count
                case .words(let w):
                    let s = scalars(w.text)
                    for (on, kind) in [(w.heading, "h"), (w.bold, "b"), (w.highlight, "hl")] where on {
                        marks.append((kind, body.count, body.count + s.count))
                    }
                    // Build 96: a logging mark is the line's, so the pieces
                    // the phone saves already hold it to whole lines.
                    if let log = w.log { marks.append((log.rawValue, body.count, body.count + s.count)) }
                    body += s
                }
            }
            XCTAssertEqual(body, scalars(c.body), c.name)
            // Same-kind ranges that touch are one, as the server keeps them
            // (a mark carried across two pieces cut by another mark).
            var joined: [(String, Int, Int)] = []
            for m in marks.sorted(by: { ($0.0, $0.1) < ($1.0, $1.1) }) {
                if let last = joined.last, last.0 == m.0, last.2 >= m.1 {
                    joined[joined.count - 1].2 = max(last.2, m.2)
                } else {
                    joined.append(m)
                }
            }
            marks = joined
            marks.sort { ($0.1, $0.0) < ($1.1, $1.0) }
            XCTAssertEqual(marks.map { "\($0.0) \($0.1) \($0.2)" }, c.marks.map { "\($0.0) \($0.1) \($0.2)" }, c.name)
            for (kind, start, end, covered) in c.marks {
                XCTAssertEqual(Array(body[start..<end]), scalars(covered), "\(c.name): \(kind)")
            }
            for (name, (offset, before)) in c.photos {
                XCTAssertEqual(photoAt[name], offset, "\(c.name): \(name)")
                XCTAssertEqual(Array(body[..<offset].suffix(before.unicodeScalars.count)), scalars(before), "\(c.name): \(name)")
            }
        }
    }

    /// The server's pieces (the fixture's `pieces` are what it sends back,
    /// `test_page_format.py` holds it to that) are taken as the page, opened
    /// in the editor and saved untouched: nothing changes, twice over.
    func testARoundTripChangesNothing() {
        for c in cases {
            let laid = PagePiece.laid(c.pieces, body: c.body, stretches: [], photos: photos(c))
            XCTAssertEqual(shape(laid), shape(c.pieces), "\(c.name): the server's pieces are the page")
            let once = saved(editor(laid, c))
            let twice = saved(editor(once, c))
            XCTAssertEqual(shape(once), shape(c.pieces), c.name)
            XCTAssertEqual(shape(twice), shape(c.pieces), c.name)
            XCTAssertEqual(scalars(PagePiece.text(twice)), scalars(c.body), c.name)
        }
    }
}
