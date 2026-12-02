import SwiftUI
import UIKit

// The atmosphere's colors are in `Shared/AtmospherePalette.swift`, where the
// home screen widget reads them too (build 40). What follows is the words'
// colors (build 57), and how the app lays the palette on its own screens.
// Shared with the widget since build 57, so its words are the same inks.

/// The words' colors, everywhere (build 57; since build 98 the design
/// system's tokens, `Tokens`): ink-like in both rooms, never pure black and
/// never pure white. Every screen takes them through `darkRoomInk()` at its
/// root; `DarkRoom.ink`, `.quiet` and `.quietest` are these.
enum TextTone {
    static func rgb(_ hex: UInt32, alpha: CGFloat = 1) -> UIColor { Tokens.rgb(hex, alpha: alpha) }

    /// The words: the `ink` token, #21242C by day, #E9EBF0 at night.
    static let primary = Tokens.ink.color
    /// The quieter words: `ink-muted`, #656972 by day, #A3A7B2 at night.
    /// (Build 67 set the floor this keeps: 4.5:1 on every paper it's on.)
    static let secondaryDay: UInt32 = Tokens.inkMuted.light
    static let secondaryNight: UInt32 = Tokens.inkMuted.dark
    static let secondaryUI = Tokens.inkMuted.ui
    static let secondary = Color(secondaryUI)
    /// Quieter still: `ink-faint`, #A9ADB6 by day, #666A74 at night. A
    /// mark, not words: it's below 4.5:1 on purpose.
    static let tertiary = Tokens.inkFaint.color
    /// Small capitals and labels set over the room: `ink-muted`.
    static let label = Tokens.inkMuted.color
    /// Words laid on a photograph, in either room (the cover's title, a
    /// held photo's caption): the night's ink, #E9EBF0, never pure white.
    static let onPhoto = Tokens.ink.color(dark: true)
}

/// The countdown's strip as it warms (build 74): the quieter words' gray
/// a week out, turning toward the red as the trip comes, all the way once
/// it's begun. The red is `signal-kept` (build 98; it was its own
/// terracotta, #A84A24 and #E8A36B), the one colour the chrome may use.
enum CountdownTone {
    static let warmDay: UInt32 = Tokens.signalKept.light
    static let warmNight: UInt32 = Tokens.signalKept.dark

    /// The ink at a warmth from 0 (the secondary) to 1 (the red).
    static func ink(_ warmth: Double) -> Color {
        let t = CGFloat(min(1, max(0, warmth)))
        return Color(UIColor { traits in
            let dark = traits.userInterfaceStyle == .dark
            return mix(dark ? TextTone.secondaryNight : TextTone.secondaryDay,
                       dark ? warmNight : warmDay, t)
        })
    }

    private static func mix(_ a: UInt32, _ b: UInt32, _ t: CGFloat) -> UIColor {
        func channel(_ hex: UInt32, _ shift: UInt32) -> CGFloat { CGFloat((hex >> shift) & 0xFF) / 255 }
        func blend(_ shift: UInt32) -> CGFloat { channel(a, shift) * (1 - t) + channel(b, shift) * t }
        return UIColor(red: blend(16), green: blend(8), blue: blend(0), alpha: 1)
    }
}

/// The journal's covers (build 57: their colors are here, not in the
/// cover's own code).
enum CoverTone {
    /// The slab's glass: a little white by day, less at night, where
    /// material over black goes muddy and the edge carries it.
    static func slab(_ scheme: ColorScheme) -> Color { .white.opacity(CoverField.slab(dark: scheme == .dark)) }
    /// The slab's edge: a thin line of the words' off-white.
    static let edge = TextTone.onPhoto.opacity(0.55)
    /// The sheen across the slab's top left.
    static let sheen = TextTone.onPhoto.opacity(CoverField.sheen)
    /// The hairline at the slab's foot.
    static let hairline = TextTone.onPhoto.opacity(0.45)
    /// Under the words on a photo: dark at the head and the foot.
    static let scrimHead = Color.black.opacity(CoverField.scrimHead)
    static let scrimFoot = Color.black.opacity(CoverField.scrimFoot)
    /// The words on a light field with no photo (build 69,
    /// `CoverField.ink`): the near-black, its small capitals and foot line
    /// at 85%, its hairline at 35%. Fixed, not the room's: it's the
    /// field's light that decides, not the screen's.
    static let fieldInk = Color(TextTone.rgb(CoverField.nearBlackHex))
    static let fieldLabel = fieldInk.opacity(CoverField.darkLabel)
    static let fieldHairline = fieldInk.opacity(0.35)
    /// Round each letter of the slab's small capitals (build 71): a tight
    /// shadow that follows the glyphs, so the label reads over a bright
    /// photo with no box behind it. Build 68's blurred lozenge read as a
    /// label stuck on the photo.
    static let capitalsShadow = Color.black.opacity(0.95)
    /// A journal with no photo yet: a warm ground, light from the top left,
    /// a little deeper at the foot (the numbers are `CoverField`'s, which
    /// the ink is worked out from).
    static func ground(_ scheme: ColorScheme, swatch: CoverField.Swatch? = nil) -> Color {
        Color(TextTone.rgb(CoverField.ground(dark: scheme == .dark, swatch: swatch)))
    }
    static func light(_ scheme: ColorScheme, swatch: CoverField.Swatch? = nil) -> Color {
        Color(TextTone.rgb(CoverField.lightTone(swatch: swatch))).opacity(CoverField.lightAlpha(dark: scheme == .dark))
    }
    static func deep(_ scheme: ColorScheme, swatch: CoverField.Swatch? = nil) -> Color {
        Color(TextTone.rgb(CoverField.deepTone(swatch: swatch))).opacity(CoverField.deepAlpha(dark: scheme == .dark))
    }
    /// How much of the journal's warmth is laid over that ground.
    static func accentWash(_ scheme: ColorScheme) -> Double { CoverField.wash(dark: scheme == .dark) }
    /// The card's shadow: the tokens' cool shadow (rgb 26,30,40), black at
    /// night, at the strength it had.
    static func shadow(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? .black.opacity(0.5) : Color(Tokens.rgb(Tokens.shadowCard.rgb)).opacity(0.22)
    }

