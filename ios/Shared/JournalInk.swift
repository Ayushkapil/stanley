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

/// The room (build 100), where everything that isn't chrome lies: the
/// page's words and photographs sit straight on it, with no sheet under
/// them. It was `BookPaper` and `PagePaper`, a sheet of paper on a desk,
/// until build 100 took the paper away.
enum Room {
    static let groundUI = Tokens.room.ui
    static let ground = Color(groundUI)

    /// Dividers, and the lines of the writing view.
    static let hairlineUI = Tokens.hairline.ui
    static let hairline = Color(hairlineUI)

    /// What isn't the writer's ink: a page number, a week's dates, the
    /// tracked capitals (the app's own secondary).
    static let mutedUI = TextTone.secondaryUI
    static let muted = Color(mutedUI)

    /// The small tracked capitals of names and times (`ink-strong-small`).
    static let capsUI = Tokens.inkStrongSmall.ui
    static let caps = Color(capsUI)
}

extension Ink {
    /// The ink as the room has it.
    var pageUI: UIColor { ui }
    var pageColor: Color { Color(pageUI) }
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
