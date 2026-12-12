import SwiftUI
import UIKit

// Build 102: the Journal as an e-ink display.
//
// A subtraction, not a redesign. The Journal tab had been paper with
// depth: a bowed sheet, a block of pages down its fore edge, shadows on
// a desk, a speckled tooth, blurred glass chrome. An e-ink screen has
// none of that. It cannot bow, it casts no shadow, it has no gloss, and
// it cannot make pure black or pure white — which is most of why it
// looks the way it does.
//
// So the Journal's surfaces are flat fills from this one list, and
// nothing in the tab has two stops in it. The page is found by the room
// being a step darker and by a 1px edge line, never by elevation.
//
// This is the Journal's own palette, deliberately apart from `Tokens`
// (the app's Quiet Warmth palette, build 98): Today, World, You and
// Settings are not an e-ink screen and keep the tokens. Where the
// Journal used to name a token — `PagePaper`, `BookPaper`, `Ink` — it
// now names one of these.
//
// Pure #000000 and #FFFFFF appear nowhere here, by rule.
enum EInk {

    // MARK: the surfaces

    /// Behind the page. A step darker than the page, which is half of
    /// how the page is found.
    static let room = Tokens.Pair(light: 0xE2E2E0, dark: 0x0E0E0D)

    /// The sheet itself. Flat: no bow, no tooth, no speckle.
    static let page = Tokens.Pair(light: 0xEDEDEB, dark: 0x1A1A19)

    /// The page's own edge, a 1px line and not a shadow. The other half
    /// of how the page is found. Do not put elevation back to help it.
    static let pageEdge = Tokens.Pair(light: 0xBFBFBD, dark: 0x333331)

    /// The ruled lines: 1px, one weight, flat, opaque (the old rule was
    /// the hairline token at 18% / 12%, which is a wash, not a line).
    static let rule = Tokens.Pair(light: 0xC9C9C7, dark: 0x2B2B2A)

    /// Every other 1px line on this screen: the dock's top, a card's
    /// edge, the foot of the page.
    static let hairline = Tokens.Pair(light: 0xCFCFCD, dark: 0x2F2F2E)

    // MARK: what is printed

    static let ink = Tokens.Pair(light: 0x1C1C1A, dark: 0xDEDEDC)
    static let inkMuted = Tokens.Pair(light: 0x4E4E4C, dark: 0xA0A09E)

    /// The lightest text allowed anywhere in the tab, and only on the
    /// page: 4.69:1 there by day, 5.04:1 by night. On the room it is
    /// 4.24:1, so text on the room uses `inkMuted` instead
    /// (`docs/eink-build102/contrast.txt`).
    static let inkFaint = Tokens.Pair(light: 0x696967, dark: 0x8A8A88)

    // MARK: the three pens

    // Near-grey, and differing in lightness as well as hue, so a page's
    // ink is still told apart with no colour at all. Each passes 4.5:1
    // on the page in both rooms.
    static let penBlack = Tokens.Pair(light: 0x1C1C1A, dark: 0xDEDEDC)
    static let penViolet = Tokens.Pair(light: 0x46424F, dark: 0xAFA8C0)
    static let penRed = Tokens.Pair(light: 0x6B4A42, dark: 0xC89A8E)

    // MARK: the one shape

    /// E-ink screens are rectangles: nothing in the Journal tab is
    /// rounded by more than this. (The five mood bubbles stay circles —
    /// they are the mark itself, a locked rule, not chrome.)
    static let corner: CGFloat = 4

    /// The page's own corner, barely there.
    static let pageCorner: CGFloat = 2

    /// Every 1px line on this screen is this wide. A real hairline
    /// (1/scale) disappears on an e-ink panel; a point is a point.
    static let line: CGFloat = 1
}
