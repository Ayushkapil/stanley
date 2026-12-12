import SwiftUI
import UIKit

// Writing a page (build 46; a full-screen cover in build 45). The page is
// written where it lies: a tap on today's page and the cursor is in it, the
// same paper, the same rules, the same date at its head, the three inks
// along its foot, riding up over the keyboard. Done keeps it at today's
// date. There is one page a day: writing today's again replaces what was
// there. No counter and no limit shown: it's a journal.

/// The ink a new page starts in: the last one used.
enum InkWell {
    static let key = "stanley.journal.ink"

    static var last: Ink {
        get { Ink.named(UserDefaults.standard.string(forKey: key)) }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }
}

/// The page being written on: a text view whose lines are exactly as far
/// apart as the rules drawn under them, so the words sit on the paper's
/// lines as they will in the book.
/// A way to ask the page being written what's on it, once writing is done.
final class EditorHandle {
    weak var view: RuledTextView?
}

private struct RuledEditor: UIViewRepresentable {
    @Environment(AppState.self) private var state
    /// What's on the page, for whoever needs to know whether anything is.
    /// The page itself is the text view's; nothing is set back into it.
    @Binding var text: String
    /// The pen in hand.
    let ink: Ink
    /// What the page held when writing began: its words with their inks
    /// and marks, and its photos where they sit (build 91).
    let start: [PagePiece]
    let photos: [PagePhoto]
    let handle: EditorHandle
    let layout: BookLayout
    /// The most a page holds. Far past a day's writing; never shown.
    let limit: Int
    /// Room left above the first line: a line's worth while a suggestion
    /// sits over a new page (build 63), none otherwise.
    var lead: CGFloat = 0
    /// A photo put on a page that already has its two.
    var full: () -> Void = {}
    /// The page's day: which side its photos sit on follows from it.
    var day: String = ""

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> RuledTextView {
        // The words begin and end where the page's do.
        let view = RuledTextView(
            fontSize: layout.fontSize, left: layout.left, right: layout.width - layout.right,
            column: layout.textWidth, most: layout.textHeight
        )
        view.delegate = context.coordinator
        view.full = full
        view.seed = day
        let api = state.api
        view.load(start, photos: photos, url: { api.absoluteURL($0.url) }, pen: ink)
        view.settle(lead: lead, sliding: false)
        handle.view = view
        return view
    }

    func updateUIView(_ view: RuledTextView, context: Context) {
        context.coordinator.parent = self
        view.full = full
        if view.ink != ink { view.use(ink) }
        if view.lead != lead { view.settle(lead: lead, sliding: true) }
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: RuledEditor
        init(_ parent: RuledEditor) { self.parent = parent }

        func textViewDidChange(_ textView: UITextView) {
            guard let view = textView as? RuledTextView else { return }
            view.mend()
            parent.text = view.words
            view.layRules()
            view.refreshBar()
        }

        /// Wherever the cursor is put, what's written next is in the pen
        /// in hand. (Left alone, a text view takes up the ink of whatever
        /// the cursor lands beside.)
        func textViewDidChangeSelection(_ textView: UITextView) {
            (textView as? RuledTextView)?.takeUpPen()
        }

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            if text.isEmpty, let view = textView as? RuledTextView, view.backOverPhoto(range) { return false }
            let fits = (textView.text as NSString).length - range.length + (text as NSString).length <= parent.limit
            guard fits, let view = textView as? RuledTextView else { return fits }
            if !view.logging(range, text) { return false }
            if text.isEmpty { view.deleting(range) }
            return true
        }
    }
}

final class RuledTextView: UITextView {
    /// The room kept under the last line, so it never writes on the inks.
    static let below: CGFloat = 28
    private let rules = UIView()
    private let hand: UIFont
    private let fontSize: CGFloat
    private let pitch: CGFloat
    /// The column's width and the page's height, which a photo is sized by.
    private let column: CGFloat
    private let most: CGFloat
    private(set) var ink: Ink = .black
    /// The pen pressed harder, and the highlighter in hand (build 91):
    /// like the ink, what's written next is in them.
    private(set) var bold = false
    private(set) var highlight = false
    /// A heading begun on an empty line, before its first word: the line
    /// that starts at `headingLine`, and no other.
    private var headingNext = false
    private var headingLine = 0
    /// A logging mark (build 96) begun on an empty line, before its first
    /// word, as a heading is: the line that starts at `logLine`.
    private var logNext: PageLog?
    private var logLine = 0
    /// A mark just made by typing its character and a space: the delete
    /// key straight after gives them back, as autocorrect's does.
    private var typedMark: (line: Int, typed: String)?
    /// A mark begun on an empty line, shown before there's a word for the
    /// layout to draw it beside.
    private let pendingMark = LogMarkView()
    /// A photo put on a page that has its two.
    var full: () -> Void = {}
    /// Photos put on while writing, not yet sent, by their markers.
    private(set) var pending: [String: UIImage] = [:]
    private let bar = MarkBar()

    /// The page's day, which puts its photos on their sides
    /// (`PageText.seat`), as the book will.
    var seed = ""

