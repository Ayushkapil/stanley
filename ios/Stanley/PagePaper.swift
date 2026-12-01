import QuartzCore
import SwiftUI
import UIKit

// The page as an object (build 96, board P2): cool white paper, not cream,
// with depth. Its colors are the page's own, here, and not `Atmosphere`'s
// or `BookPaper`'s: the widget, the month and the moods still read the
// cream until the room's polish pass.
//
// What doesn't move is drawn once into an image per size and room, never
// as live layers: the sheet itself (its tooth, the bow, the gutter, the
// lit edge, the lifted corner) and the stack it lies on (the sheets under
// it, the block of pages down its right edge, its shadow on the desk). A
// page turning under a finger is then one image sliding over another.

enum PagePaper {
    // MARK: the palette

    /// The paper: #FCFCFE; in the dark a cool charcoal, #18191D.
    static let pageUI = dynamic(0xFCFCFE, 0x18191D)
    static let page = Color(pageUI)
    /// What's printed on the page and isn't the writer's ink: #656972.
    static let secondaryUI = dynamic(0x656972, 0x9A9EA8)
    static let secondary = Color(secondaryUI)
    /// The ruled lines, cool and faint.
    static let ruleUI = UIColor {
        $0.userInterfaceStyle == .dark
            ? UIColor(white: 1, alpha: 0.06)
            : UIColor(red: 33 / 255, green: 36 / 255, blue: 44 / 255, alpha: 0.09)
    }
    static let rule = Color(ruleUI)
    /// Shadows are cool: rgba(50,54,64) in daylight, black in the dark.
    static let shadowUI = UIColor {
        $0.userInterfaceStyle == .dark ? .black : UIColor(red: 50 / 255, green: 54 / 255, blue: 64 / 255, alpha: 1)
    }

    /// The three inks on this paper. Black is #21242C; the second pen is
    /// violet (#75679C), still stored as "blue"; the red is softer,
    /// #B55A4B. In the dark each is lifted to read on the charcoal.
    static func ink(_ ink: Ink, dark: Bool) -> UIColor {
        switch (ink, dark) {
        case (.black, false): rgb(0x21242C)
        case (.blue, false): rgb(0x75679C)
        case (.red, false): rgb(0xB55A4B)
        case (.black, true): rgb(0xE6E8EE)
        case (.blue, true): rgb(0xA89BD4)
        case (.red, true): rgb(0xD98877)
        }
    }

    /// The block of pages seen in cross-section: its two stripes, and the
    /// very next sheet, a shade off the page.
    static let blockLightUI = dynamic(0xFDFDFF, 0x2A2C32)
    static let blockDarkUI = dynamic(0xD5D8DF, 0x121317)
    static let nextUI = dynamic(0xF1F2F6, 0x202126)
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
    @MainActor static func sheet(width: CGFloat, height: CGFloat, dark: Bool) -> UIImage {
        let tall = max(sheetStep, (height / sheetStep).rounded(.up) * sheetStep)
        return cached(.init(kind: 0, w: width, h: tall, dark: dark)) {
            drawSheet(CGSize(width: width, height: tall), dark: dark)
        }
    }

    static let sheetStep: CGFloat = 256

    /// The stack the sheet lies on, from the page's top-left corner, to be
    /// stretched to the page's height plus `margin` along `stackCaps`.
    @MainActor static func stack(width: CGFloat, dark: Bool) -> UIImage {
        cached(.init(kind: 1, w: width, h: stackHeight, dark: dark)) {
            drawStack(CGSize(width: width, height: stackHeight), dark: dark)
        }
    }

    /// The stack's image is drawn for a page this tall; everything between
    /// its top caps (the sheets' and the block's corners) and its foot
    /// (the shadows) is the same from one row to the next.
    static let stackHeight: CGFloat = 120
    static let stackCaps = EdgeInsets(top: 24, leading: 0, bottom: stackHeight + margin.height - 25, trailing: 0)

    /// The corner at the sheet's foot, lifted.
    @MainActor static func corner(dark: Bool) -> UIImage {
        cached(.init(kind: 2, w: cornerSide, h: cornerSide, dark: dark)) { drawCorner(dark: dark) }
    }

