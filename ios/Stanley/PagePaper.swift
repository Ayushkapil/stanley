import QuartzCore
import SwiftUI
import UIKit

// The page as an object (build 96, board P2): cool white paper, not cream,
// with depth. Build 97 took most of the depth back out (Ayush, 2026-12-02,
// "go flat"): the shading, the desk's shadow and the corner's are nearly
// gone, light and dark, and what's left is a hairline at the page's edge
// and the sheets beneath. Since build 98 its colors are the design
// system's tokens (`Tokens`), as the rest of the app's are: the paper is
// surface-page, the stack beneath is stack-1, 2 and 3, the block's stripes
// are edge-light and edge-dark, and the page's fall onto them is
// shadow-stack.
//
// What doesn't move is drawn once into an image per size and room, never
// as live layers: the sheet itself (its tooth, the bow, the gutter, the
// lit edge, the lifted corner) and the stack it lies on (the sheets under
// it, the block of pages down its right edge, its shadow on the desk). A
// page turning under a finger is then one image sliding over another.

enum PagePaper {
    // MARK: the palette

    /// The paper: surface-page.
    static let pageUI = Tokens.surfacePage.ui
    static let page = Color(pageUI)
    /// What's printed on the page and isn't the writer's ink: ink-muted.
    static let secondaryUI = Tokens.inkMuted.ui
    static let secondary = Color(secondaryUI)
    /// The ruled lines: the hairline.
    static let ruleUI = Tokens.hairline.ui
    static let rule = Color(ruleUI)
    /// Shadows are cool: the shadow tokens' rgb(50,54,64) in daylight,
    /// black in the dark.
    static let shadowUI = UIColor {
        $0.userInterfaceStyle == .dark ? .black : Tokens.rgb(Tokens.shadowPhoto.rgb)
    }

    /// The three inks on this paper: the pens (`Ink.uiColor`).
    static func ink(_ ink: Ink, dark: Bool) -> UIColor { ink.uiColor(dark: dark) }

    /// The block of pages seen in cross-section: its two stripes
    /// (edge-light, edge-dark), and the very next sheet (stack-1).
    static let blockLightUI = Tokens.edgeLight.ui
    static let blockDarkUI = Tokens.edgeDark.ui
    static let nextUI = Tokens.stack1.ui
    static let next = Color(nextUI)

    // MARK: the shape

    /// The sheet's corners: 2 at the binding, 6 at the fore-edge.
    static let shape = UnevenRoundedRectangle(
        topLeadingRadius: 2, bottomLeadingRadius: 2, bottomTrailingRadius: 6, topTrailingRadius: 6,
        style: .circular
    )

