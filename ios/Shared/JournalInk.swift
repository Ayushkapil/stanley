import SwiftUI
import UIKit

// The journal's pages (builds 45 and 46): their three inks and their paper,
// shared by the app and the Journal widget so a page looks the same in both.

/// The ink a page is written in. Chosen per page; the last one used is the
/// next page's to start with. Stored by name, here and on the server:
/// since build 98 the second pen is violet, and "blue", the name it had,
/// still reads as violet wherever it's met (a page from an older build,
/// the last ink a phone remembers, a widget's snapshot), so nobody's
/// writing changes pen.
enum Ink: String, CaseIterable, Codable, Identifiable {
    case black, violet, red

    var id: String { rawValue }

    /// An unknown ink (a newer server's) reads as black; "blue" is violet.
    static func named(_ raw: String?) -> Ink {
        guard let raw else { return .black }
        return raw == "blue" ? .violet : Ink(rawValue: raw) ?? .black
    }

    /// Decoded through `named`, so an older "blue" is violet, not a
    /// failure to decode.
    init(from decoder: Decoder) throws {
        self = Ink.named(try decoder.singleValueContainer().decode(String.self))
    }

    var name: String {
        switch self {
        case .black: "Black"
        case .violet: "Violet"
        case .red: "Red"
        }
    }

    /// The three pens. Since build 102 they are the Journal's e-ink pens
    /// (`EInk.penBlack`, `penViolet`, `penRed`): near-grey, and apart in
    /// lightness as well as hue, so a page's ink is still told apart
    /// with no colour at all. They were the design system's pens
    /// (`Tokens.penBlack` and its two), which an e-ink panel cannot
    /// make. The names on the server don't change.
    func uiColor(dark: Bool) -> UIColor {
        switch self {
        case .black: EInk.penBlack.resolved(dark: dark)
        case .violet: EInk.penViolet.resolved(dark: dark)
        case .red: EInk.penRed.resolved(dark: dark)
        }
    }

    /// The ink for whichever room it's drawn in.
    var ui: UIColor {
        UIColor { self.uiColor(dark: $0.userInterfaceStyle == .dark) }
    }

    var color: Color { Color(ui) }
}

/// The book's paper. Build 102: an e-ink panel (`EInk`), one flat fill
/// with no tooth, no bow and no shadow, a step lighter than the room it
/// lies in. It was the tokens' surface-page (build 98), and a warm cream
/// before that. Shared with the Journal widget, so a page looks the same
/// on the Home Screen.
enum BookPaper {
    static let pageUI = EInk.page.ui
    static let page = Color(pageUI)

    /// The ruled lines: 1px, one weight, flat and opaque.
    static let ruleUI = EInk.rule.ui
    static let rule = Color(ruleUI)

    /// What's printed on the page and isn't the writer's ink: a page
    /// number, a week's dates. E-ink's ink-muted (build 67 had it on the
    /// app's own secondary; before that #8A8580, 3.2:1).
    static let quietUI = EInk.inkMuted.ui
    static let quiet = Color(quietUI)

    /// The page's edge, the 1px line that finds it. Both of these were
    /// the stack's sheets and the block's shadowed stripe, which went
    /// with the stack in build 102; they are the same line now.
    static let next = EInk.pageEdge.color
    static let edge = EInk.pageEdge.color
}

/// The hand a page is written in, as UIKit needs it: the app lays a page
/// out with TextKit so the words sit on the ruled lines, and breaks a long
/// day across pages the same way it draws them.
enum BookHand {
    /// The hand's size on a page at the default text size (Large), where
    /// Apple's body is 17; it follows Dynamic Type from here
    /// (`BookLayout.fontSize`).
    static let size: CGFloat = 19

    static func font(_ size: CGFloat, bold: Bool = false) -> UIFont {
        UIFont(name: bold ? "Noteworthy-Bold" : "Noteworthy-Light", size: size)
            ?? .systemFont(ofSize: size, weight: bold ? .semibold : .regular)
    }
}
