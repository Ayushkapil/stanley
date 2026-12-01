import UIKit

// The page's three marks and its photos in the words (build 91). A paper
// journal does three things to its words: a first line set bigger, a word
// pressed harder, a highlighter across a phrase. Nothing else: no lists, no
// quotes, no colours to choose. A photo sits where it was put, on a line of
// its own, and the words go on beneath it, so no two pages are laid out the
// same. Kept on the server as plain words and ranges over them
// (`journal_pages.marks`, `page_photos.at`); sent both ways as pieces.

extension NSAttributedString.Key {
    /// Which of the three inks a stretch of a page being written is in.
    /// The color is drawn from it; this is what's read back when the page
    /// is kept, since a color that changes with the room can't be compared.
    static let ink = NSAttributedString.Key("stanley.ink")
    /// Pressed harder: the hand's bold.
    static let pageBold = NSAttributedString.Key("stanley.b")
    /// A highlighter across the words.
    static let pageHighlight = NSAttributedString.Key("stanley.hl")
    /// The line set larger and heavier: a heading, the whole line.
    static let pageHeading = NSAttributedString.Key("stanley.h")
    /// Rapid logging (build 96): the mark the line begins with, a
    /// `PageLog`'s raw value, on every word of the line. The mark is drawn
    /// in the margin it opens (`HighlightLayoutManager`); it's never a
    /// character in the words.
    static let pageLog = NSAttributedString.Key("stanley.log")
    /// A line break put in only so a photo stands on a line of its own.
    /// It isn't the writer's: it's never kept.
    static let pageSeam = NSAttributedString.Key("stanley.seam")
}

enum PageMarks {
    /// How much larger a heading is than the hand.
    static let headingScale: CGFloat = 1.28

    /// The highlighter: a warm translucent yellow, softer in the dark.
    static let highlight = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 200 / 255, green: 160 / 255, blue: 60 / 255, alpha: 0.34)
            : UIColor(red: 250 / 255, green: 214 / 255, blue: 100 / 255, alpha: 0.55)
    }

    static func lineStyle(_ pitch: CGFloat, indent: CGFloat = 0) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.minimumLineHeight = pitch
        style.maximumLineHeight = pitch
        style.firstLineHeadIndent = indent
        style.headIndent = indent
        return style
    }

    /// How far a logged line's words stand in from the margin: room for
    /// the mark and a space after it, by the hand's size.
    static func logIndent(_ fontSize: CGFloat) -> CGFloat { (fontSize * 1.05).rounded() }

    /// What a stretch of a page's words carries: the hand in its ink, a
    /// line exactly as tall as the rules are apart, and its marks. A
    /// heading is set larger and in the bold hand on the same one line,
    /// lowered so it sits on the rule like the rest.
    static func attributes(
        fontSize: CGFloat, pitch: CGFloat, ink: Ink, color: UIColor? = nil,
        bold: Bool = false, highlight: Bool = false, heading: Bool = false, log: PageLog? = nil
    ) -> [NSAttributedString.Key: Any] {
        let hand = BookHand.font(fontSize)
        var out: [NSAttributedString.Key: Any] = [
            .foregroundColor: color ?? ink.pageUI,
            .paragraphStyle: lineStyle(pitch, indent: log == nil ? 0 : logIndent(fontSize)),
            .ink: ink.rawValue,
        ]
        if let log { out[.pageLog] = log.rawValue }
        if heading {
            let head = BookHand.font((fontSize * headingScale).rounded(), bold: true)
            out[.font] = head
            out[.pageHeading] = true
            let drop = abs(head.descender) - abs(hand.descender)
            if drop > 0 { out[.baselineOffset] = -drop }
        } else {
            out[.font] = BookHand.font(fontSize, bold: bold)
        }
        if bold { out[.pageBold] = true }
        if highlight {
            out[.pageHighlight] = true
            out[.backgroundColor] = Self.highlight
        }
        return out
    }
}

// MARK: - The highlighter