    // The room behind the cards (build 58): the cover photo, blurred and
    // laid under everything, or a glow of the journal's own warm colour.

    /// How far the photo is blurred.
    static let backdropBlur: CGFloat = 60
    /// What's laid over the blurred photo, evenly, so the words in the room
    /// read with nothing behind them of their own (build 71; build 68 gave
    /// each a soft shadow, which at night showed as a dark smudge). Set so
    /// the secondary keeps 4.5:1 whatever the photo is. At night
    /// surface-sunk (black) at 78%, leaving the photo at 22% of its
    /// brightness (4.87:1 over a white one, build 98). By day the palette's card at 95%, leaving a tint of the photo
    /// (4.8:1 over a black one in plain, 4.55 in Rain, whose floor alone
    /// is only just 4.5).
    static func backdropVeil(_ scheme: ColorScheme, card: Color) -> Color {
        scheme == .dark ? Tokens.surfaceSunk.color(dark: true).opacity(0.78) : card.opacity(0.95)
    }
    /// The two glows of a journal with no photo yet: top left, bottom right.
    /// By day under a third as strong, over the card (build 71): at full
    /// strength over the floor the top left, where the date sits, took the
    /// secondary to 3.6:1 in Rain. Now 4.5:1 or more for every warmth the
    /// generator makes, even at the glow's very centre.
    static func glowNear(_ scheme: ColorScheme) -> Double { scheme == .dark ? 0.30 : 0.09 }
    static func glowFar(_ scheme: ColorScheme) -> Double { scheme == .dark ? 0.18 : 0.06 }
    /// A journal's own colour, the same every time for the same journal
    /// (`CoverField.warmth`: a stable hash of its id; cool and desaturated
    /// since build 98).
    static func warmth(_ id: String, swatch: CoverField.Swatch? = nil) -> Color {
        let c = CoverField.warmth(id, swatch: swatch)
        return Color(.sRGB, red: c.r, green: c.g, blue: c.b)
    }
}

/// Paint the atmosphere's floor behind a scrolling surface: flat, no grain
/// (Quiet Warmth, build 44; from build 20 every page was grained paper).
/// Paper is now only what a person made by hand: a note, a letter, a
/// journal page.
struct AtmosphereWash: ViewModifier {
    @AppStorage("stanley.atmosphere") private var raw = "auto"
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background { Atmosphere.resolve(raw).palette.floor.ignoresSafeArea() }
    }
}

/// The three looks Settings offers, over the two things stored: whether
/// light or dark is forced (`stanley.appearance`) and the palette
/// (`stanley.atmosphere`). Light and Dark are the plain palette held to one
/// appearance; Rain is the rain palette in whichever the phone is in. With
/// none chosen Stanley matches the phone, which is the default.
enum Look: String, CaseIterable, Identifiable {
    case light, dark, rain
    var id: String { rawValue }

    var label: String {
        switch self {
        case .light: "Light"
        case .dark: "Dark"
        case .rain: "Rain"
        }
    }

    /// What's chosen, from what's stored; nil is matching the phone.
    static func current(appearance: String, atmosphere: String) -> Look? {
        if Atmosphere.resolve(atmosphere) == .rain { return .rain }
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    /// What to store for a look, or for matching the phone (nil).
    static func stored(_ look: Look?) -> (appearance: String, atmosphere: String) {
        switch look {
        case .light: ("light", Atmosphere.plain.rawValue)
        case .dark: ("dark", Atmosphere.plain.rawValue)
        case .rain: ("system", Atmosphere.rain.rawValue)
        case nil: ("system", Atmosphere.plain.rawValue)
        }
    }
}

/// A field's or a tile's fill inside a form: the card color with the
/// card's hairline.
struct CardSurface: ViewModifier {
    @AppStorage("stanley.atmosphere") private var raw = "auto"
    let corner: CGFloat
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        let palette = Atmosphere.resolve(raw).palette
        content.background {
            shape.fill(palette.row).overlay(shape.strokeBorder(palette.edge, lineWidth: 0.5))
        }
    }
}

/// Grouped-list rows in the room's color: the system's own row color in light
/// mode, the card in dark — so Settings and the edit sheets are in the same
/// room as Today instead of neutral gray slabs on a colored floor. Put it on
/// the sections (or a Group of them), not on the List.
struct AtmosphereRows: ViewModifier {
    @AppStorage("stanley.atmosphere") private var raw = "auto"
    func body(content: Content) -> some View {
        content.listRowBackground(Atmosphere.resolve(raw).palette.row)
    }
}

/// The label of a control filled with the accent. Put it on the label content
/// of a `.borderedProminent` button so the text reads on every atmosphere —
/// white on golden amber does not.
struct AccentInk: ViewModifier {
    @AppStorage("stanley.atmosphere") private var raw = "auto"
    func body(content: Content) -> some View {
        content.foregroundStyle(Atmosphere.resolve(raw).palette.ink)
    }
}

extension View {
    func atmosphereWash() -> some View { modifier(AtmosphereWash()) }
    func cardSurface(corner: CGFloat) -> some View { modifier(CardSurface(corner: corner)) }
    func accentInk() -> some View { modifier(AccentInk()) }
    func atmosphereRows() -> some View { modifier(AtmosphereRows()) }
}
