import UIKit
import XCTest

/// The Journal's e-ink palette (build 102). The brief's own conditions,
/// held as tests so they can't drift back:
///
/// - every ink passes 4.5:1 on the page, in both rooms;
/// - pure black and pure white appear nowhere (an e-ink panel can make
///   neither, and that is most of why it looks the way it does);
/// - nothing is translucent, so Reduce Transparency changes nothing;
/// - the page is found by the room being a step darker and by a 1px edge
///   line, not by elevation;
/// - the three pens differ in lightness as well as hue, so a page's ink
///   is still told apart with no colour at all.
///
/// The measured numbers are written out in `docs/eink-build102/contrast.txt`.
final class EInkTests: XCTestCase {

    // MARK: the palette, as the app resolves it

    private struct Swatch {
        let name: String
        let pair: Tokens.Pair
    }

    /// Every colour `EInk` declares. A new one has to be added here, which
    /// is the point: it then has to pass the rules below.
    private let palette: [Swatch] = [
        .init(name: "room", pair: EInk.room),
        .init(name: "page", pair: EInk.page),
        .init(name: "page edge", pair: EInk.pageEdge),
        .init(name: "rule", pair: EInk.rule),
        .init(name: "hairline", pair: EInk.hairline),
        .init(name: "ink", pair: EInk.ink),
        .init(name: "ink-muted", pair: EInk.inkMuted),
        .init(name: "ink-faint", pair: EInk.inkFaint),
        .init(name: "pen black", pair: EInk.penBlack),
        .init(name: "pen violet", pair: EInk.penViolet),
        .init(name: "pen red", pair: EInk.penRed),
    ]

    /// What is written on a page: it must be legible on the page.
    private var inks: [Swatch] {
        palette.filter { ["ink", "ink-muted", "ink-faint", "pen black", "pen violet", "pen red"].contains($0.name) }
    }

    private let pens = ["pen black", "pen violet", "pen red"]
    private let rooms: [(name: String, dark: Bool)] = [("light", false), ("dark", true)]

    // MARK: measuring

