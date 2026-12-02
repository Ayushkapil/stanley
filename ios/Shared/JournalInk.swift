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

    /// The design system's three pens (`Tokens.penBlack`, `penViolet`,
    /// `penRed`), each with its night value: black is the night's near
    /// white there, violet and red are lifted.
    func uiColor(dark: Bool) -> UIColor {
        switch self {
        case .black: Tokens.penBlack.resolved(dark: dark)
        case .violet: Tokens.penViolet.resolved(dark: dark)
        case .red: Tokens.penRed.resolved(dark: dark)
        }
    }

    /// The ink for whichever room it's drawn in.
    var ui: UIColor {
        UIColor { self.uiColor(dark: $0.userInterfaceStyle == .dark) }
    }

    var color: Color { Color(ui) }
}

/// The book's paper, from the tokens (build 98; it was a warm cream): a
/// sheet of surface-page, by day a cool white and at night a near-black a
/// step up from the room, so a page still reads as paper.
enum BookPaper {
    static let pageUI = Tokens.surfacePage.ui
    static let page = Color(pageUI)

    /// The ruled lines: the hairline.
    static let ruleUI = Tokens.hairline.ui
    static let rule = Color(ruleUI)

    /// What's printed on the page and isn't the writer's ink: a page
    /// number, a week's dates. The app's own secondary (build 67; it was a
    /// copy of the old one, #8A8580 and, at night, #6B6560 at 3.2:1).
    static let quietUI = TextTone.secondaryUI
    static let quiet = Color(quietUI)

    /// The page under this one, where its edge shows at the right: the
    /// stack's first sheet.
    static let next = Tokens.stack1.color
    /// The rest of the book seen edge-on: every page behind, stacked (the
    /// block's shadowed stripe).
    static let edge = Tokens.edgeDark.color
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