    static func outline(_ rect: CGRect) -> CGPath {
        let (l, r) = (CGFloat(2), CGFloat(6))
        let p = CGMutablePath()
        p.move(to: CGPoint(x: rect.minX + l, y: rect.minY))
        p.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY), radius: r)
        p.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.maxY), radius: r)
        p.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.minY), radius: l)
        p.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.minY), radius: l)
        p.closeSubpath()
        return p
    }

    /// How far the stack reaches past the page: the block down the right
    /// (9pt) and the sheets under it at the foot (8pt). The page is that
    /// much smaller wherever it lies as an object, so the whole of it
    /// takes the room the page took.
    static let reach = CGSize(width: 9, height: 8)
    /// The stack's image is the page's size and this much more, right and
    /// down, for its soft edges.
    static let margin = CGSize(width: 24, height: 30)

    // MARK: the images

    // None of the images is drawn for a page's height. A page's height
    // moves as the landing settles (the strip under it fills in, the type
    // size changes), and each new height drew both images again at ~15 ms
    // apiece. So: the sheet is drawn to a height a step of `sheetStep`
    // taller and shown from its top; the stack is drawn once, short, and
    // stretched along a row that's the same all the way down; the corner
    // is an image of its own, laid on the sheet's foot.

    /// The sheet, for a width and the next step of height up.
    @MainActor static func sheet(width: CGFloat, height: CGFloat, dark: Bool, stock: Tokens.Stock = Tokens.rhodia) -> UIImage {
        let tall = max(sheetStep, (height / sheetStep).rounded(.up) * sheetStep)
        return cached(.init(kind: 0, w: width, h: tall, dark: dark, stock: stock.name)) {
            drawSheet(CGSize(width: width, height: tall), dark: dark, stock: stock)
        }
    }

    static let sheetStep: CGFloat = 256

    /// The stack the sheet lies on, from the page's top-left corner, to be
    /// stretched to the page's height plus `margin` along `stackCaps`.
    @MainActor static func stack(width: CGFloat, dark: Bool, stock: Tokens.Stock = Tokens.rhodia) -> UIImage {
        cached(.init(kind: 1, w: width, h: stackHeight, dark: dark, stock: stock.name)) {
            drawStack(CGSize(width: width, height: stackHeight), dark: dark, stock: stock)
        }
    }

    /// The stack's image is drawn for a page this tall; everything between
    /// its top caps (the sheets' and the block's corners) and its foot
    /// (the shadows) is the same from one row to the next.
    static let stackHeight: CGFloat = 120
    static let stackCaps = EdgeInsets(top: 24, leading: 0, bottom: stackHeight + margin.height - 25, trailing: 0)

    /// The corner at the sheet's foot, lifted.
    @MainActor static func corner(dark: Bool) -> UIImage {
        cached(.init(kind: 2, w: cornerSide, h: cornerSide, dark: dark, stock: "")) { drawCorner(dark: dark) }
    }

    static let cornerSide: CGFloat = 46

    private struct Key: Hashable {
        let kind: Int
        let w: CGFloat
        let h: CGFloat
        let dark: Bool
        /// The paper stock's name (build 99: each book its own).
        let stock: String
    }

    @MainActor private static var images: [Key: UIImage] = [:]
    /// How long each image took to draw, in ms (the build 96 report; the
    /// turn bench prints them).
    @MainActor private(set) static var drawn: [Double] = []
    #if DEBUG
    @MainActor private(set) static var drawnKeys: [String] = []
    #endif

    @MainActor private static func cached(_ key: Key, draw: () -> UIImage) -> UIImage {
        if let image = images[key] { return image }
        guard key.w >= 1, key.h >= 1 else { return UIImage() }
        // A few sizes at most are ever in use (the landing's, the book's,
        // the editor's); a rotation or a type size change makes new ones.
        // Build 99: three stocks, the book on screen and its neighbours.
        if images.count >= 24 { images.removeAll() }
        let began = CACurrentMediaTime()
        let image = draw()
        drawn.append((CACurrentMediaTime() - began) * 1000)
        #if DEBUG
        drawnKeys.append("\(key.kind):\(Int(key.w))x\(Int(key.h))\(key.dark ? "d" : "")\(key.stock)=\(Int(drawn.last ?? 0))ms")
        #endif
        images[key] = image
        return image
    }

    private static func renderer(_ size: CGSize, opaque: Bool = false) -> UIGraphicsImageRenderer {
        let format = UIGraphicsImageRendererFormat.preferred()
        format.opaque = opaque
        // 8 bits a channel: the paper has no wide colors, and the extended
        // range doubles every pass.
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format)
    }

    /// The paper's tooth, one tile of it: the page's color, the old grain,
    /// faint, and two fine grids of dots 7pt and 9pt apart, as on the board.
    /// The grids meet again every 63pt, so the tile is four of that. Laid
    /// across a sheet as one opaque image in the sheet's own format, it
    /// costs a few draws; drawing the grain and every dot into each sheet
    /// cost ~15 ms a sheet.
    private static let toothSide: CGFloat = 252

    private static func tooth(dark: Bool, stock: Tokens.Stock) -> CGImage? {
        let key = stock.name + (dark ? ".dark" : ".light")
        if let made = toothLock.withLock({ teeth[key] }) { return made }
        let side = toothSide
        let tile = renderer(CGSize(width: side, height: side), opaque: true).image { context in
            let cg = context.cgContext
            cg.setFillColor(stock.page.resolved(dark: dark).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: side, height: side))
            if let grain = PaperGrain.tile.cgImage {
                cg.saveGState()
                cg.setAlpha(dark ? 0.10 : 0.18)
                if dark { cg.setBlendMode(.screen) }
                cg.draw(grain, in: CGRect(x: 0, y: 0, width: side, height: side))
                cg.restoreGState()
            }
            let dot = dark ? UIColor(white: 1, alpha: 1) : UIColor(red: 90 / 255, green: 95 / 255, blue: 120 / 255, alpha: 1)
            for (pitch, alpha) in [(CGFloat(7), dark ? 0.035 : 0.05), (CGFloat(9), dark ? 0.028 : 0.04)] {
                cg.setFillColor(dot.withAlphaComponent(alpha).cgColor)
                var y = pitch / 2
                while y < side {
                    var x = pitch / 2
                    while x < side {
                        cg.fill(CGRect(x: x - 0.35, y: y - 0.35, width: 0.7, height: 0.7))
                        x += pitch
                    }
                    y += pitch
                }
            }
        }.cgImage
        toothLock.withLock { teeth[key] = tile }
        return tile
    }

    /// A tile for each stock and room (build 99).
    nonisolated(unsafe) private static var teeth: [String: CGImage] = [:]
    private static let toothLock = NSLock()

    private static func drawSheet(_ size: CGSize, dark: Bool, stock: Tokens.Stock) -> UIImage {
        renderer(size, opaque: true).image { context in
            let cg = context.cgContext
            let rect = CGRect(origin: .zero, size: size)
            let (w, h) = (size.width, size.height)
            if let tooth = tooth(dark: dark, stock: stock) {
                lay(tooth, side: toothSide, over: size, in: cg)
            } else {
                cg.setFillColor(stock.page.resolved(dark: dark).cgColor)
                cg.fill(rect)
            }

            // The bow, nearly flat since build 97: a breath of shade at the
            // gutter and the outer edge, brightest a quarter across.
            let cool = UIColor(red: 80 / 255, green: 84 / 255, blue: 96 / 255, alpha: 1)
            let shade = dark ? UIColor.black : cool
            let light = UIColor.white
            linear(cg, from: .zero, to: CGPoint(x: w, y: 0), stops: dark ? [
                (0, shade.withAlphaComponent(0.10)), (0.07, shade.withAlphaComponent(0)),
                (0.26, light.withAlphaComponent(0.035)), (0.58, light.withAlphaComponent(0.01)),
                (0.94, shade.withAlphaComponent(0.03)), (1, shade.withAlphaComponent(0.06)),
            ] : [
                (0, shade.withAlphaComponent(0.03)), (0.06, shade.withAlphaComponent(0)),
                (0.2, light.withAlphaComponent(0.4)), (0.58, light.withAlphaComponent(0.1)),
                (0.94, shade.withAlphaComponent(0.01)), (1, shade.withAlphaComponent(0.03)),
            ])

            // The gutter, sunk where the page meets the binding.
            cg.saveGState()
            cg.clip(to: CGRect(x: 0, y: 0, width: 3, height: h))
            linear(cg, from: .zero, to: CGPoint(x: 3, y: 0), stops: [
                (0, shade.withAlphaComponent(dark ? 0.2 : 0.08)), (1, shade.withAlphaComponent(0)),
            ])
            cg.restoreGState()
            // And its edge, catching the light: a bright 1.5pt line.
            cg.saveGState()
            cg.clip(to: CGRect(x: 0, y: 0, width: 1.5, height: h))
            linear(cg, from: .zero, to: CGPoint(x: 0, y: h), stops: dark ? [
                (0, light.withAlphaComponent(0.12)), (0.5, light.withAlphaComponent(0.06)), (1, light.withAlphaComponent(0.03)),
            ] : [
                (0, light.withAlphaComponent(0.98)), (0.5, light.withAlphaComponent(0.55)), (1, light.withAlphaComponent(0.3)),
            ])
            cg.restoreGState()
        }
    }

    /// The corner at the foot of the fore-edge, lifted a little off the
    /// sheets under it (build 96): the tip catches the light. Build 97
    /// took out the shadow it cast back onto the sheet (the paper is
    /// nearly flat). No crease and no fold: not a curl.
    private static func drawCorner(dark: Bool) -> UIImage {
        let side = cornerSide
        return renderer(CGSize(width: side, height: side)).image { context in
            let cg = context.cgContext
            let (w, h) = (side, side)
            let light = UIColor.white
            cg.saveGState()
            cg.translateBy(x: w, y: h)
            cg.scaleBy(x: 28, y: 28)
            radial(cg, stops: [
                (0, light.withAlphaComponent(dark ? 0.10 : 0.95)), (0.5, light.withAlphaComponent(dark ? 0.05 : 0.55)),
                (1, light.withAlphaComponent(0)),
            ])
            cg.restoreGState()
        }
    }

    private static func drawStack(_ size: CGSize, dark: Bool, stock: Tokens.Stock) -> UIImage {
        let whole = CGSize(width: size.width + margin.width, height: size.height + margin.height)
        return renderer(whole).image { context in
            let cg = context.cgContext
            let (w, h) = (size.width, size.height)
            let cast = shadowUI.resolved(dark)

            // Its soft shadow on the desk, under the whole stack.
            cg.saveGState()
            let center = CGPoint(x: (14 + w - 4) / 2, y: h + 1)
            cg.translateBy(x: center.x, y: center.y)
            cg.scaleBy(x: (w - 18) / 2 + 7, y: 13 + 7)
            radial(cg, stops: [
                (0, cast.withAlphaComponent(dark ? 0.15 : 0.05)), (0.55, cast.withAlphaComponent(dark ? 0.06 : 0.02)),
                (0.85, cast.withAlphaComponent(0)),
            ])
            cg.restoreGState()

            // Three sheets under it, each a little further down and right:
            // stack-3 furthest, stack-1 directly beneath the page.
            let sheets: [(CGFloat, CGFloat, Tokens.Pair)] = [
                (12, 8, stock.stack3), (8, 5, stock.stack2), (4, 2, stock.stack1),
            ]
            for (inset, past, sheet) in sheets {
                let rect = CGRect(x: inset, y: inset, width: w - inset + past, height: h - inset + past)
                cg.addPath(outline(rect))
                cg.setFillColor(sheet.resolved(dark: dark).cgColor)
                cg.fillPath()
            }

            // The block of pages down the right edge, seen in cross-section.
            let block = CGRect(x: w, y: 6, width: 9, height: h)
            cg.saveGState()
            cg.addPath(UIBezierPath(roundedRect: block, byRoundingCorners: [.topRight, .bottomRight], cornerRadii: CGSize(width: 2, height: 2)).cgPath)
            cg.clip()
            cg.setFillColor(stock.edgeDark.resolved(dark: dark).cgColor)
            cg.fill(block)
            cg.setFillColor(stock.edgeLight.resolved(dark: dark).cgColor)
            var x = block.minX
            while x < block.maxX {
                cg.fill(CGRect(x: x, y: block.minY, width: 1, height: block.height))
                x += 2
            }
            // Its inside edge in shade, where it turns under the page.
            linear(cg, from: CGPoint(x: block.minX, y: 0), to: CGPoint(x: block.minX + 4, y: 0), stops: [
                (0, cast.withAlphaComponent(dark ? 0.2 : 0.06)), (1, cast.withAlphaComponent(0)),
            ])
            cg.restoreGState()

            // The page's own shadow on them: a hairline at its edge, and
            // the faintest fall at its foot (build 97: nearly flat).
            let page = outline(CGRect(origin: .zero, size: size))
            cg.saveGState()
            cg.setShadow(offset: CGSize(width: 0, height: 1), blur: 2, color: cast.withAlphaComponent(dark ? 0.3 : 0.08).cgColor)
            cg.addPath(page)
            cg.setFillColor(stock.page.resolved(dark: dark).cgColor)
            cg.fillPath()
            cg.restoreGState()
            // Its fall onto the stack: shadow-stack (0 14 26 -16, the
            // spread as a caster inset that far on every side).
            let fall = Tokens.shadowStack
            cg.saveGState()
            cg.setShadow(offset: CGSize(width: 0, height: fall.y), blur: fall.blur, color: fall.ui.cgColor)
            cg.addPath(outline(CGRect(origin: .zero, size: size).insetBy(dx: -fall.spread, dy: -fall.spread)))
            cg.setFillColor(stock.page.resolved(dark: dark).cgColor)
            cg.fillPath()
            cg.restoreGState()
        }
    }

    // MARK: drawing

    /// A tile laid edge to edge across the sheet, one draw each (CG's own
    /// tiling cost ~15 ms a sheet).
    private static func lay(_ tile: CGImage, side: CGFloat, over size: CGSize, in cg: CGContext) {
        var y: CGFloat = 0
        while y < size.height {
            var x: CGFloat = 0
            while x < size.width {
                cg.draw(tile, in: CGRect(x: x, y: y, width: side, height: side))
                x += side
            }
            y += side
        }
    }

    private static func linear(_ cg: CGContext, from: CGPoint, to: CGPoint, stops: [(CGFloat, UIColor)]) {
        guard let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: stops.map(\.1.cgColor) as CFArray, locations: stops.map(\.0)
        ) else { return }
        cg.drawLinearGradient(gradient, start: from, end: to, options: [])
    }

    /// A radial gradient on the unit circle at the origin (scaled by the
    /// caller to an ellipse).
    private static func radial(_ cg: CGContext, stops: [(CGFloat, UIColor)]) {
        guard let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: stops.map(\.1.cgColor) as CFArray, locations: stops.map(\.0)
        ) else { return }
        cg.drawRadialGradient(gradient, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
    }

    private static func dynamic(_ day: UInt32, _ night: UInt32) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? rgb(night) : rgb(day) }
    }

    static func rgb(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1
        )
    }
}