/// Draws a highlight as a highlighter does: a band through the words'
/// middle, not a box the height of the line.
final class HighlightLayoutManager: NSLayoutManager {
    override func fillBackgroundRectArray(
        _ rectArray: UnsafePointer<CGRect>, count rectCount: Int,
        forCharacterRange charRange: NSRange, color: UIColor
    ) {
        guard let storage = textStorage, charRange.location < storage.length,
              let context = UIGraphicsGetCurrentContext()
        else {
            return super.fillBackgroundRectArray(rectArray, count: rectCount, forCharacterRange: charRange, color: color)
        }
        let font = (storage.attribute(.font, at: charRange.location, effectiveRange: nil) as? UIFont)
            ?? BookHand.font(17)
        let lowered = (storage.attribute(.baselineOffset, at: charRange.location, effectiveRange: nil) as? CGFloat) ?? 0
        let descent = abs(font.descender)
        context.saveGState()
        color.setFill()
        for i in 0..<rectCount {
            let rect = rectArray[i]
            guard rect.width > 0.5 else { continue }
            // The line's baseline, where the words stand.
            let baseline = rect.maxY - descent - lowered
            let top = baseline - font.xHeight * 1.3
            let bottom = baseline + descent * 0.35
            let band = CGRect(x: rect.minX - 1, y: top, width: rect.width + 2, height: max(2, bottom - top))
            UIBezierPath(roundedRect: band, cornerRadius: 2).fill()
        }
        context.restoreGState()
    }

    /// The logging marks (build 96): each logged line's mark in the margin
    /// its indent opens, on the line's first row only.
    override func drawGlyphs(forGlyphRange glyphsToShow: NSRange, at origin: CGPoint) {
        super.drawGlyphs(forGlyphRange: glyphsToShow, at: origin)
        guard let storage = textStorage, storage.length > 0 else { return }
        let chars = characterRange(forGlyphRange: glyphsToShow, actualGlyphRange: nil)
        let ns = storage.string as NSString
        storage.enumerateAttribute(.pageLog, in: chars) { value, range, _ in
            guard let raw = value as? String, let log = PageLog(rawValue: raw) else { return }
            // Each line in the run that begins in it.
            var at = range.location
            while at < NSMaxRange(range) {
                if at == 0 || [0x0A, 0x0D, 0x2029].contains(ns.character(at: at - 1)) {
                    draw(log, at: at, storage: storage, origin: origin)
                }
                let next = ns.range(of: "\n", options: [], range: NSRange(location: at, length: NSMaxRange(range) - at))
                if next.location == NSNotFound { break }
                at = next.location + 1
            }
        }
    }

    private func draw(_ log: PageLog, at index: Int, storage: NSTextStorage, origin: CGPoint) {
        let glyph = glyphIndexForCharacter(at: index)
        guard glyph < numberOfGlyphs else { return }
        let fragment = lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
        let font = (storage.attribute(.font, at: index, effectiveRange: nil) as? UIFont) ?? BookHand.font(17)
        let color = (storage.attribute(.foregroundColor, at: index, effectiveRange: nil) as? UIColor) ?? .label
        let baseline = fragment.minY + location(forGlyphAt: glyph).y
        // A heading's mark is the hand's size, not the heading's.
        let size = (font.pointSize / (storage.attribute(.pageHeading, at: index, effectiveRange: nil) != nil ? PageMarks.headingScale : 1))
        PageMarks.drawLog(
            log, x: origin.x + fragment.minX, baseline: origin.y + baseline,
            font: BookHand.font(size.rounded()), color: color
        )
    }
}

// MARK: - The logging marks

extension PageMarks {
    /// One of the three marks, drawn in a line's margin: `x` where its
    /// margin begins, `baseline` the line's, in the line's ink and hand.
    static func drawLog(_ log: PageLog, x: CGFloat, baseline: CGFloat, font: UIFont, color: UIColor) {
        // Centred where a lowercase letter's middle is, a little in from
        // the margin; sized by the hand, as a pen would make it.
        let size = font.pointSize
        let center = CGPoint(x: x + (size * 0.32).rounded(), y: baseline - font.xHeight * 0.5)
        color.set()
        switch log {
        case .dot:
            let r = max(2, size * 0.13)
            UIBezierPath(ovalIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)).fill()
        case .ring:
            let r = max(2.4, size * 0.16)
            let ring = UIBezierPath(ovalIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            ring.lineWidth = max(1, size * 0.07)
            ring.stroke()
        case .dash:
            let half = max(3, size * 0.22)
            let dash = UIBezierPath()
            dash.move(to: CGPoint(x: center.x - half, y: center.y))
            dash.addLine(to: CGPoint(x: center.x + half, y: center.y))
            dash.lineWidth = max(1.1, size * 0.08)
            dash.lineCapStyle = .round
            dash.stroke()
        }
    }
}

