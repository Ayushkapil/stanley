import SwiftUI
import UIKit

/// The palette's tokens, as the design system has them (build 98): the
/// Quiet Warmth design system's `tokens.json` of 2 December 2026, which is
/// the source of truth for every colour in the app. The light palette
/// moved from warm cream to a cool white (a Rhodia pad in a blue-grey
/// room), dark cooled to match, and the second pen is violet.
///
/// Every colour the app's own chrome and paper are drawn in comes from
/// here; `TextTone`, `Atmosphere.Palette.plain`, `PagePaper` and
/// `BookPaper` are names for these. What isn't here on purpose: Rain
/// (a look the system doesn't have), a person's own colours (their
/// mention tone, a letter's stock, a sticky note), the highlighter, and
/// the system's own status colours.
///
/// `CoverField` (Foundation only, for its tests) keeps its own copies of
/// the few it needs, named after these.
enum Tokens {
    /// A token's two values, by day and by night.
    struct Pair {
        let light: UInt32
        let dark: UInt32
        var lightAlpha: CGFloat = 1
        var darkAlpha: CGFloat = 1

        func value(dark isDark: Bool) -> UInt32 { isDark ? dark : light }

        /// As the room has it.
        var ui: UIColor {
            UIColor { $0.userInterfaceStyle == .dark ? resolved(dark: true) : resolved(dark: false) }
        }
        var color: Color { Color(ui) }

        /// In a room said outright.
        func resolved(dark isDark: Bool) -> UIColor {
            Tokens.rgb(isDark ? dark : light, alpha: isDark ? darkAlpha : lightAlpha)
        }
        func color(dark isDark: Bool) -> Color { Color(resolved(dark: isDark)) }
    }

    // MARK: surfaces

    /// The room: behind every screen that isn't the photo gallery.
    static let surfacePaper = Pair(light: 0xEFF1F4, dark: 0x0D0F13)
    /// A sheet of paper: journal pages, letters, the mood sheet.
    static let surfacePage = Pair(light: 0xFCFCFE, dark: 0x15171C)
    /// The ground behind photographs; pure black at night.
    static let surfaceSunk = Pair(light: 0xDEE0E4, dark: 0x000000)

    // MARK: ink

    /// Primary text, and the dark fills that read as ink.
    static let ink = Pair(light: 0x21242C, dark: 0xE9EBF0)
    /// Secondary text, dates, captions, page numbers, placeholders.
    static let inkMuted = Pair(light: 0x656972, dark: 0xA3A7B2)
    /// Marks, never words: deliberately below 4.5:1.
    static let inkFaint = Pair(light: 0xA9ADB6, dark: 0x666A74)

    // MARK: lines and glass

    /// Rules and dividers on paper: rgba(80,84,96,0.18), white at 0.12.
    static let hairline = Pair(light: 0x505460, dark: 0xFFFFFF, lightAlpha: 0.18, darkAlpha: 0.12)
    /// The fill of floating chrome: rgba(252,253,255,0.55), white at 0.08.
    static let glassFill = Pair(light: 0xFCFDFF, dark: 0xFFFFFF, lightAlpha: 0.55, darkAlpha: 0.08)
    /// Glass's 0.5pt inset stroke: white at 0.92, at 0.16.
    static let glassEdge = Pair(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.92, darkAlpha: 0.16)

    // MARK: the covers, the pens, the kept mark

    /// A journal's field when it has no photo yet.
    static let boardDefault = Pair(light: 0x4E5668, dark: 0x5A6176)
    static let penBlack = Pair(light: 0x1A1C22, dark: 0xE7E9EE)
    static let penViolet = Pair(light: 0x75679C, dark: 0xA99ED1)
    static let penRed = Pair(light: 0xB55A4B, dark: 0xD9765F)
    /// The filled heart; the only saturated colour the chrome uses.
    static let signalKept = Pair(light: 0xB55A4B, dark: 0xD07E6C)

    // MARK: the page's stack

    /// The sheet directly beneath the page, the second, the third.
    static let stack1 = Pair(light: 0xF1F2F6, dark: 0x1C1F25)
    static let stack2 = Pair(light: 0xE3E5EB, dark: 0x23262E)
    static let stack3 = Pair(light: 0xD3D6DD, dark: 0x2B2F38)
    /// The page block's two stripes down the outer edge.
    static let edgeLight = Pair(light: 0xFDFDFF, dark: 0x3A3F4A)
    static let edgeDark = Pair(light: 0xD5D8DF, dark: 0x15171C)