    init(fontSize: CGFloat, left: CGFloat, right: CGFloat, column: CGFloat, most: CGFloat) {
        self.fontSize = fontSize
        hand = BookHand.font(fontSize)
        pitch = ceil(hand.lineHeight)
        self.column = column
        self.most = most
        let storage = NSTextStorage()
        // Draws a highlight as a highlighter does.
        let manager = HighlightLayoutManager()
        manager.usesFontLeading = false
        storage.addLayoutManager(manager)
        let container = NSTextContainer(size: CGSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        container.lineFragmentPadding = 0
        manager.addTextContainer(container)
        super.init(frame: .zero, textContainer: container)
        backgroundColor = .clear
        alwaysBounceVertical = true
        keyboardDismissMode = .interactive
        // Nothing above the first line: it sits where the page's first
        // line sits, so the words don't move when the cursor arrives.
        textContainerInset = UIEdgeInsets(top: 0, left: left, bottom: Self.below, right: right)
        showsVerticalScrollIndicator = false
        autocapitalizationType = .sentences
        rules.isUserInteractionEnabled = false
        insertSubview(rules, at: 0)
        pendingMark.isHidden = true
        addSubview(pendingMark)
        accessibilityLabel = "Today's page"
        // The three marks ride on the keyboard, and go with it.
        bar.view = self
        inputAccessoryView = bar
        NotificationCenter.default.addObserver(self, selector: #selector(artArrived), name: PageArt.arrived, object: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    @objc private func artArrived() {
        layoutManager.invalidateDisplay(forCharacterRange: NSRange(location: 0, length: textStorage.length))
    }

    private var arrived = false

    /// Room above the first line, in place of the paper's own nothing.
    private(set) var lead: CGFloat = 0

    /// Make room above the first line, or give it back. Given back while
    /// someone writes, the page slides up into it rather than jumping.
    func settle(lead: CGFloat, sliding: Bool) {
        let was = self.lead
        self.lead = lead
        var inset = textContainerInset
        inset.top = lead
        textContainerInset = inset
        layRules()
        guard sliding, was != lead, window != nil, !UIAccessibility.isReduceMotionEnabled else { return }
        transform = CGAffineTransform(translationX: 0, y: was - lead)
        UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
            self.transform = .identity
        }
    }

    /// Put a line at the top of the page, in the pen in hand, and the
    /// cursor on the line under it: a suggestion taken.
    func drop(_ line: String) {
        let words = NSAttributedString(string: line + "\n", attributes: plain)
        textStorage.insert(words, at: 0)
        selectedRange = NSRange(location: words.length, length: 0)
        delegate?.textViewDidChange?(self)
        if !isFirstResponder { becomeFirstResponder() }
    }

    /// Nothing on the page yet: no words, no photo. A shape can be begun
    /// on it (build 93), and only on it.
    var blank: Bool {
        photoCount == 0 && words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// A shape's headings put on a blank page, in the pen in hand, and the
    /// cursor where the writing starts. Nothing is kept of which shape it
    /// was: from here they're headings like any others.
    func begin(_ shape: PageShape) {
        guard blank, shape != .nothing else { return }
        attributedText = PageText.build(
            shape.pieces(ink: ink), photos: [], fontSize: fontSize, pitch: pitch, width: column, most: most,
            url: { _ in nil }, includeUnplaced: false, seed: seed
        )
        headingNext = false
        selectedRange = NSRange(location: min(shape.caret, textStorage.length), length: 0)
        delegate?.textViewDidChange?(self)
        takeUpPen()
        if !isFirstResponder { becomeFirstResponder() }
    }

    /// Words about to be deleted. Deleting all of a heading's words keeps
    /// its line a heading, so what's typed there next is one (typing over
    /// a heading keeps it); deleting the line itself takes it away, and a
    /// page cleared to nothing begins plain.
    func deleting(_ range: NSRange) {
        let ns = textStorage.string as NSString
        guard range.length > 0, NSMaxRange(range) <= ns.length else { return }
        if range.length == ns.length { headingNext = false; logNext = nil; return }
        var line = ns.paragraphRange(for: NSRange(location: range.location, length: 0))
        while line.length > 0, [0x0A, 0x0D, 0x2029].contains(ns.character(at: NSMaxRange(line) - 1)) {
            line.length -= 1
        }
        guard line.length > 0, NSEqualRanges(line, range), !isPhoto(at: line.location) else { return }
        if let raw = textStorage.attribute(.pageLog, at: line.location, effectiveRange: nil) as? String {
            logNext = PageLog(rawValue: raw)
            logLine = line.location
        }
        guard textStorage.attribute(.pageHeading, at: line.location, effectiveRange: nil) != nil else { return }
        headingNext = true
        headingLine = line.location
    }

    /// The cursor is in the page as it's laid down: at the top of a blank
    /// one, after the last word of one being gone on with.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil, !arrived else { return }
        arrived = true
        DispatchQueue.main.async { [weak self] in
            guard let self, self.window != nil else { return }
            self.becomeFirstResponder()
            let end = NSRange(location: (self.text as NSString).length, length: 0)
            self.selectedRange = end
            self.scrollRangeToVisible(end)
        }
    }

    /// Words in the ink in hand and no marks.
    private var plain: [NSAttributedString.Key: Any] {
        PageMarks.attributes(fontSize: fontSize, pitch: pitch, ink: ink)
    }

    /// What's written next: the ink and marks in hand.
    private func pen(heading: Bool, log: PageLog? = nil) -> [NSAttributedString.Key: Any] {
        PageMarks.attributes(fontSize: fontSize, pitch: pitch, ink: ink, bold: bold, highlight: highlight, heading: heading, log: log)
    }

    /// What's written next where the cursor is.
    private var penHere: [NSAttributedString.Key: Any] { pen(heading: headingHere, log: logHere) }

    /// The page's words, without its photos: whether there's anything written.
    var words: String { textStorage.string.replacingOccurrences(of: "\u{FFFC}", with: "") }

    /// Lay down what the page already holds, each stretch in its ink and
    /// marks and each photo where it sits, and take up a pen.
    func load(_ pieces: [PagePiece], photos: [PagePhoto], url: @escaping (PagePhoto) -> URL?, pen: Ink) {
        attributedText = PageText.build(
            pieces, photos: photos, fontSize: fontSize, pitch: pitch, width: column, most: most,
            url: url, includeUnplaced: true, seed: seed
        )
        ink = pen
        typingAttributes = self.pen(heading: false)
        tintColor = pen.pageUI
        layRules()
        refreshBar()
    }

    /// Take up another pen: what's written from here on is in this ink.
    /// What's already on the page keeps the ink it was written in (build
    /// 50; until then a change of ink set the whole page in it), unless
    /// some of it is selected, and then the selection is gone over in it.
    func use(_ ink: Ink) {
        self.ink = ink
        let selection = selectedRange
        if selection.length > 0 {
            restyle(selection) { $0.ink = ink.rawValue }
        }
        typingAttributes = penHere
        tintColor = ink.pageUI
    }

    /// The pen in hand is what writes next, wherever the cursor is.
    func takeUpPen() {
        // Not in the middle of composing a character: that's the
        // keyboard's to finish.
        guard markedTextRange == nil else { return }
        // A heading begun belongs to its empty line: once that line has
        // words, or the cursor is on another, it's done with.
        let line = paragraphHere() ?? NSRange(location: 0, length: 0)
        if line.length > 0 || line.location != headingLine { headingNext = false }
        if line.length > 0 || line.location != logLine { logNext = nil }
        if let typedMark, typedMark.line != line.location || selectedRange.length > 0 { self.typedMark = nil }
        typingAttributes = penHere
        refreshBar()
    }

    // MARK: the three marks

    /// The line the cursor is on, without its break; nil on a page with
    /// nothing on it.
    private func paragraphHere() -> NSRange? {
        let ns = textStorage.string as NSString
        guard ns.length > 0 else { return nil }
        let at = min(selectedRange.location, ns.length)
        var line = ns.paragraphRange(for: NSRange(location: at, length: 0))
        while line.length > 0, [0x0A, 0x0D, 0x2029].contains(ns.character(at: NSMaxRange(line) - 1)) {
            line.length -= 1
        }
        return line
    }

    private func isPhoto(at index: Int) -> Bool {
        index < textStorage.length && textStorage.attribute(.attachment, at: index, effectiveRange: nil) is PagePrint
    }

    /// Whether the line the cursor is on is a heading: by its first word,
    /// or, on an empty line, by whether one has been begun.
    private var headingHere: Bool {
        guard let line = paragraphHere(), line.length > 0 else { return headingNext }
        guard !isPhoto(at: line.location) else { return false }
        return textStorage.attribute(.pageHeading, at: line.location, effectiveRange: nil) != nil
    }

    /// The logging mark the cursor's line begins with: by its first word,
    /// or, on an empty line, by whether one has been begun.
    private var logHere: PageLog? {
        guard let line = paragraphHere(), line.length > 0 else { return logNext }
        guard !isPhoto(at: line.location) else { return nil }
        return (textStorage.attribute(.pageLog, at: line.location, effectiveRange: nil) as? String).flatMap(PageLog.init(rawValue:))
    }

    /// Go over some of the page again, its marks changed and its words
    /// kept. Photos, and the breaks around them, are left as they are.
    private func restyle(_ range: NSRange, _ change: (inout PageWords) -> Void) {
        guard range.length > 0, NSMaxRange(range) <= textStorage.length else { return }
        textStorage.beginEditing()
        textStorage.enumerateAttributes(in: range) { attributes, run, _ in
            guard attributes[.attachment] == nil, attributes[.pageSeam] == nil else { return }
            var words = PageWords(
                ink: (attributes[.ink] as? String) ?? ink.rawValue, text: "",
                bold: attributes[.pageBold] != nil,
                highlight: attributes[.pageHighlight] != nil,
                heading: attributes[.pageHeading] != nil,
                log: (attributes[.pageLog] as? String).flatMap(PageLog.init(rawValue:))
            )
            change(&words)
            textStorage.setAttributes(PageMarks.attributes(
                fontSize: fontSize, pitch: pitch, ink: Ink.named(words.ink),
                bold: words.bold, highlight: words.highlight, heading: words.heading, log: words.log
            ), range: run)
        }
        textStorage.endEditing()
        delegate?.textViewDidChange?(self)
    }

    /// Whether every word in a range carries a mark.
    private func all(_ key: NSAttributedString.Key, in range: NSRange) -> Bool {
        var every = true
        textStorage.enumerateAttributes(in: range) { attributes, _, stop in
            guard attributes[.attachment] == nil, attributes[.pageSeam] == nil else { return }
            if attributes[key] == nil { every = false; stop.pointee = true }
        }
        return every
    }

    /// Pressed harder: the selection, or what's written next.
    func toggleBold() {
        let selection = selectedRange
        if selection.length > 0 {
            let on = !all(.pageBold, in: selection)
            restyle(selection) { $0.bold = on }
            bold = on
        } else {
            bold.toggle()
        }
        takeUpPen()
    }

    /// The highlighter across the selection, or over what's written next.
    func toggleHighlight() {
        let selection = selectedRange
        if selection.length > 0 {
            let on = !all(.pageHighlight, in: selection)
            restyle(selection) { $0.highlight = on }
            highlight = on
        } else {
            highlight.toggle()
        }
        takeUpPen()
    }

    /// The line set larger and heavier, or set back: every line the
    /// selection touches, decided by the first.
    func toggleHeading() {
        let ns = textStorage.string as NSString
        var lines: [NSRange] = []
        if ns.length > 0 {
            let span = ns.paragraphRange(for: NSRange(location: min(selectedRange.location, ns.length), length: selectedRange.length))
            ns.enumerateSubstrings(in: span, options: [.byParagraphs, .substringNotRequired]) { _, line, _, _ in
                lines.append(line)
            }
        }
        let worded = lines.filter { $0.length > 0 && !isPhoto(at: $0.location) }
        if worded.isEmpty {
            // An empty line: the heading is begun, and its words will be one.
            headingNext.toggle()
            headingLine = paragraphHere()?.location ?? 0
            typingAttributes = penHere
            refreshBar()
            return
        }
        let on = textStorage.attribute(.pageHeading, at: worded[0].location, effectiveRange: nil) == nil
        for line in worded { restyle(line) { $0.heading = on } }
        takeUpPen()
    }

    // Bold from a keyboard's ⌘B.
    override func toggleBoldface(_ sender: Any?) { toggleBold() }

    // MARK: rapid logging (build 96)

    /// The lines a selection touches, without their breaks.
    private func linesTouched() -> [NSRange] {
        let ns = textStorage.string as NSString
        guard ns.length > 0 else { return [] }
        var lines: [NSRange] = []
        let span = ns.paragraphRange(for: NSRange(location: min(selectedRange.location, ns.length), length: selectedRange.length))
        ns.enumerateSubstrings(in: span, options: [.byParagraphs, .substringNotRequired]) { _, line, _, _ in
            lines.append(line)
        }
        return lines
    }

    /// Begin every line the selection touches with a mark, or with none.
    /// On an empty line the mark is begun, and its words will carry it.
    func mark(_ log: PageLog?) {
        typedMark = nil
        let worded = linesTouched().filter { $0.length > 0 && !isPhoto(at: $0.location) }
        if worded.isEmpty {
            logNext = log
            logLine = paragraphHere()?.location ?? 0
            typingAttributes = penHere
            refreshBar()
            return
        }
        for line in worded { restyle(line) { $0.log = log } }
        takeUpPen()
    }

    /// An edit about to be made, seen first for the marks: a mark's
    /// character and a space at a line's start make the mark; the delete
    /// key at a marked line's start takes the mark off, not the line
    /// break; return on a marked line begins the next with the same mark,
    /// and on an empty marked line ends the marks. False when it's been
    /// done here instead.
    func logging(_ range: NSRange, _ text: String) -> Bool {
        guard markedTextRange == nil else { return true }
        let ns = textStorage.string as NSString
        let line = paragraphHere() ?? NSRange(location: 0, length: 0)
        let atStart = range.length == 0 && range.location == line.location

        // The delete key at the start of a marked line.
        if text.isEmpty, range.length == 1, range.location + 1 == line.location || (line.location == 0 && range.location == 0 && line.length == 0),
           selectedRange.length == 0, selectedRange.location == line.location, let here = logHere {
            if let typedMark, typedMark.line == line.location {
                // Straight after it was typed: the characters come back.
                self.typedMark = nil
                clearLog(line)
                let back = NSAttributedString(string: typedMark.typed + " ", attributes: penHere)
                textStorage.insert(back, at: line.location)
                selectedRange = NSRange(location: line.location + back.length, length: 0)
                delegate?.textViewDidChange?(self)
                return false
            }
            _ = here
            clearLog(line)
            return false
        }

        // A mark's character, then a space, at the start of a line.
        if text == " ", range.length == 0, logHere == nil, range.location == line.location + 1 {
            let typed = ns.substring(with: NSRange(location: line.location, length: 1))
            if let log = PageLog.typed(typed), !isPhoto(at: line.location) {
                textStorage.deleteCharacters(in: NSRange(location: line.location, length: 1))
                selectedRange = NSRange(location: line.location, length: 0)
                let rest = paragraphHere() ?? NSRange(location: line.location, length: 0)
                if rest.length > 0 {
                    restyle(rest) { $0.log = log }
                    selectedRange = NSRange(location: line.location, length: 0)
                } else {
                    logNext = log
                    logLine = line.location
                }
                typedMark = (line.location, typed)
                typingAttributes = penHere
                delegate?.textViewDidChange?(self)
                return false
            }
        }

        // Return on a marked line.
        if text == "\n", let log = logHere {
            typedMark = nil
            if line.length == 0 {
                // An empty marked line: the marks end here.
                logNext = nil
                typingAttributes = penHere
                refreshBar()
                showPendingMark()
                return false
            }
            // The break itself carries no mark; the next line begins with one.
            let plainBreak = NSAttributedString(string: "\n", attributes: pen(heading: false))
            textStorage.replaceCharacters(in: range, with: plainBreak)
            let next = range.location + 1
            selectedRange = NSRange(location: next, length: 0)
            let after = paragraphHere() ?? NSRange(location: next, length: 0)
            if after.length > 0 {
                restyle(after) { $0.log = log }
                selectedRange = NSRange(location: next, length: 0)
            } else {
                logNext = log
                logLine = next
            }
            typingAttributes = penHere
            delegate?.textViewDidChange?(self)
            scrollRangeToVisible(selectedRange)
            return false
        }
        if !atStart || !text.isEmpty { typedMark = nil }
        return true
    }

    private func clearLog(_ line: NSRange) {
        if line.length > 0, !isPhoto(at: line.location) {
            restyle(line) { $0.log = nil }
            selectedRange = NSRange(location: line.location, length: 0)
        }
        logNext = nil
        typingAttributes = penHere
        delegate?.textViewDidChange?(self)
    }

    /// The mark begun on an empty line, drawn where its words will start.
    private func showPendingMark() {
        guard let log = logNext, let line = paragraphHere(), line.length == 0, line.location == logLine,
              let position = selectedTextRange?.start
        else {
            pendingMark.isHidden = true
            return
        }
        let caret = caretRect(for: position)
        guard caret.height > 0, caret.minY.isFinite else { pendingMark.isHidden = true; return }
        let font = BookHand.font(fontSize)
        let width = PageMarks.logIndent(fontSize)
        pendingMark.frame = CGRect(x: textContainerInset.left, y: caret.minY - 6, width: width, height: caret.height + 12)
        pendingMark.set(log, baseline: caret.maxY + font.descender - pendingMark.frame.minY, font: font, color: ink.pageUI)
        pendingMark.isHidden = false
    }

    func refreshBar() {
        bar.show(heading: headingHere, bold: bold, highlight: highlight, log: logHere, blank: blank)
        showPendingMark()
    }

    // MARK: photos in the words

    /// How many photos are on the page.
    var photoCount: Int {
        var count = 0
        textStorage.enumerateAttribute(.attachment, in: NSRange(location: 0, length: textStorage.length)) { value, range, _ in
            if value is PagePrint { count += range.length }
        }
        return count
    }

    /// A photo put on where the cursor is, on a line of its own. A page
    /// holds two (`physics.PHOTOS_PER_PAGE`): a third is refused, and said.
    func putOn(_ image: UIImage) {
        guard photoCount < PagePrints.most else { full(); return }
        let small = PageText.shrink(image, longest: 2048)
        let key = "pending:" + UUID().uuidString
        pending[key] = small
        let print = PagePrint(
            key: key, aspect: small.size.width / max(small.size.height, 1), turn: PageText.pendingTurn(key),
            url: nil, image: small, width: column, pitch: pitch, most: most
        )
        let range = selectedRange
        // In one edit with its line breaks, so the storage never sees the
        // photo on a line with words.
        textStorage.beginEditing()
        textStorage.replaceCharacters(in: range, with: PageText.photoLine(print, plain: plain))
        PageText.seat(textStorage, plain: plain, seed: seed)
        textStorage.endEditing()
        // Where the photo is once a break has gone in before it, if one did.
        let at = isPhoto(at: range.location) ? range.location : range.location + 1
        // The cursor goes on the line under the photo.
        selectedRange = NSRange(location: min(at + 2, textStorage.length), length: 0)
        delegate?.textViewDidChange?(self)
        scrollRangeToVisible(selectedRange)
    }

    /// The delete key on the line under a photo takes the photo off: the
    /// break between them isn't one the writer put there.
    func backOverPhoto(_ range: NSRange) -> Bool {
        guard range.length == 1, range.location >= 1, range.location < textStorage.length,
              textStorage.attribute(.pageSeam, at: range.location, effectiveRange: nil) != nil,
              isPhoto(at: range.location - 1)
        else { return false }
        textStorage.deleteCharacters(in: NSRange(location: range.location - 1, length: 2))
        selectedRange = NSRange(location: range.location - 1, length: 0)
        delegate?.textViewDidChange?(self)
        return true
    }

    /// Paste is offered whenever there's something to paste: words, or a
    /// photo (build 91; with only a photo copied, it wasn't).
    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        if action == #selector(paste(_:)) {
            let board = UIPasteboard.general
            return board.hasStrings || board.hasImages
        }
        return super.canPerformAction(action, withSender: sender)
    }

    /// A pasted photo goes where the cursor is, like one put on; pasted
    /// words come in the pen in hand, whatever they looked like where
    /// they were copied from.
    override func paste(_ sender: Any?) {
        let board = UIPasteboard.general
        if board.hasImages, let image = board.image {
            putOn(image)
        } else if let string = board.string {
            let clean = string.replacingOccurrences(of: "\u{FFFC}", with: "")
            guard !clean.isEmpty else { return }
            insertText(clean)
        }
    }

    /// Anything that arrived without an ink of the page's (pasted from
    /// somewhere else, say) is in the pen in hand, and in the page's hand.
    /// (Only the ink is looked for: the text system puts a font of its
    /// own on an emoji, and that's not a stray.) And every photo stands
    /// on a line of its own.
    func mend() {
        guard markedTextRange == nil else { return }
        let whole = NSRange(location: 0, length: textStorage.length)
        guard whole.length > 0 else { return }
        var strays: [NSRange] = []
        textStorage.enumerateAttributes(in: whole) { attributes, range, _ in
            guard attributes[.attachment] == nil else { return }
            if (attributes[.ink] as? String).flatMap(Ink.init(rawValue:)) == nil { strays.append(range) }
        }
        let selection = selectedRange
        textStorage.beginEditing()
        for range in strays { textStorage.setAttributes(plain, range: range) }
        let shift = PageText.seat(textStorage, plain: plain, caret: selection.location, seed: seed)
        textStorage.endEditing()
        // A photo taken off or put on before another moves that one to
        // its new side.
        if photoCount > 0 { layoutManager.invalidateDisplay(forCharacterRange: NSRange(location: 0, length: textStorage.length)) }
        if !strays.isEmpty || shift > 0 {
            selectedRange = NSRange(location: min(selection.location + shift, textStorage.length), length: selection.length)
        }
    }

    /// The page as it would be kept: its words with their inks and marks,
    /// each photo as a marker where it sits.
    func pieces() -> [PagePiece] { PageText.pieces(of: textStorage, pen: ink) }

    override func layoutSubviews() {
        super.layoutSubviews()
        layRules()
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        tile = nil
        layRules()
    }

    private var tile: UIImage?

    /// One line of ruled paper, repeated down the page.
    private func ruleTile() -> UIImage {
        if let tile { return tile }
        let size = CGSize(width: 8, height: pitch)
        let rise = max(0, -hand.descender - 3)
        let color = PagePaper.ruleUI.resolvedColor(with: traitCollection)
        let made = UIGraphicsImageRenderer(size: size).image { context in
            color.setFill()
            // Where `BookSheet` rules the page: 1px, flat, opaque.
            context.fill(CGRect(x: 0, y: (pitch - rise).rounded(), width: size.width, height: EInk.line))
        }
        tile = made
        return made
    }

    /// The rules run from the first line to past the last, and as far as
    /// the page shows, so a short page is still a ruled one.
    func layRules() {
        let height = max(contentSize.height, bounds.height) + bounds.height
        // Build 103: inside the words' margins, as the page's own rules.
        let frame = CGRect(
            x: textContainerInset.left, y: textContainerInset.top,
            width: max(0, bounds.width - textContainerInset.left - textContainerInset.right), height: height
        )
        if rules.frame != frame { rules.frame = frame }
        // Ruled only when the paper is (build 52).
        rules.isHidden = !RuledPaper.on
        rules.backgroundColor = UIColor(patternImage: ruleTile())
        sendSubviewToBack(rules)
    }
}