// MARK: - A photo in the words

/// A photo where its writer put it: on a line of its own as wide as the
/// column, whole lines tall so the words beneath stay on the rules. Drawn
/// with the design system's page photograph (radius-sm, shadow-photo, a
/// slight lean), off to one side or the other by the photo, the same for
/// everyone who reads it.
final class PagePrint: NSTextAttachment {
    /// The photo's id, or "pending:…" for one put on but not yet sent.
    let key: String
    let aspect: CGFloat
    let turn: CGFloat
    let url: URL?
    /// The size of the line it stands on, and of the photo on it.
    let line: CGSize
    let photo: CGSize
    let pitch: CGFloat
    private(set) var picture: UIImage?
    private var drawn: (CGSize, Bool, Bool, UIImage)?
    /// Where across the column it sits: left, a little right of the
    /// middle, or right. Set by its page (`PageText.seat`): from the
    /// day and its place among the page's photos, so the page being
    /// written and the page read agree, and a page's two differ.
    private(set) var place: Int

    func move(to place: Int) {
        guard place != self.place else { return }
        self.place = place
        drawn = nil
    }

    /// The most of a column a photo takes, and the lines it's measured in.
    static func size(aspect: CGFloat, width: CGFloat, pitch: CGFloat, most: CGFloat) -> (photo: CGSize, line: CGSize) {
        let shape = min(max(aspect, 0.4), 2.5)
        var w = width * (shape >= 1 ? 0.72 : 0.5)
        var h = w / shape
        let cap = max(pitch * 3, min(pitch * 9, most - pitch))
        if h > cap {
            h = cap
            w = h * shape
        }
        let rows = max(2, ((h + 14) / pitch).rounded(.up))
        return (CGSize(width: w, height: h), CGSize(width: width, height: rows * pitch))
    }

    init(key: String, aspect: CGFloat, turn: CGFloat, url: URL?, image: UIImage?, width: CGFloat, pitch: CGFloat, most: CGFloat) {
        self.key = key
        self.aspect = aspect
        self.turn = turn
        self.url = url
        self.picture = image
        let size = Self.size(aspect: aspect, width: width, pitch: pitch, most: most)
        self.line = size.line
        self.photo = size.photo
        self.pitch = pitch
        self.place = key.unicodeScalars.reduce(0) { $0 &+ Int($1.value) } % 3
        super.init(data: nil, ofType: nil)
        if image == nil, let url { PageArt.load(url) }
    }

    /// The same photo, smaller: `rows` lines tall.
    private init(_ other: PagePrint, rows: CGFloat) {
        key = other.key
        aspect = other.aspect
        turn = other.turn
        url = other.url
        picture = other.picture
        pitch = other.pitch
        place = other.place
        let shape = min(max(other.aspect, 0.4), 2.5)
        let h = rows * other.pitch - 14
        photo = CGSize(width: min(h * shape, other.photo.width), height: min(h, other.photo.height))
        line = CGSize(width: other.line.width, height: rows * other.pitch)
        super.init(data: nil, ofType: nil)
    }