    static let cornerSide: CGFloat = 46

    private struct Key: Hashable {
        let kind: Int
        let w: CGFloat
        let h: CGFloat
        let dark: Bool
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
        if images.count >= 12 { images.removeAll() }
        let began = CACurrentMediaTime()
        let image = draw()
        drawn.append((CACurrentMediaTime() - began) * 1000)
        #if DEBUG
        drawnKeys.append("\(key.kind):\(Int(key.w))x\(Int(key.h))\(key.dark ? "d" : "")=\(Int(drawn.last ?? 0))ms")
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

    private static func tooth(dark: Bool) -> CGImage? {
        if let made = dark ? darkTooth : lightTooth { return made }
        let side = toothSide
        let tile = renderer(CGSize(width: side, height: side), opaque: true).image { context in
            let cg = context.cgContext
            cg.setFillColor(pageUI.resolved(dark).cgColor)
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
        if dark { darkTooth = tile } else { lightTooth = tile }
        return tile
    }

    nonisolated(unsafe) private static var lightTooth: CGImage?
    nonisolated(unsafe) private static var darkTooth: CGImage?

    private static func drawSheet(_ size: CGSize, dark: Bool) -> UIImage {
        renderer(size, opaque: true).image { context in
            let cg = context.cgContext
            let rect = CGRect(origin: .zero, size: size)
            let (w, h) = (size.width, size.height)
            if let tooth = tooth(dark: dark) {
                lay(tooth, side: toothSide, over: size, in: cg)
            } else {
                cg.setFillColor(pageUI.resolved(dark).cgColor)
                cg.fill(rect)
            }

            // The bow: darker at the gutter, brightest a quarter across,
            // falling off at the outer edge.
            let cool = UIColor(red: 80 / 255, green: 84 / 255, blue: 96 / 255, alpha: 1)
            let shade = dark ? UIColor.black : cool
            let light = UIColor.white
            linear(cg, from: .zero, to: CGPoint(x: w, y: 0), stops: dark ? [
                (0, shade.withAlphaComponent(0.45)), (0.07, shade.withAlphaComponent(0.14)),
                (0.26, light.withAlphaComponent(0.035)), (0.58, light.withAlphaComponent(0.01)),
                (0.94, shade.withAlphaComponent(0.12)), (1, shade.withAlphaComponent(0.24)),
            ] : [
                (0, shade.withAlphaComponent(0.20)), (0.07, shade.withAlphaComponent(0.05)),
                (0.26, light.withAlphaComponent(0.5)), (0.58, light.withAlphaComponent(0.1)),
                (0.94, shade.withAlphaComponent(0.07)), (1, shade.withAlphaComponent(0.13)),
            ])

            // The gutter, sunk where the page meets the binding.
            cg.saveGState()
            cg.clip(to: CGRect(x: 0, y: 0, width: 3, height: h))
            linear(cg, from: .zero, to: CGPoint(x: 3, y: 0), stops: [
                (0, shade.withAlphaComponent(dark ? 0.6 : 0.40)), (1, shade.withAlphaComponent(0)),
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
    /// sheets under it (build 96): the tip catches the light, and just
    /// behind it the lifted paper casts a soft shadow back onto the sheet.
    /// No crease and no fold: not a curl.
    private static func drawCorner(dark: Bool) -> UIImage {
        let side = cornerSide
        return renderer(CGSize(width: side, height: side)).image { context in
            let cg = context.cgContext
            let (w, h) = (side, side)
            let cast = dark ? UIColor.black : shadowUI.resolved(false)
            let light = UIColor.white
            cg.saveGState()
            cg.translateBy(x: w, y: h)
            cg.scaleBy(x: 46, y: 46)
            radial(cg, stops: [
                (0, cast.withAlphaComponent(0)), (0.42, cast.withAlphaComponent(0)),
                (0.6, cast.withAlphaComponent(dark ? 0.3 : 0.12)), (1, cast.withAlphaComponent(0)),
            ])
            cg.restoreGState()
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

    private static func drawStack(_ size: CGSize, dark: Bool) -> UIImage {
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
                (0, cast.withAlphaComponent(dark ? 0.6 : 0.30)), (0.55, cast.withAlphaComponent(dark ? 0.3 : 0.14)),
                (0.85, cast.withAlphaComponent(0)),
            ])
            cg.restoreGState()

            // Three sheets under it, each a little further down and right.
            let sheets: [(CGFloat, CGFloat, UInt32, UInt32)] = [
                (12, 8, 0xD3D6DD, 0x141518), (8, 5, 0xE3E5EB, 0x1A1B1F), (4, 2, 0xF1F2F6, 0x202126),
            ]
            for (inset, past, day, night) in sheets {
                let rect = CGRect(x: inset, y: inset, width: w - inset + past, height: h - inset + past)
                cg.addPath(outline(rect))
                cg.setFillColor(rgb(dark ? night : day).cgColor)
                cg.fillPath()
            }

            // The block of pages down the right edge, seen in cross-section.
            let block = CGRect(x: w, y: 6, width: 9, height: h)
            cg.saveGState()
            cg.addPath(UIBezierPath(roundedRect: block, byRoundingCorners: [.topRight, .bottomRight], cornerRadii: CGSize(width: 2, height: 2)).cgPath)
            cg.clip()
            cg.setFillColor(blockDarkUI.resolved(dark).cgColor)
            cg.fill(block)
            cg.setFillColor(blockLightUI.resolved(dark).cgColor)
            var x = block.minX
            while x < block.maxX {
                cg.fill(CGRect(x: x, y: block.minY, width: 1, height: block.height))
                x += 2
            }
            // Its inside edge in shade, where it turns under the page.
            linear(cg, from: CGPoint(x: block.minX, y: 0), to: CGPoint(x: block.minX + 4, y: 0), stops: [
                (0, cast.withAlphaComponent(dark ? 0.5 : 0.22)), (1, cast.withAlphaComponent(0)),
            ])
            cg.restoreGState()

            // Where the page's corner lifts off them, its shadow falls a
            // little deeper on the sheets beneath.
            cg.saveGState()
            cg.translateBy(x: w - 3, y: h + 2)
            cg.scaleBy(x: 20, y: 14)
            radial(cg, stops: [
                (0, cast.withAlphaComponent(dark ? 0.5 : 0.24)), (1, cast.withAlphaComponent(0)),
            ])
            cg.restoreGState()

            // The page's own shadow on them: close and small, and longer
            // and softer at its foot.
            let page = outline(CGRect(origin: .zero, size: size))
            cg.saveGState()
            cg.setShadow(offset: CGSize(width: 0, height: 1), blur: 2, color: cast.withAlphaComponent(dark ? 0.5 : 0.16).cgColor)
            cg.addPath(page)
            cg.setFillColor(pageUI.resolved(dark).cgColor)
            cg.fillPath()
            cg.restoreGState()
            cg.saveGState()
            cg.setShadow(offset: CGSize(width: 0, height: 14), blur: 13, color: cast.withAlphaComponent(dark ? 0.7 : 0.45).cgColor)
            cg.addPath(outline(CGRect(x: 16, y: 16, width: w - 32, height: h - 32)))
            cg.setFillColor(pageUI.resolved(dark).cgColor)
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
    /// Its name on the page: the second pen is violet now. It's still
    /// stored as "blue", so pages already written keep their ink.
    var pageName: String { self == .blue ? "Violet" : name }
}

/// The paper of the page, one image (`PagePaper.sheet`) shown from its
/// top, and with `lifted` its corner, where the whole page lies on the desk
/// (the landing). In the opened book the page runs on under the tab bar,
/// so it has no corner there to lift.
struct PaperSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    let size: CGSize
    var lifted = true

    var body: some View {
        let dark = colorScheme == .dark
        Image(uiImage: PagePaper.sheet(width: size.width, height: size.height, dark: dark))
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
    let size: CGSize

    var body: some View {
        Image(uiImage: PagePaper.stack(width: size.width, dark: colorScheme == .dark))
            .resizable(capInsets: PagePaper.stackCaps, resizingMode: .stretch)
            .frame(width: size.width + PagePaper.margin.width, height: size.height + PagePaper.margin.height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