/// The three marks, small, riding on the keyboard while a page is written
/// (build 91): a heading, bold, a highlight. Nothing else, and never a
/// toolbar left on the screen. While the page is blank, a fourth beside
/// them (build 93): the shapes a page can be begun in, which goes as soon
/// as anything is written, and is back if the page is cleared.
final class MarkBar: UIView {
    weak var view: RuledTextView?
    private let heading = UIButton(type: .custom)
    private let bold = UIButton(type: .custom)
    private let highlight = UIButton(type: .custom)
    private let shape = UIButton(type: .custom)
    /// The three logging marks (build 96), chosen rather than typed.
    private let log = UIButton(type: .custom)
    private var shownLog: PageLog?? = .none

    init() {
        super.init(frame: CGRect(x: 0, y: 0, width: 320, height: 54))
        autoresizingMask = .flexibleWidth
        backgroundColor = .clear
        // Flat (build 102): the room's own fill and a 1px line along its
        // top. No blur, no translucency.
        let glass = UIView()
        glass.backgroundColor = EInk.room.ui
        glass.layer.cornerRadius = EInk.corner
        glass.layer.cornerCurve = .continuous
        glass.clipsToBounds = true
        glass.translatesAutoresizingMaskIntoConstraints = false
        addSubview(glass)
        let top = UIView()
        top.backgroundColor = EInk.hairline.ui
        top.translatesAutoresizingMaskIntoConstraints = false
        glass.addSubview(top)
        NSLayoutConstraint.activate([
            top.topAnchor.constraint(equalTo: glass.topAnchor),
            top.leadingAnchor.constraint(equalTo: glass.leadingAnchor),
            top.trailingAnchor.constraint(equalTo: glass.trailingAnchor),
            top.heightAnchor.constraint(equalToConstant: EInk.line),
        ])
        let stack = UIStackView(arrangedSubviews: [heading, bold, highlight, log, shape])
        stack.spacing = 2
        // The symbols grow with the text as far as a 44pt button holds
        // them (16 at the default, 22 at most; they were 16, fixed, until
        // build 93's type scale report). Past that a long press shows the
        // one under the finger large, as Apple's bars do.
        let glyph = min(22, UIFontMetrics(forTextStyle: .body).scaledValue(for: 16).rounded())
        addInteraction(UILargeContentViewerInteraction())
        stack.translatesAutoresizingMaskIntoConstraints = false
        glass.addSubview(stack)
        for (button, symbol, label, act) in [
            (heading, "textformat.size", "Heading", #selector(tapHeading)),
            (bold, "bold", "Bold", #selector(tapBold)),
            (highlight, "highlighter", "Highlight", #selector(tapHighlight)),
            (log, "list.bullet", "Line mark", nil),
            (shape, "doc.plaintext", "Shape", nil),
        ] as [(UIButton, String, String, Selector?)] {
            var config = UIButton.Configuration.plain()
            config.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: glyph, weight: .regular))
            config.baseForegroundColor = EInk.ink.ui
            config.cornerStyle = .fixed
            config.background.cornerRadius = EInk.corner
            button.configuration = config
            button.configurationUpdateHandler = { button in
                var config = button.configuration
                config?.background.backgroundColor = button.isSelected ? EInk.rule.ui : .clear
                config?.baseForegroundColor = EInk.ink.ui
                button.configuration = config
            }
            button.accessibilityLabel = label
            button.showsLargeContentViewer = true
            button.largeContentTitle = label
            button.largeContentImage = UIImage(systemName: symbol)
            button.scalesLargeContentImage = true
            if let act { button.addTarget(self, action: act, for: .touchUpInside) }
            button.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                button.widthAnchor.constraint(equalToConstant: 44),
                button.heightAnchor.constraint(equalToConstant: 44),
            ])
        }
        NSLayoutConstraint.activate([
            glass.centerXAnchor.constraint(equalTo: centerXAnchor),
            glass.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            glass.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            stack.leadingAnchor.constraint(equalTo: glass.leadingAnchor, constant: 2),
            stack.trailingAnchor.constraint(equalTo: glass.trailingAnchor, constant: -2),
            stack.centerYAnchor.constraint(equalTo: glass.centerYAnchor),
        ])
        // The shapes, in the brief's order, top to bottom wherever the
        // menu opens; the blank page, which it is until one is chosen,
        // checked.
        log.accessibilityHint = "Begins the line with a dot for a task, a ring for an event, or a dash for a note"
        log.showsMenuAsPrimaryAction = true
        log.preferredMenuElementOrder = .fixed
        log.menu = logMenu()
        shape.accessibilityHint = "Puts a few headings on the blank page"
        shape.showsMenuAsPrimaryAction = true
        shape.preferredMenuElementOrder = .fixed
        shape.menu = UIMenu(children: PageShape.allCases.map { choice in
            UIAction(title: choice.title, state: choice == .nothing ? .on : .off) { [weak self] _ in
                self?.view?.begin(choice)
            }
        })
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override var intrinsicContentSize: CGSize { CGSize(width: UIView.noIntrinsicMetric, height: 54) }