    /// The photo made to fit the room left at the foot of a page, when
    /// it's too tall for it and there's room for one at least three
    /// lines tall; nil otherwise, and it goes over to the next page.
    func fitting(_ room: CGFloat) -> PagePrint? {
        let rows = (room / pitch).rounded(.down)
        guard rows >= 4, rows * pitch < line.height else { return nil }
        return PagePrint(self, rows: rows)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    var isPending: Bool { key.hasPrefix("pending:") }

    override func attachmentBounds(
        for textContainer: NSTextContainer?, proposedLineFragment lineFrag: CGRect,
        glyphPosition position: CGPoint, characterIndex charIndex: Int
    ) -> CGRect {
        let hand = BookHand.font(17)
        let font = (textContainer?.layoutManager?.textStorage?.attribute(.font, at: charIndex, effectiveRange: nil) as? UIFont) ?? hand
        // Its foot on the line's foot, so the line is exactly its height.
        return CGRect(x: 0, y: font.descender, width: max(1, min(line.width, lineFrag.width) - 1), height: line.height)
    }

    override func image(forBounds imageBounds: CGRect, textContainer: NSTextContainer?, characterIndex charIndex: Int) -> UIImage? {
        if picture == nil, let url, let loaded = PageArt.image(url) { picture = loaded }
        let dark = UITraitCollection.current.userInterfaceStyle == .dark
        if let drawn, drawn.0 == imageBounds.size, drawn.1 == (picture != nil), drawn.2 == dark { return drawn.3 }
        let made = render(imageBounds.size, dark: dark)
        drawn = (imageBounds.size, picture != nil, dark, made)
        return made
    }

    private func render(_ size: CGSize, dark: Bool) -> UIImage {
        let shape = min(max(aspect, 0.4), 2.5)
        let h = min(photo.height, size.height - 12, (size.width - 12) / shape)
        let fit = CGSize(width: h * shape, height: h)
        let room = size.width - fit.width - 12
        let x = 6 + room * [0.04, 0.62, 0.96][place]
        let rect = CGRect(x: x, y: (size.height - fit.height) / 2, width: fit.width, height: fit.height)
        let format = UIGraphicsImageRendererFormat.preferred()
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            cg.translateBy(x: rect.midX, y: rect.midY)
            cg.rotate(by: turn * .pi / 180)
            cg.translateBy(x: -rect.midX, y: -rect.midY)
            let path = UIBezierPath(roundedRect: rect, cornerRadius: 6)
            if !dark {
                // shadow-photo: 0 2px 5px, a warm brown at 18%.
                cg.setShadow(offset: CGSize(width: 0, height: 2), blur: 5,
                             color: UIColor(red: 80 / 255, green: 65 / 255, blue: 40 / 255, alpha: 0.18).cgColor)
            }
            (dark ? UIColor(white: 0.25, alpha: 1) : UIColor(red: 0.93, green: 0.9, blue: 0.84, alpha: 1)).setFill()
            path.fill()
            cg.setShadow(offset: .zero, blur: 0, color: nil)
            guard let picture else { return }
            cg.saveGState()
            path.addClip()
            // Filled, the middle kept.
            let scale = max(rect.width / picture.size.width, rect.height / picture.size.height)
            let drawn = CGSize(width: picture.size.width * scale, height: picture.size.height * scale)
            picture.draw(in: CGRect(x: rect.midX - drawn.width / 2, y: rect.midY - drawn.height / 2,
                                    width: drawn.width, height: drawn.height))
            cg.restoreGState()
        }
    }
}

// MARK: - Fetching a page's photos

/// A page's photos for drawing in its words, kept by blob path like every
/// other photo (`PhotoMemory`, then `PhotoDisk`, then the network). When
/// one arrives, the pages showing it are told to draw again.
enum PageArt {
    static let arrived = Notification.Name("stanley.pageArt.arrived")
    @MainActor private static var asked: Set<String> = []

    static func image(_ url: URL) -> UIImage? { PhotoMemory.image(for: url) }

    static func load(_ url: URL) {
        Task { @MainActor in
            guard PhotoMemory.image(for: url) == nil, !asked.contains(url.path) else { return }
            asked.insert(url.path)
            defer { asked.remove(url.path) }
            let path = url.path
            var image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
                guard let data = PhotoDisk.shared.read(path) else { return nil }
                return await UIImage(data: data)?.byPreparingForDisplay()
            }.value
            if image == nil, let (data, response) = try? await URLSession.shared.data(from: url),
               let status = (response as? HTTPURLResponse)?.statusCode, (200..<300).contains(status) {
                image = await UIImage(data: data)?.byPreparingForDisplay()
                if image != nil { Task.detached(priority: .utility) { PhotoDisk.shared.write(data, for: path) } }
            }
            guard let image else { return }
            PhotoMemory.keep(image, for: url)
            NotificationCenter.default.post(name: arrived, object: nil)
        }
    }
}

// MARK: - Setting a page

