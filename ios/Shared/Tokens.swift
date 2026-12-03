import SwiftUI
import UIKit

/// The palette's tokens, as the design system has them (build 100): the
/// Quiet Warmth design system's `tokens.json` of 3 December 2026, which is
/// the source of truth for every colour in the app. Build 100 took the
/// palette's own hue out: near white and near black, no cream, no blue
/// cast. The room takes what colour it has from the circle's own
/// photographs, far out of focus (`RoomImage`), and chrome is glass over
/// it. "Chrome floats. Nothing else is a surface." The paper stocks and
/// the page's stack (builds 96 to 99) are gone.
///
/// Every colour the app's own chrome is drawn in comes from here;
/// `TextTone`, `Atmosphere.Palette.plain`, and `Room` are
/// names for these. What isn't here on purpose: Rain (a look the system
/// doesn't have), a person's own colours (their mention tone, a letter's
/// stock, a sticky note), the highlighter, and the system's own status
/// colours.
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

    // MARK: the room

    /// The room: behind every screen that isn't the photo gallery.
    static let room = Pair(light: 0xF5F5F6, dark: 0x121214)
    /// The ground behind photographs; pure black at night.
    static let surfaceSunk = Pair(light: 0xE6E6E8, dark: 0x000000)

    // MARK: ink

    /// Primary text, and the dark fills that read as ink.
    static let ink = Pair(light: 0x222326, dark: 0xEAEAEC)
    /// Secondary text, dates, captions, page numbers, placeholders.
    static let inkMuted = Pair(light: 0x6B6C70, dark: 0xA2A3A7)
    /// `inkMuted` under Increase Contrast.
    static let inkMutedContrast = Pair(light: 0x55565A, dark: 0xC2C3C7)
    /// The small tracked capitals: names, times, the day's date.
    static let inkStrongSmall = Pair(light: 0x595B61, dark: 0xB4B5B9)
    /// Marks, never words: deliberately below 4.5:1.
    static let inkFaint = Pair(light: 0xA8A9AD, dark: 0x66676B)

    // MARK: lines and glass

    /// Rules and dividers: rgba(34,35,38,0.14), white at 0.12.
    static let hairline = Pair(light: 0x222326, dark: 0xFFFFFF, lightAlpha: 0.14, darkAlpha: 0.12)
    /// The fill of floating chrome: white at 0.56, at 0.10.
    static let glassFill = Pair(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.56, darkAlpha: 0.10)
    /// Glass's 0.5pt inset stroke: white at 0.95, at 0.18.
    static let glassEdge = Pair(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.95, darkAlpha: 0.18)
    /// The edge under Increase Contrast: full.
    static let glassEdgeContrast = Pair(light: 0xFFFFFF, dark: 0xFFFFFF)
    /// Glass under Reduce Transparency: opaque, with a hairline.
    static let glassOpaque = Pair(light: 0xFBFBFC, dark: 0x1E1E21)

    // MARK: the cover's two paper objects

    /// The page block's sheets at the cover's fore edge, and nothing else.
    static let sheetWhite = Pair(light: 0xFFFFFF, dark: 0x1A1A1D)
    /// The page block's shaded ends.
    static let pageBlockShade = Pair(light: 0xE6E7EA, dark: 0x2A2A2E)
    /// The ribbon held at today, and its cut foot.
    static let ribbon = Pair(light: 0xC9CBD1, dark: 0x5C5E64)
    static let ribbonFoot = Pair(light: 0xA8ABB3, dark: 0x45474C)

    // MARK: the covers, the pens, the kept mark

    /// A journal's field when it has no photo yet.
    static let boardDefault = Pair(light: 0x5A5B60, dark: 0x626368)
    static let penBlack = Pair(light: 0x1A1B1E, dark: 0xE8E8EA)
    static let penViolet = Pair(light: 0x75679C, dark: 0xA99ED1)
    static let penRed = Pair(light: 0xA9503F, dark: 0xD9765F)
    /// The filled heart; the only saturated colour the chrome uses.
    static let signalKept = Pair(light: 0xB55A4B, dark: 0xD07E6C)
    /// Under white numerals on a photograph: rgba(20,21,24,0.62).
    static let scrim = Pair(light: 0x141518, dark: 0x141518, lightAlpha: 0.62, darkAlpha: 0.62)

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

    /// A card: 0 26px 50px -24px rgba(20,21,24,0.60).
    static let shadowCard = Shadow(y: 26, blur: 50, spread: -24, rgb: 0x141518, alpha: 0.60)
    /// Glass (by day only): 0 6px 18px -8px rgba(34,35,38,0.40).
    static let shadowGlass = Shadow(y: 6, blur: 18, spread: -8, rgb: 0x222326, alpha: 0.40)
    /// A photograph laid on the room: 0 10px 22px -12px rgba(34,35,38,0.45).
    static let shadowPhoto = Shadow(y: 10, blur: 22, spread: -12, rgb: 0x222326, alpha: 0.45)

    static func rgb(_ hex: UInt32, alpha: CGFloat = 1) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha
        )
    }
}