    func show(heading: Bool, bold: Bool, highlight: Bool, log: PageLog?, blank: Bool) {
        if self.heading.isSelected != heading { self.heading.isSelected = heading }
        if shownLog != log {
            shownLog = log
            self.log.isSelected = log != nil
            self.log.menu = logMenu()
        }
        if self.bold.isSelected != bold { self.bold.isSelected = bold }
        if self.highlight.isSelected != highlight { self.highlight.isSelected = highlight }
        guard shape.isHidden == blank else { return }
        let change = { self.shape.isHidden = !blank; self.layoutIfNeeded() }
        if window == nil || UIAccessibility.isReduceMotionEnabled {
            change()
        } else {
            UIView.animate(withDuration: 0.2, delay: 0, options: [.curveEaseOut, .allowUserInteraction], animations: change)
        }
    }

    /// Task, Event, Note, and None: the line's mark checked.
    private func logMenu() -> UIMenu {
        let current = shownLog ?? nil
        var items: [UIMenuElement] = PageLog.allCases.map { choice in
            UIAction(title: choice.title, image: LogMarkView.image(choice), state: current == choice ? .on : .off) { [weak self] _ in
                self?.view?.mark(choice)
            }
        }
        items.append(UIAction(title: "None", state: current == nil ? .on : .off) { [weak self] _ in
            self?.view?.mark(nil)
        })
        return UIMenu(children: items)
    }