    // MARK: paper stocks (build 99)

    /// A book's paper (build 99): each book is a different stock, so the
    /// paper changing under the thumb says which book it is, with no label.
    /// Rhodia is the page and stack above; Ledger is a green-tinted ledger
    /// sheet, Laid a cream laid sheet. Every page passes 4.5:1 for ink,
    /// ink-muted and both pens in both rooms (the red pen, the closest, at
    /// 4.51 on Ledger and 4.53 on Laid by day), so the tint is in the edge
    /// and the sheets under the page more than in the page itself.
    struct Stock: Equatable, Hashable, Sendable {
        let name: String
        let page: Pair
        let stack1: Pair
        let stack2: Pair
        let stack3: Pair
        let edgeLight: Pair
        let edgeDark: Pair

        static func == (a: Stock, b: Stock) -> Bool { a.name == b.name }
        func hash(into hasher: inout Hasher) { hasher.combine(name) }
    }

    static let rhodia = Stock(
        name: "rhodia", page: surfacePage, stack1: stack1, stack2: stack2, stack3: stack3,
        edgeLight: edgeLight, edgeDark: edgeDark
    )
    static let ledger = Stock(
        name: "ledger",
        page: Pair(light: 0xF4FFF2, dark: 0x131A15),
        stack1: Pair(light: 0xE9F3E7, dark: 0x1A221C),
        stack2: Pair(light: 0xDAE6D8, dark: 0x212A23),
        stack3: Pair(light: 0xC9D7C7, dark: 0x29342B),
        edgeLight: Pair(light: 0xF9FFF8, dark: 0x384639),
        edgeDark: Pair(light: 0xCAD8C8, dark: 0x131A15)
    )
    static let laid = Stock(
        name: "laid",
        page: Pair(light: 0xFFFDEB, dark: 0x1B1814),
        stack1: Pair(light: 0xF6F1DE, dark: 0x221E19),
        stack2: Pair(light: 0xEAE3CC, dark: 0x2A251F),
        stack3: Pair(light: 0xDCD3B9, dark: 0x332D26),
        edgeLight: Pair(light: 0xFFFEF5, dark: 0x474035),
        edgeDark: Pair(light: 0xDDD4BB, dark: 0x1B1814)
    )
    static let stocks = [rhodia, ledger, laid]

    /// The stock of the book at `index` of `count` on the shelf: in turn,
    /// and never the same as either neighbour when the shelf wraps round.
    static func stock(at index: Int, of count: Int) -> Stock {
        var choice = index % 3
        if count > 1, index == count - 1, count % 3 == 1 {
            // The last book wraps round to the first (Rhodia): not the same.
            choice = (index - 1) % 3 == 1 ? 2 : 1
        }
        return stocks[choice]
    }

    // MARK: shadows (one value, both rooms)

    /// A CSS box-shadow, as Core Graphics can draw it: the caster inset by
    /// `spread` (negative) on every side.
    struct Shadow {
        let y: CGFloat
        let blur: CGFloat
        let spread: CGFloat
        let rgb: UInt32
        let alpha: CGFloat
        var ui: UIColor { Tokens.rgb(rgb, alpha: alpha) }
        var color: Color { Color(ui) }
    }

    /// The page on its stack: 0 14px 26px -16px rgba(26,30,40,0.60).
    static let shadowStack = Shadow(y: 14, blur: 26, spread: -16, rgb: 0x1A1E28, alpha: 0.60)
    /// A card: 0 26px 50px -24px rgba(26,30,40,0.78).
    static let shadowCard = Shadow(y: 26, blur: 50, spread: -24, rgb: 0x1A1E28, alpha: 0.78)
    /// Glass (by day only): 0 6px 18px -8px rgba(50,54,64,0.45).
    static let shadowGlass = Shadow(y: 6, blur: 18, spread: -8, rgb: 0x323640, alpha: 0.45)
    /// A photo on paper: 0 2px 5px rgba(50,54,64,0.20).
    static let shadowPhoto = Shadow(y: 2, blur: 5, spread: 0, rgb: 0x323640, alpha: 0.20)

    static func rgb(_ hex: UInt32, alpha: CGFloat = 1) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha
        )
    }
}
