import SwiftUI
import UIKit

// The page's paper. Build 102: an e-ink display (Ayush, 2026-12-12,
// "Make the Journal page look like an e-ink display — a subtraction, not
// a redesign").
//
// What this file used to be: a page drawn as an object (build 96), with a
// speckled tooth, a bow of light across the sheet, a lifted corner, three
// sheets stacked under it, a block of pages in cross-section down its
// fore edge, and its shadow on a desk — all rasterised into cached images
// so a turn was one picture sliding over another. Build 97 flattened most
// of the shading, build 98 moved its colours onto the design tokens, and
// build 101 took out the gutter and its lit edge.
//
// What it is now: a flat fill and a 1px line. An e-ink panel cannot bow,
// cannot gloss, casts no shadow, has no tooth, and cannot make pure black
// or pure white. So the page is `EInk.page`, the room behind it is a step
// darker, and the page's edge is a line of `EInk.pageEdge` — that is the
// only separation, and no elevation may be put back to help it. With
// nothing left to rasterise, the image cache went with the rest: a flat
// fill is cheaper than the picture of one.

enum PagePaper {
    // MARK: the palette (the Journal's own, `EInk` — not `Tokens`)

    /// The paper.
    static let pageUI = EInk.page.ui
    static let page = Color(pageUI)
    /// What's printed on the page and isn't the writer's ink: a page
    /// number, a date. E-ink's ink-muted.
    static let secondaryUI = EInk.inkMuted.ui
    static let secondary = Color(secondaryUI)
    /// The ruled lines: 1px, one weight, flat and opaque (they were the
    /// hairline token at 18% / 12%, which is a wash and not a line).
    static let ruleUI = EInk.rule.ui
    static let rule = Color(ruleUI)
    /// The page's edge: the 1px line that finds it, in place of every
    /// shadow this file used to draw.
    static let edgeUI = EInk.pageEdge.ui
    static let edge = Color(edgeUI)
    /// What was the next sheet showing past the page, now just a line in
    /// the same ink as the page's edge.
    static let next = edge

    /// The three inks on this paper: the pens (`Ink.uiColor`).
    static func ink(_ ink: Ink, dark: Bool) -> UIColor { ink.uiColor(dark: dark) }

    // MARK: the shape

    /// The sheet's corners, 2pt on all four. They were 2 at the binding
    /// and 6 at the fore edge, which read as a card; an e-ink screen is a
    /// rectangle, and nothing in the tab is rounded past `EInk.corner`.
    static let shape = UnevenRoundedRectangle(
        topLeadingRadius: EInk.pageCorner, bottomLeadingRadius: EInk.pageCorner,
        bottomTrailingRadius: EInk.pageCorner, topTrailingRadius: EInk.pageCorner,
        style: .circular
    )

    /// What the stack used to reach past the page: the block down the
    /// right (9pt) and the sheets at its foot (8pt). The stack is gone
    /// (build 102) but the page keeps its size, so this is kept and the
    /// room shows in the strip the stack held. Taking it to zero would
    /// make the page wider, and the brief leaves page size alone.
    static let reach = CGSize(width: 9, height: 8)
}

extension Ink {
    /// The ink as this paper has it (`PagePaper.ink`).
    var pageUI: UIColor { UIColor { PagePaper.ink(self, dark: $0.userInterfaceStyle == .dark) } }
    var pageColor: Color { Color(pageUI) }
}

/// The paper of a page: a flat fill and the 1px line at its edge. Build
/// 102 — it was one cached image of the sheet's tooth and bow, with the
/// lifted corner laid on its foot; `lifted` went with the corner.
struct PaperSheet: View {
    let size: CGSize
    /// Whether it draws its own edge. Not on the landing (build 103):
    /// the card there is as tall as the page showing, and draws the one
    /// edge itself, so a page coming in under it brings no second line.
    var edged = true

    var body: some View {
        PagePaper.shape
            .fill(PagePaper.page)
            .overlay {
                if edged { PagePaper.shape.strokeBorder(PagePaper.edge, lineWidth: EInk.line) }
            }
            .frame(width: size.width, height: size.height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: what lies on the page

/// Build 102. `Journal.swift`'s `asPrint` and `creamPaper` are the whole
/// app's — Today, You, the letters, the sheets — and carry a hairline, a
/// 0.5pt edge, a grain and the faintest shadow. The Journal's page can
/// have none of those, and the app's other tabs keep all of them, so the
/// page cuts its own photographs and lays its own slips.
extension View {
    /// A photograph on the page: cut, with the 1px edge that finds it, and
    /// nothing else. The lean is kept — it is where the photograph lies,
    /// which the brief leaves alone — and so is the cut's size.
    func pagePrint(corner: CGFloat = EInk.corner, tilt: Double = 0) -> some View {
        let shape = RoundedRectangle(cornerRadius: min(corner, EInk.corner), style: .circular)
        return clipShape(shape)
            .overlay { shape.strokeBorder(PagePaper.edge, lineWidth: EInk.line) }
            .rotationEffect(.degrees(tilt))
    }

    /// Paper lying on the page: a letter, a slip. The page's own fill with
    /// the page's own edge line around it, found the way the page itself is
    /// found in the room — by the line, never by a lift. It was cream,
    /// grained and lifted, and forced to daylight so the paper kept its
    /// colour in the dark; an e-ink panel has one paper and one ink, and
    /// they follow the room.
    func pageSlip(corner: CGFloat = EInk.pageCorner, tilt: Double = 0) -> some View {
        let shape = RoundedRectangle(cornerRadius: min(corner, EInk.corner), style: .circular)
        return background {
            shape.fill(PagePaper.page)
                .overlay { shape.strokeBorder(PagePaper.edge, lineWidth: EInk.line) }
                .accessibilityHidden(true)
        }
        .rotationEffect(.degrees(tilt))
    }
}