    @objc private func tapHeading() { view?.toggleHeading() }
    @objc private func tapBold() { view?.toggleBold() }
    @objc private func tapHighlight() { view?.toggleHighlight() }
}

/// The three inks at the foot of the page: small circles, the one in use
/// ringed.
struct InkPicker: View {
    @Binding var ink: Ink

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Ink.allCases) { choice in
                Button { ink = choice } label: {
                    Circle()
                        .fill(choice.pageColor)
                        .frame(width: 20, height: 20)
                        .padding(4)
                        .overlay {
                            Circle()
                                .strokeBorder(choice.pageColor.opacity(ink == choice ? 0.9 : 0), lineWidth: 1.5)
                        }
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(choice.name) ink")
                .accessibilityAddTraits(ink == choice ? .isSelected : [])
            }
        }
        .animation(.easeOut(duration: 0.15), value: ink)
    }
}

/// A page being written, laid exactly over the page it is: the same sheet,
/// the same date, the first line where the first line was. Cancel and Done
/// are at the head, on the date's line, only while it's being written.
/// Where a page being written will land (build 51).
enum PageLanding: Equatable {
    /// Where it already is: a page being gone on with. A new page, with
    /// you alone.
    case asIs
    /// With you alone, whatever it was.
    case privately
    /// In the shared journal of the circle on screen.
    case shared
    /// For one person in the circle on screen (build 52): in their book
    /// and yours, and nobody else's.
    case person(CircleMember)
}