enum PageText {
    /// A page as words to draw or write on: each piece in its ink and
    /// marks, each photo where it sits on a line of its own. `includeUnplaced`
    /// puts photos from before build 91, which have no place in the words,
    /// at the top (the editor, where they can be moved); the book shows
    /// those in their band over the words, as it always did.
    static func build(
        _ pieces: [PagePiece], photos: [PagePhoto], fontSize: CGFloat, pitch: CGFloat, width: CGFloat, most: CGFloat,
        url: (PagePhoto) -> URL?, includeUnplaced: Bool, seed: String, pending: [String: UIImage] = [:]
    ) -> NSAttributedString {
        let byId = Dictionary(photos.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var list = pieces
        if includeUnplaced {
            let placed = Set(pieces.compactMap(\.photo))
            let loose = photos.filter { !placed.contains($0.id) }.map { PagePiece.photo($0.id) }
            list = loose + list
        }
        let out = NSMutableAttributedString()
        let plain = PageMarks.attributes(fontSize: fontSize, pitch: pitch, ink: .black)
        for piece in list {
            switch piece {
            case .words(let w):
                out.append(NSAttributedString(string: w.text, attributes: PageMarks.attributes(
                    fontSize: fontSize, pitch: pitch, ink: Ink.named(w.ink),
                    bold: w.bold, highlight: w.highlight, heading: w.heading, log: w.log
                )))
            case .photo(let id):
                let attachment: PagePrint
                if let photo = byId[id] {
                    let link = url(photo)
                    attachment = PagePrint(
                        key: id, aspect: photo.aspect, turn: photo.turn, url: link,
                        image: link.flatMap(PageArt.image), width: width, pitch: pitch, most: most
                    )
                } else if let image = pending[id] {
                    attachment = PagePrint(
                        key: id, aspect: image.size.width / max(image.size.height, 1), turn: pendingTurn(id),
                        url: nil, image: image, width: width, pitch: pitch, most: most
                    )
                } else {
                    continue
                }
                out.append(photoLine(attachment, plain: plain))
            }
        }
        seat(out, plain: plain, seed: seed)
        return out
    }

    /// The character that stands for a photo, on a line exactly its height.
    static func photoLine(_ print: PagePrint, plain: [NSAttributedString.Key: Any]) -> NSAttributedString {
        var attributes = plain
        attributes[.attachment] = print
        attributes[.paragraphStyle] = PageMarks.lineStyle(print.line.height)
        attributes.removeValue(forKey: .ink)
        return NSAttributedString(string: "\u{FFFC}", attributes: attributes)
    }

    /// Puts each photo on a line of its own, with breaks that aren't the
    /// writer's (`.pageSeam`) where it shares one with words. Returns how
    /// many characters went in before `caret`, so a cursor can keep its place.
    @discardableResult
    static func seat(_ text: NSMutableAttributedString, plain: [NSAttributedString.Key: Any], caret: Int? = nil, seed: String? = nil) -> Int {
        var shift = 0
        var i = 0
        var ordinal = 0
        let start = seed.map { $0.unicodeScalars.reduce(0) { $0 &+ Int($1.value) } } ?? 0
        var seamAttributes = plain
        seamAttributes[.pageSeam] = true
        let seam = NSAttributedString(string: "\n", attributes: seamAttributes)
        while i < text.length {
            let ns = text.string as NSString
            guard ns.character(at: i) == 0xFFFC, let print = text.attribute(.attachment, at: i, effectiveRange: nil) as? PagePrint else {
                i += 1
                continue
            }
            if i > 0, ns.character(at: i - 1) != 0x0A {
                text.insert(seam, at: i)
                if let caret, i < caret + shift { shift += 1 }
                i += 1
            }
            // Its line is its height again: a text storage gives every
            // character of a paragraph the first one's style, so a photo
            // that shared a line with words, even for a moment, had theirs.
            text.addAttribute(.paragraphStyle, value: PageMarks.lineStyle(print.line.height), range: NSRange(location: i, length: 1))
            // Its side: the day's, then the other ones in turn.
            if seed != nil { print.move(to: (start + ordinal) % 3) }
            ordinal += 1
            let after = i + 1
            // A photo is never the last thing: there's always a line
            // under it to go on writing on.
            if after >= text.length || (text.string as NSString).character(at: after) != 0x0A {
                text.insert(seam, at: after)
                if let caret, after <= caret + shift { shift += 1 }
            }
            i = after
        }
        return shift
    }

    /// The words of a page, read aloud: what stands for a photo isn't
    /// read as a character.
    static func spoken(_ text: NSAttributedString) -> String {
        text.string.replacingOccurrences(of: "\u{FFFC}", with: "")
    }

    /// A photo pasted or put on, no bigger than it needs to be: the
    /// server makes its own copies, and a phone's full-size photo would
    /// only be a slower upload.
    static func shrink(_ image: UIImage, longest: CGFloat) -> UIImage {
        let size = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let scale = min(1, longest / max(size.width, size.height, 1))
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { context in
            // A picture with see-through parts is on white, not black.
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: target))
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    /// A lean for a photo just put on, before the server has given it one.
    static func pendingTurn(_ key: String) -> CGFloat {
        let n = key.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }
        return CGFloat(n % 21 - 10) / 10
    }

