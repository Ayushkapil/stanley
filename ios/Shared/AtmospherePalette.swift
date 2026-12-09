import SwiftUI
import UIKit

/// The atmosphere: the room Stanley is in. Since the Quiet Warmth pass
/// (build 44) there are two palettes and three looks. The plain one is
/// Stanley's own, and since build 98 it is the design system's tokens
/// (`Tokens`): a cool white room (surface-paper), whiter sheets on it
/// (surface-page) edged in the hairline, the ink for an accent; at night
/// a cooled near-black, with the night's ink for the accent. Rain is the one mood pilot users
/// kept: fog on a window, a muted blue-gray, in light and dark both.
/// Settings offers Light, Dark and Rain (`Look`, in the app), or matching
/// the phone, which is the default. Spring, Warm, Fall and Cool are gone;
/// a phone that had one chosen reads as plain.
///
/// It never affects feed order, visibility, or anything Stanley does.
enum Atmosphere: String, Identifiable {
    /// Stored as "auto", the name the default has always had, so a phone
    /// that never chose (and the widget's snapshot) reads the same.
    case plain = "auto"
    case rain
    var id: String { rawValue }

    /// The colors an atmosphere is made of.
    struct Palette {
        /// Everything `.tint` reaches: the tab bar, buttons, bookmarks, edges.
        let accent: Color
        /// What sits *on* an accent fill: a prominent button's label.
        let ink: Color
        /// The opaque surface under everything. Opaque on purpose: the root
        /// and each screen both paint it, and the same opaque color painted
        /// twice is one color, not a darker band where they overlap.
        let floor: Color
        /// A card's fill in daylight. In the dark there are no cards:
        /// content sits on the black, and this is the floor again.
        let card: Color
        /// The hairline round a card or a photo in daylight (0.5pt); in the
        /// dark, the faint light edge of an interactive surface.
        let edge: Color
        /// Behind the rows of a grouped list (Settings, the edit sheets).
        let row: Color
        /// An on switch. The accent, except where the accent is near white
        /// (the plain look in the dark), which would hide the switch's knob.
        let toggle: Color
    }

    var palette: Palette {
        switch self {
        case .plain: return .plain
        case .rain: return .rain
        }
    }

    static func resolve(_ raw: String) -> Atmosphere {
        Atmosphere(rawValue: raw) ?? .plain
    }
}

extension Atmosphere.Palette {
    /// One step up from black, for the rows of a grouped list in Rain's dark.
    private static let darkRow = UIColor(hex: 0x1A1A1A)

    /// Light and Dark, from the tokens (build 98): the room is
    /// surface-paper, a card or a row is a sheet of surface-page on it (at
    /// night there are no cards, so the card is the room again), the edge
    /// is the hairline, and the accent is the ink. The switch at night
    /// stays the system's green: the night's ink is near white and would
    /// hide its knob, and the tokens have nothing for it.
    static let plain = Self(
        accent: adaptive(light: Tokens.ink.resolved(dark: false), dark: Tokens.ink.resolved(dark: true)),
        ink: adaptive(light: Tokens.surfacePage.resolved(dark: false), dark: Tokens.surfacePage.resolved(dark: true)),
        floor: adaptive(light: Tokens.surfacePaper.resolved(dark: false), dark: Tokens.surfacePaper.resolved(dark: true)),
        card: adaptive(light: Tokens.surfacePage.resolved(dark: false), dark: Tokens.surfacePaper.resolved(dark: true)),
        edge: adaptive(light: Tokens.hairline.resolved(dark: false), dark: Tokens.hairline.resolved(dark: true)),
        row: adaptive(light: Tokens.surfacePage.resolved(dark: false), dark: Tokens.surfacePage.resolved(dark: true)),
        toggle: adaptive(light: Tokens.ink.resolved(dark: false), dark: .systemGreen)
    )

    /// Rain: fog on a window. A muted blue-gray page with paler cards in
    /// daylight; in the dark still black (pilot users called colored dark
    /// floors artificial), with the fog in the accent and the rows.
    static let rain = Self(
        accent: adaptive(light: UIColor(hex: 0x5B6B7D), dark: UIColor(hex: 0xAAB8C9)),
        ink: adaptive(light: UIColor(hex: 0xF7F9FA), dark: UIColor(hex: 0x141B23)),
        floor: adaptive(light: UIColor(hex: 0xE9ECEF), dark: .black),
        card: adaptive(light: UIColor(hex: 0xF8F9FA), dark: .black),
        edge: adaptive(light: UIColor(hex: 0xD6DBE1), dark: UIColor(hex: 0xAAB8C9).withAlphaComponent(0.14)),
        row: adaptive(light: UIColor(hex: 0xF8F9FA), dark: darkRow.blended(toward: UIColor(hex: 0xAAB8C9), by: 0.05)),
        toggle: adaptive(light: UIColor(hex: 0x5B6B7D), dark: UIColor(hex: 0x8496AA))
    )

    fileprivate static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }

    private var rgb: (r: CGFloat, g: CGFloat, b: CGFloat) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b)
    }

    /// An opaque mix: this color with `amount` of `other` laid over it.
    func blended(toward other: UIColor, by amount: CGFloat) -> UIColor {
        let from = rgb, to = other.rgb
        return UIColor(
            red: from.r + (to.r - from.r) * amount,
            green: from.g + (to.g - from.g) * amount,
            blue: from.b + (to.b - from.b) * amount,
            alpha: 1
        )
    }
}