struct PageWriting: View {
    @Environment(AppState.self) private var state
    @Environment(\.dynamicTypeSize) private var typeSize
    let target: WritingTarget
    /// Where it will land; chosen from "+" and changeable from the line
    /// under the date while writing (build 52).
    @Binding var landing: PageLanding
    let layout: BookLayout
    /// Writing is over. True when the page was kept; false when it was
    /// torn out, let go, or left as it was.
    let close: (Bool) -> Void

    @State private var text = ""
    /// The pen in hand: what's written next is in it. Taking up another
    /// leaves what's written as it is.
    @State private var ink = InkWell.last
    /// What the page held when writing began, its words and where its
    /// photos sit; nil until that's known.
    @State private var start: [PagePiece]?
    /// A photo put on a page that already has its two (build 91).
    @State private var full = false
    @State private var handle = EditorHandle()
    @State private var saving = false
    @State private var confirmDiscard = false
    @State private var confirmDelete = false
    /// The suggestion over a new page, by its place in `WritingPrompt.all`
    /// (build 63); nil once it's taken or written past, or on a page that
    /// was already written.
    @State private var prompt: Int?
    /// At the accessibility sizes, a suggestion is still to be chosen for
    /// this new page once it has settled (build 93).
    @State private var offering = false
    /// How tall the writing is, above the inks and the keyboard, measured
    /// (build 93): at the accessibility sizes it decides how many lines a
    /// suggestion may take.
    @State private var room: CGFloat?

    /// Today's page in the book it was begun in, if that book had one
    /// (build 87: a day has a page in each book); set as writing begins.
    @State private var began: DayPage?
    /// A new page would land in a book that already has today's.
    @State private var taken: String?

    /// The page already in the journal that this would replace: the one
    /// asked for, or today's in the book it's being written in.
    private var existing: DayPage? {
        switch target {
        case .page(let page): return state.journalPages.first { $0.id == page.id } ?? page
        case .today: return began.map { page in state.journalPages.first { $0.id == page.id } ?? page }
        }
    }

    /// The book a landing is in: nil for your own, the circle on screen's
    /// id for its shared journal.
    private func book(_ landing: PageLanding) -> String? {
        switch landing {
        case .asIs, .privately: nil
        case .shared, .person: state.circle?.id
        }
    }

    private var date: Date {
        if case .page(let page) = target, let day = WeekRange.day(page.day) { return day }
        return .now
    }

    private var words: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    /// The page as it stands: its words with their inks and marks, and
    /// its photos where they sit, as it would be kept.
    private var written: [PagePiece] { PagePiece.canonical(handle.view?.pieces() ?? []) }
    /// The page as it was, in the same form.
    private var was: [PagePiece] { PagePiece.canonical(existing?.laid ?? []) }
    /// Whether there are any words: a page of photos alone isn't kept.
    private func hasWords(_ pieces: [PagePiece]) -> Bool {
        pieces.contains { $0.words.map { !$0.text.isEmpty } ?? false }
    }
    /// Whether the page will be in a circle's shared journal once kept,
    /// and which circle's.
    private var sharing: String? {
        switch landing {
        case .shared: state.circle?.name ?? "your circle"
        case .person(let person): person.displayName ?? "one person"
        case .privately: nil
        case .asIs: existing?.sharedWith
        }
    }

    /// There's somewhere to share to: a circle, and a server with a shared
    /// journal.
    private var canShare: Bool { state.circle != nil && state.sharedAvailable }

    /// Everyone in the circle on screen but you.
    private var people: [CircleMember] {
        guard state.onePersonAvailable else { return [] }
        return (state.circle?.members ?? []).filter { $0.id != state.myId }
    }

    /// Whether keeping it would move a page already written between your
    /// own book and the shared one, or from one circle's to another's.
    private var moves: Bool {
        guard let existing else { return false }
        switch landing {
        case .asIs: return false
        case .privately: return existing.isShared
        case .shared: return !existing.isShared || existing.recipient != nil || existing.circleId != state.circle?.id
        case .person(let person):
            return existing.recipient?.id != person.id || existing.circleId != state.circle?.id
        }
    }

    /// Whether that's anything other than what was there.
    private var changed: Bool { written != was }