    private func rgba(_ pair: Tokens.Pair, dark: Bool) -> (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
        var (r, g, b, a) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
        pair.resolved(dark: dark).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b, a)
    }

    private func luminance(_ pair: Tokens.Pair, dark: Bool) -> CGFloat {
        let c = rgba(pair, dark: dark)
        func lin(_ v: CGFloat) -> CGFloat { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
    }

    private func contrast(_ a: Tokens.Pair, _ b: Tokens.Pair, dark: Bool) -> CGFloat {
        let (la, lb) = (luminance(a, dark: dark), luminance(b, dark: dark))
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    // MARK: the rules

    /// 4.5:1 on the page, every ink, both rooms. ink-faint is the
    /// lightest allowed and only just clears it (4.69:1 by day, 5.04:1 by
    /// night), which is why nothing lighter exists.
    func testEveryInkIsLegibleOnThePage() {
        for room in rooms {
            for ink in inks {
                let ratio = contrast(ink.pair, EInk.page, dark: room.dark)
                XCTAssertGreaterThanOrEqual(
                    ratio, 4.5,
                    "\(ink.name) on the page in the \(room.name) room is \(ratio):1"
                )
            }
        }
    }

    /// The room is not the page, so text that strays onto it must be
    /// darker than ink-faint: ink-faint on the room is 4.24:1 and fails.
    /// Kept as a test so the reason is on the record and nobody "fixes"
    /// the room to match the page.
    func testInkFaintBelongsOnThePageAndNotOnTheRoom() {
        XCTAssertLessThan(contrast(EInk.inkFaint, EInk.room, dark: false), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(EInk.inkMuted, EInk.room, dark: false), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(EInk.inkMuted, EInk.room, dark: true), 4.5)
    }

    /// Neither end of the range. An e-ink panel's darkest is a dark grey
    /// and its lightest a light grey; the palette says so.
    func testNoPureBlackAndNoPureWhite() {
        for room in rooms {
            for swatch in palette {
                let c = rgba(swatch.pair, dark: room.dark)
                for (channel, value) in [("red", c.r), ("green", c.g), ("blue", c.b)] {
                    XCTAssertGreaterThan(
                        value, 0,
                        "\(swatch.name) in the \(room.name) room has \(channel) at pure black"
                    )
                    XCTAssertLessThan(
                        value, 1,
                        "\(swatch.name) in the \(room.name) room has \(channel) at pure white"
                    )
                }
            }
        }
    }

    /// Nothing translucent: no glass, no wash, no material. With every
    /// fill opaque, Reduce Transparency has nothing to change.
    func testNothingIsTranslucent() {
        for room in rooms {
            for swatch in palette {
                XCTAssertEqual(
                    rgba(swatch.pair, dark: room.dark).a, 1, accuracy: 0.0001,
                    "\(swatch.name) in the \(room.name) room is not opaque"
                )
            }
        }
    }

    /// Near-grey, all of it: the three pens differ in hue, but never far
    /// enough from grey to read as colour.
    func testThePaletteIsNearGrey() {
        for room in rooms {
            for swatch in palette {
                let c = rgba(swatch.pair, dark: room.dark)
                let spread = max(c.r, c.g, c.b) - min(c.r, c.g, c.b)
                // 0.25, because the brief's own pen red by night
                // (#C89A8E) is 0.227 off grey and is the widest thing
                // in the palette. Anything wider than that is a colour,
                // not a near-grey, and does not belong on this screen.
                XCTAssertLessThanOrEqual(
                    spread, 0.25,
                    "\(swatch.name) in the \(room.name) room is \(spread) off grey"
                )
            }
        }
    }

    /// How the page is found, with no shadow anywhere: the room is a step
    /// darker than the page in both rooms, and the page carries an edge
    /// line that stands off its own paper — away from the page, not
    /// always downward: dark by day, light by night, since by night the
    /// page is already nearly the darkest thing there is. If either
    /// stopped being true the page would vanish into the room, and the
    /// answer is still not elevation.
    func testThePageIsFoundWithoutAShadow() {
        for room in rooms {
            XCTAssertLessThan(
                luminance(EInk.room, dark: room.dark), luminance(EInk.page, dark: room.dark),
                "the \(room.name) room is not darker than the page"
            )
            let edgeLum = luminance(EInk.pageEdge, dark: room.dark)
            let pageLum = luminance(EInk.page, dark: room.dark)
            if room.dark {
                XCTAssertGreaterThan(
                    edgeLum, pageLum,
                    "the page's edge line is not lighter than the night page"
                )
                XCTAssertGreaterThan(
                    edgeLum, luminance(EInk.room, dark: true),
                    "the page's edge line is not lighter than the night room"
                )
            } else {
                XCTAssertLessThan(
                    edgeLum, pageLum,
                    "the page's edge line is not darker than the daylight page"
                )
                XCTAssertLessThan(
                    edgeLum, luminance(EInk.room, dark: false),
                    "the page's edge line is not darker than the daylight room"
                )
            }
            // Visible, but not a border that reads as a frame.
            let edge = contrast(EInk.pageEdge, EInk.page, dark: room.dark)
            XCTAssertGreaterThan(edge, 1.2, "the page's edge line is invisible in the \(room.name) room")
            XCTAssertLessThan(edge, 2.0, "the page's edge line reads as a frame in the \(room.name) room")
        }
    }

    /// Told apart without colour: each pair of pens is apart in
    /// luminance, so the page's ink survives a greyscale display, colour
    /// blindness, and Increase Contrast.
    func testTheThreePensDifferInLightnessAndNotOnlyInHue() {
        for room in rooms {
            let measured = pens.map { name -> (String, CGFloat) in
                let pair = palette.first { $0.name == name }!.pair
                return (name, luminance(pair, dark: room.dark))
            }
            for i in measured.indices.dropLast() {
                for j in measured.indices where j > i {
                    let apart = abs(measured[i].1 - measured[j].1)
                    XCTAssertGreaterThan(
                        apart, 0.02,
                        "\(measured[i].0) and \(measured[j].0) are \(apart) apart in the \(room.name) room"
                    )
                }
            }
        }
    }

    /// E-ink screens are rectangles.
    func testNothingIsRoundedPastFourPoints() {
        XCTAssertLessThanOrEqual(EInk.corner, 4)
        XCTAssertLessThanOrEqual(EInk.pageCorner, EInk.corner)
        XCTAssertEqual(EInk.line, 1)
    }
}