private extension UIColor {
    func resolved(_ dark: Bool) -> UIColor {
        resolvedColor(with: UITraitCollection(userInterfaceStyle: dark ? .dark : .light))
    }
}

extension Ink {
    /// The ink as this paper has it (`PagePaper.ink`).
    var pageUI: UIColor { UIColor { PagePaper.ink(self, dark: $0.userInterfaceStyle == .dark) } }
    var pageColor: Color { Color(pageUI) }
}

/// The paper of the page, one image (`PagePaper.sheet`) shown from its
/// top, and with `lifted` its corner, where the whole page lies on the desk
/// (the landing). In the opened book the page runs on under the tab bar,
/// so it has no corner there to lift.
struct PaperSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.paperStock) private var stock
    let size: CGSize
    var lifted = true

    var body: some View {
        let dark = colorScheme == .dark
        Image(uiImage: PagePaper.sheet(width: size.width, height: size.height, dark: dark, stock: stock))
            .frame(width: size.width, height: size.height, alignment: .top)
            .clipped()
            .overlay(alignment: .bottomTrailing) {
                if lifted { Image(uiImage: PagePaper.corner(dark: dark)) }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The stack under a page, one image (`PagePaper.stack`), laid from the
/// page's top-left corner and reaching past it right and down.
struct PaperStack: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.paperStock) private var stock
    let size: CGSize

    var body: some View {
        Image(uiImage: PagePaper.stack(width: size.width, dark: colorScheme == .dark, stock: stock))
            .resizable(capInsets: PagePaper.stackCaps, resizingMode: .stretch)
            .frame(width: size.width + PagePaper.margin.width, height: size.height + PagePaper.margin.height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The paper stock a page is drawn on (build 99): each book its own, so
/// the paper changes under the thumb and no label says which book it is.
private struct PaperStockKey: EnvironmentKey {
    static let defaultValue: Tokens.Stock = Tokens.rhodia
}

extension EnvironmentValues {
    var paperStock: Tokens.Stock {
        get { self[PaperStockKey.self] }
        set { self[PaperStockKey.self] = newValue }
    }
}