    /// The page as pieces, read back from words being written: the
    /// writer's words with their inks and marks, each photo as a marker.
    /// Breaks put in for a photo are left out, and so is any mark on a
    /// line's end. Not trimmed: `PagePiece.canonical` does that.
    static func pieces(of text: NSAttributedString, pen: Ink) -> [PagePiece] {
        var out: [PagePiece] = []
        let ns = text.string as NSString
        let whole = NSRange(location: 0, length: text.length)
        text.enumerateAttributes(in: whole) { attributes, range, _ in
            if let print = attributes[.attachment] as? PagePrint {
                for _ in 0..<range.length { out.append(.photo(print.key)) }
                return
            }
            if attributes[.pageSeam] != nil { return }
            var words = ns.substring(with: range)
            words = words.replacingOccurrences(of: "\u{FFFC}", with: "")
            guard !words.isEmpty else { return }
            let ink = (attributes[.ink] as? String).flatMap(Ink.init(rawValue:)) ?? pen
            out.append(.words(PageWords(
                ink: ink.rawValue, text: words,
                bold: attributes[.pageBold] != nil,
                highlight: attributes[.pageHighlight] != nil,
                heading: attributes[.pageHeading] != nil,
                log: (attributes[.pageLog] as? String).flatMap(PageLog.init(rawValue:))
            )))
        }
        return out
    }
}

// MARK: - A shape to write in

/// A way into a blank page (build 93, from the brief of 2026-12-01, "Add
/// writing shapes to the page editor"). Not a template and not a kind of
/// page: a shape puts a few plain headings on the page, in the heading
/// mark every page already has, and then it's gone. Nothing anywhere
/// remembers which was chosen; what's kept is the headings, which are the
/// writer's to type over or delete like any others. Undone by clearing the
/// page, as anything written is.
enum PageShape: String, CaseIterable, Identifiable {
    case threeThings
    case happenedFelt
    case letter
    /// The blank page, as every page begins.
    case nothing

    var id: String { rawValue }

    /// As it's offered.
    var title: String {
        switch self {
        case .threeThings: "Three things"
        case .happenedFelt: "What happened / how it felt"
        case .letter: "A letter to someone"
        case .nothing: "Nothing in particular"
        }
    }

    /// The headings it puts on the page, top to bottom. None names the
    /// shape: a page says nothing about how it was begun.
    var headings: [String] {
        switch self {
        case .threeThings: ["One", "Two", "Three"]
        case .happenedFelt: ["What happened", "How it felt"]
        case .letter: ["Dear "]
        case .nothing: []
        }
    }

    /// The page it begins, in the pen in hand: each heading on its own
    /// line with an empty line under it to write on. A letter's one
    /// heading has none: its name is written on the heading's own line.
    func pieces(ink: Ink) -> [PagePiece] {
        var out: [PagePiece] = []
        for (i, heading) in headings.enumerated() {
            if i > 0 { out.append(.words(PageWords(ink: ink.rawValue, text: "\n"))) }
            out.append(.words(PageWords(ink: ink.rawValue, text: heading, heading: true)))
            if self != .letter { out.append(.words(PageWords(ink: ink.rawValue, text: "\n"))) }
        }
        return out
    }

    /// Where the cursor goes once it's laid down, in UTF-16 units: on the
    /// empty line under the first heading, or after a letter's "Dear ".
    var caret: Int {
        guard let first = headings.first else { return 0 }
        let length = (first as NSString).length
        return self == .letter ? length : length + 1
    }
}