    /// The head of the page being written: its date, where it will land,
    /// and Cancel and Done. Its own function so the body type-checks.
    private func pageHead(_ head: BookLayout, bar: CGFloat, accent: Color) -> some View {
        ZStack(alignment: .topLeading) {
            PageHeading(text: BookType.dayTitle(date), layout: head, width: bar > 0 ? head.textWidth : head.headWidth)
            // Where this page will land, so there's never any doubt; and
            // where there's somewhere else to put it, a tap chooses.
            if canShare {
                Menu {
                    Button { landing = .privately } label: { Label("Private", systemImage: "lock") }
                    Button { landing = .shared } label: {
                        Label("Shared with \(state.circle?.name ?? "your circle")", systemImage: "person.2")
                    }
                    if !people.isEmpty {
                        Menu {
                            ForEach(people) { person in
                                Button(person.displayName ?? "Someone") { landing = .person(person) }
                            }
                        } label: {
                            Label("Shared with one person", systemImage: "person")
                        }
                    }
                } label: {
                    PageTag(
                        text: (sharing.map { "Shared with \($0)" } ?? "Private") + "  ▾",
                        color: sharing == nil ? PagePaper.secondary : accent, layout: head
                    )
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(sharing.map { "Shared with \($0)" } ?? "Private")
                .accessibilityHint("Chooses who reads this page")
            } else {
                PageTag(
                    text: sharing.map { "Shared with \($0)" } ?? "Private",
                    color: sharing == nil ? PagePaper.secondary : accent, layout: head
                )
            }
            writingButtons(bar: bar, accent: accent)
        }
        .frame(width: layout.width, height: head.contentTop, alignment: .topLeading)
    }

    private func writingButtons(bar: CGFloat, accent: Color) -> some View {
        // A bar's buttons: Body, as Apple's are, each at least
        // 44 square however short its word, growing to xxxLarge and
        // then shown large in the Large Content Viewer on a long
        // press, as a navigation bar's are.
        HStack(spacing: 16) {
            Button { cancel() } label: {
                Text("Cancel")
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .wordButton(.body, bold: false)
            .foregroundStyle(PagePaper.secondary)
            .accessibilityShowsLargeContentViewer()
            Button { done() } label: {
                Text(saving ? "Keeping…" : "Done")
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .wordButton(.body)
            .foregroundStyle(accent)
            .disabled(saving || (words.isEmpty && existing == nil))
            .opacity(words.isEmpty && existing == nil ? 0.4 : 1)
            .accessibilityShowsLargeContentViewer()
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .frame(height: 44)
        .frame(width: layout.textWidth, alignment: .trailing)
        .position(x: layout.middle, y: bar > 0 ? layout.safeTop + bar / 2 : layout.headY)
    }

    /// How far down the writing begins: under the suggestion's lines, when
    /// there is one.
    private var promptLead: CGFloat {
        guard let prompt else { return 0 }
        let lines = promptLines(WritingPrompt.all[prompt]) ?? 1
        return layout.pitch * CGFloat(lines)
    }

    /// A suggestion, on the lines above where the writing begins.
    @ViewBuilder
    private func suggestion(_ head: BookLayout) -> some View {
        if let prompt {
            let words = WritingPrompt.all[prompt]
            PromptLine(
                words: words, layout: layout,
                take: { take(prompt) },
                another: { self.prompt = WritingPrompt.after(prompt, fits: fits) ?? prompt },
                lines: promptLines(words) ?? 1
            )
            .offset(x: layout.left, y: head.contentTop)
            .transition(.opacity)
        }
    }

    var body: some View {
        // Build 102: an e-ink panel has no accent.
        let accent = EInk.ink.color
        // Over the default text size Cancel and Done have a line of their
        // own above the date (build 93's type scale report: at AX1 they
        // pushed the date off, at AX5 they ran over it), and the page's
        // head comes down to make room. At the default it's as it was.
        let bar: CGFloat = layout.headScale > 1 ? 44 : 0
        let head = layout.lowered(by: bar)
        VStack(spacing: 0) {
            Group {
                if let start {
                    RuledEditor(
                        text: $text, ink: ink, start: start, photos: existing?.photos ?? [],
                        handle: handle, layout: layout, limit: 50_000,
                        lead: promptLead,
                        full: { full = true },
                        day: WidgetSnapshot.day(date)
                    )
                } else {
                    Color.clear
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { room = $0 }
            .padding(.top, head.contentTop)
            // The three inks, where the page's number is when it's read.
            InkPicker(ink: $ink)
                .frame(width: layout.textWidth, height: BookLayout.foot)
                .frame(maxWidth: .infinity)
                .padding(.leading, layout.left)
                .padding(.trailing, layout.width - layout.right)
        }
        .frame(width: layout.width)
        .overlay(alignment: .topLeading) {
            pageHead(head, bar: bar, accent: accent)
        }
        .overlay(alignment: .topLeading) {
            suggestion(head)
        }
        .animation(.easeOut(duration: 0.2), value: prompt)
        .background(alignment: .topLeading) {
            // The same sheet, unruled: the rules are the text view's own,
            // so they move with the words when a long day scrolls.
            BookSheet(layout: layout, lined: false)
        }
        // Over the whole tab, the fore-edge too: nothing under a page
        // being written is pressed.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
        .ignoresSafeArea(.container, edges: [.top, .horizontal])
        .onAppear {
            guard start == nil else { return }
            if case .today = target {
                began = Shelf.page(on: WidgetSnapshot.day(.now), in: book(landing), of: state.journalPages)
            }
            // A page being gone on with: its words in their inks, and the
            // pen it was last written with.
            let held = existing?.laid ?? []
            text = existing?.body ?? ""
            if let last = held.compactMap(\.words).last { ink = Ink.named(last.ink) }
            // A new page, and only a new one, is offered somewhere to begin.
            if case .today = target, existing == nil {
                if typeSize.isAccessibilitySize { offering = true } else { prompt = WritingPrompt.first(fits: fits) }
            }
            start = held
        }
        // At the accessibility sizes the suggestion waits for the page to
        // settle, the keyboard up, so it's chosen for the room it will
        // have; one that stops fitting is changed for one that does, or
        // goes (build 93: at AX5 three lines ran under the keyboard).
        .task(id: room) {
            guard typeSize.isAccessibilitySize, room != nil else { return }
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            if offering {
                offering = false
                prompt = WritingPrompt.first(fits: fits)
            } else if let prompt, !fits(WritingPrompt.all[prompt]) {
                self.prompt = WritingPrompt.after(prompt, fits: fits)
            }
        }
        // Written past: the suggestion goes, and the page slides up into
        // the room it had. Nothing is kept of it.
        .onChange(of: text) { _, now in
            guard !now.isEmpty else { return }
            offering = false
            if prompt != nil { prompt = nil }
        }
        .alert("Today already has a page there", isPresented: Binding(
            get: { taken != nil }, set: { if !$0 { taken = nil } }
        )) {
            Button("Keep Writing", role: .cancel) {}
        } message: {
            Text("A day has one page in each book, and today's in \(taken ?? "that book") is written. Choose another place for this one, or go on with that page there.")
        }
        .alert("This page has its two photos", isPresented: $full) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("A page holds two photos. Take one off to put another on.")
        }
        .alert("Leave this page unwritten?", isPresented: $confirmDiscard) {
            Button("Discard", role: .destructive) { close(false) }
            Button("Keep Writing", role: .cancel) {}
        } message: {
            Text(existing == nil ? "What you've written here won't be kept." : "Your changes won't be kept.")
        }
        .alert("Tear out this page?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) {
                guard let existing else { return }
                saving = true
                Task {
                    await state.deletePage(existing)
                    saving = false
                    close(false)
                }
            }
            Button("Keep Writing", role: .cancel) {}
        } message: {
            Text("A page with nothing on it isn't kept. This one would be gone for good.")
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { cancel() }
    }

    /// Whether a suggestion fits: on its one line, with the arrow beside
    /// it, the hand no smaller than `PromptLine.least` of its size; at
    /// the accessibility sizes, on the lines the page has room for.
    private func fits(_ words: String) -> Bool { promptLines(words) != nil }

    /// How many lines a suggestion takes, or nil if it doesn't fit. One,
    /// as since build 63; at the accessibility sizes, where the hand
    /// grows past what one line can hold of any suggestion (build 93's
    /// type scale report), as many as `promptRoom` allows, at the hand's
    /// full size.
    private func promptLines(_ words: String) -> Int? {
        let font = PromptLine.font(layout)
        let across = WritingPrompt.across(layout.textWidth)
        let width = WritingPrompt.width(words, hand: layout.fontSize)
        let one = width * PromptLine.least <= across
        guard typeSize.isAccessibilitySize else { return one ? 1 : nil }
        let most = promptRoom
        if one { return most >= 1 ? 1 : nil }
        let tall = (words as NSString).boundingRect(
            with: CGSize(width: across, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin], attributes: [.font: font], context: nil
        ).height
        let lines = max(1, Int((tall / font.lineHeight).rounded()))
        return lines <= most ? lines : nil
    }

    /// The most lines a suggestion may take at the accessibility sizes:
    /// `PromptLine.most` at most, and always a line left under it to write
    /// on above the inks and the keyboard. None until the room is known,
    /// and none where there's no such room (at AX5 the hand's line is 96
    /// tall, and an iPhone has about one above its keyboard).
    private var promptRoom: Int {
        guard let room else { return 0 }
        let free = Int((room - RuledTextView.below) / layout.pitch) - 1
        return min(PromptLine.most, max(0, free))
    }

    /// The suggestion taken: at the top of the page, as its first line.
    private func take(_ index: Int) {
        prompt = nil
        // No slide: its words now stand where the suggestion stood.
        handle.view?.settle(lead: 0, sliding: false)
        handle.view?.drop(WritingPrompt.all[index])
    }

    private func cancel() {
        if changed && !words.isEmpty { confirmDiscard = true } else { close(false) }
    }

    private func done() {
        // The ink is the next page's to start with, whatever happens to this one.
        InkWell.last = ink
        let pieces = written
        let pending = handle.view?.pending ?? [:]
        // Nothing rewritten and nowhere new to land: as it was.
        guard pieces != was || moves else { close(false); return }
        // Every word rubbed out of a page that was there: it's being torn
        // out. (A page is its words; photos alone aren't one.)
        guard hasWords(pieces) else {
            if existing != nil { confirmDelete = true }
            return
        }
        // A new page, moved while it was written to a book that has
        // today's: it would replace that one, so it's said instead.
        if existing == nil, case .today = target,
           Shelf.page(on: WidgetSnapshot.day(.now), in: book(landing), of: state.journalPages) != nil {
            taken = book(landing) == nil ? "your own book" : "\(state.circle?.name ?? "your circle")'s book"
            return
        }
        saving = true
        Task {
            let kept = await keep(pieces, pending: pending)
            saving = false
            if kept {
                Haptics.pageKept()
                close(true)
            }
        }
    }

    /// Keep the page: its words first, with the photos already on it where
    /// they now sit; then photos taken off go, photos put on go up, and the
    /// words are kept once more with those in their places (build 91). A
    /// photo goes up to a page that exists, so a new page is written first.
    private func keep(_ pieces: [PagePiece], pending: [String: UIImage]) async -> Bool {
        let named = Set(pieces.compactMap(\.photo))
        let waiting = named.filter { $0.hasPrefix("pending:") }
        // Words, and the photos the server knows.
        let first = PagePiece.canonical(pieces.filter { $0.photo.map { !$0.hasPrefix("pending:") } ?? true })
        var page: DayPage
        if let was = existing {
            if first == PagePiece.canonical(was.laid), waiting.isEmpty {
                page = was
            } else {
                guard let changed = await state.editPage(was, pieces: first) else { return false }
                page = changed
            }
        } else {
            let made: DayPage?
            switch landing {
            case .asIs, .privately: made = await state.writeToday(first, shared: false)
            case .shared: made = await state.writeToday(first, shared: true)
            case .person(let person): made = await state.writeToday(first, shared: true, to: person.id)
            }
            guard let made else { return false }
            page = made
        }
        // Photos taken off while it was written.
        for photo in page.photos ?? [] where !named.contains(photo.id) {
            await state.removePagePhoto(photo, from: page.id)
        }
        if !waiting.isEmpty {
            // Put on in the order they sit, so each new id is known by
            // what wasn't there before it.
            var swap: [String: String] = [:]
            var known = Set((state.photosOnPage(page.id)).map(\.id))
            for key in pieces.compactMap(\.photo) where waiting.contains(key) {
                guard let image = pending[key], let jpeg = image.jpegData(compressionQuality: 0.88),
                      let changed = await state.addPagePhoto(to: page.id, jpeg: jpeg)
                else { continue }
                let ids = Set((changed.photos ?? []).map(\.id))
                if let new = ids.subtracting(known).first { swap[key] = new }
                known = ids
                page = changed
            }
            // The words once more, each new photo where it was put.
            let placed = PagePiece.canonical(pieces.compactMap { piece -> PagePiece? in
                guard let key = piece.photo, key.hasPrefix("pending:") else { return piece }
                return swap[key].map(PagePiece.photo)
            })
            guard let changed = await state.editPage(page, pieces: placed) else { return false }
            page = changed
        }
        // Somewhere else chosen for it while it was open (build 52).
        if existing != nil, moves {
            let now = state.journalPages.first { $0.id == page.id } ?? page
            switch landing {
            case .asIs: return true
            case .privately: return await state.sharePage(now, shared: false)
            case .shared: return await state.sharePage(now, shared: true)
            case .person(let person): return await state.sharePage(now, shared: true, to: person.id)
            }
        }
        return true
    }
}

/// One suggestion over a new page (build 63): faint handwriting on the
/// line above the first, the words a button that puts them on the page,
/// a small arrow that brings another. A suggestion, not a destination.
struct PromptLine: View {
    let words: String
    let layout: BookLayout
    let take: () -> Void
    let another: () -> Void

    /// How many lines on the page it may take, and only at the
    /// accessibility sizes: elsewhere it's one.
    var lines: Int = 1

    /// How far a long suggestion's hand may shrink to stay on its one
    /// line. At the default size none needs to (`WritingPromptTests`);
    /// at xL to xxxL, on a narrow phone, a long one may.
    static let least: CGFloat = 0.8
    /// The most lines a suggestion takes, at the accessibility sizes.
    static let most = 3

    /// Its hand and the arrow beside it are `WritingPrompt`'s, so the test
    /// that every suggestion fits measures what the page draws.
    static func font(_ layout: BookLayout) -> UIFont { WritingPrompt.font(hand: layout.fontSize) }

    /// The arrow grows with the text, from 12 (it was 12, fixed, until
    /// build 93's type scale report) to twice that.
    @ScaledMetric(relativeTo: .body) private var glyph: CGFloat = 12

    var body: some View {
        let font = Self.font(layout)
        HStack(alignment: .top, spacing: WritingPrompt.gap) {
            Button(action: take) {
                Text(words)
                    .font(Font(font))
                    .foregroundStyle(EInk.inkFaint.color)
                    .lineLimit(lines)
                    .minimumScaleFactor(lines == 1 ? Self.least : 1)
                    // A line every pitch, as the page's rules are.
                    .lineSpacing(max(0, layout.pitch - font.lineHeight))
                    .frame(maxWidth: .infinity, minHeight: layout.pitch * CGFloat(lines), alignment: .leading)
                    // At least 44 tall to the finger, the extra above and
                    // below the line, where the arrow's has always been.
                    .frame(minHeight: WritingPrompt.arrow)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Suggestion: \(words)")
            .accessibilityHint("Puts it at the top of the page")
            Button(action: another) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: min(glyph, 24), weight: .light))
                    .foregroundStyle(EInk.inkFaint.color)
                    .frame(width: WritingPrompt.arrow, height: max(WritingPrompt.arrow, layout.pitch))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Another suggestion")
        }
        // Centred on its line: what's over 44 to the finger stands out
        // above and below it evenly.
        .frame(width: layout.textWidth, height: layout.pitch * CGFloat(lines))
    }
}

/// One logging mark drawn on its own (build 96): over an empty line where
/// one has been begun, and in the mark menu.
final class LogMarkView: UIView {
    private var log: PageLog?
    private var baseline: CGFloat = 0
    private var font = BookHand.font(17)
    private var color = EInk.ink.ui

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        isAccessibilityElement = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    func set(_ log: PageLog, baseline: CGFloat, font: UIFont, color: UIColor) {
        self.log = log
        self.baseline = baseline
        self.font = font
        self.color = color
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let log else { return }
        PageMarks.drawLog(log, x: 0, baseline: baseline, font: font, color: color)
    }

    /// The mark as a small template image, for a menu.
    static func image(_ log: PageLog) -> UIImage {
        let font = BookHand.font(22)
        let size = CGSize(width: 18, height: 18)
        return UIGraphicsImageRenderer(size: size).image { _ in
            PageMarks.drawLog(log, x: 9 - (22 * 0.32).rounded(), baseline: 9 + font.xHeight * 0.5, font: font, color: EInk.ink.ui)
        }.withRenderingMode(.alwaysTemplate)
    }
}
