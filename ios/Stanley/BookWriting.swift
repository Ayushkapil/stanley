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
    /// What's on the page, for whoever needs to know whether anything is.
    /// The page itself is the text view's; nothing is set back into it.
    @Binding var text: String
    /// The pen in hand.
    let ink: Ink
    /// What the page held when writing began, ink by ink.
    let start: [InkRun]
    let handle: EditorHandle
    let layout: BookLayout
    /// The most a page holds. Far past a day's writing; never shown.
    let limit: Int
    /// Room left above the first line: a line's worth while a suggestion
    /// sits over a new page (build 63), none otherwise.
    var lead: CGFloat = 0

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> RuledTextView {
        // The words begin and end where the page's do.
        let view = RuledTextView(fontSize: layout.fontSize, left: layout.left, right: layout.width - layout.right)
        view.delegate = context.coordinator
        view.load(start, pen: ink)
        view.settle(lead: lead, sliding: false)
        handle.view = view
        return view
    }

    func updateUIView(_ view: RuledTextView, context: Context) {
        context.coordinator.parent = self
        if view.ink != ink { view.use(ink) }
        if view.lead != lead { view.settle(lead: lead, sliding: true) }
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: RuledEditor
        init(_ parent: RuledEditor) { self.parent = parent }

        func textViewDidChange(_ textView: UITextView) {
            guard let view = textView as? RuledTextView else { return }
            view.mend()
            parent.text = view.text
            view.layRules()
        }

        /// Wherever the cursor is put, what's written next is in the pen
        /// in hand. (Left alone, a text view takes up the ink of whatever
        /// the cursor lands beside.)
        func textViewDidChangeSelection(_ textView: UITextView) {
            (textView as? RuledTextView)?.takeUpPen()
        }

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            (textView.text as NSString).length - range.length + (text as NSString).length <= parent.limit
        }
    }
}

extension NSAttributedString.Key {
    /// Which of the three inks a stretch of a page being written is in.
    /// The color is drawn from it; this is what's read back when the page
    /// is kept, since a color that changes with the room can't be compared.
    static let ink = NSAttributedString.Key("stanley.ink")
}

final class RuledTextView: UITextView {
    private let rules = UIView()
    private let hand: UIFont
    private let pitch: CGFloat
    private(set) var ink: Ink = .black

    init(fontSize: CGFloat, left: CGFloat, right: CGFloat) {
        hand = BookHand.font(fontSize)
        pitch = ceil(hand.lineHeight)
        let storage = NSTextStorage()
        let manager = NSLayoutManager()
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
        textContainerInset = UIEdgeInsets(top: 0, left: left, bottom: 28, right: right)
        showsVerticalScrollIndicator = false
        autocapitalizationType = .sentences
        rules.isUserInteractionEnabled = false
        insertSubview(rules, at: 0)
        accessibilityLabel = "Today's page"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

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
        let words = NSAttributedString(string: line + "\n", attributes: attributes(ink))
        textStorage.insert(words, at: 0)
        selectedRange = NSRange(location: words.length, length: 0)
        delegate?.textViewDidChange?(self)
        if !isFirstResponder { becomeFirstResponder() }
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

    private func attributes(_ ink: Ink) -> [NSAttributedString.Key: Any] {
        let style = NSMutableParagraphStyle()
        style.minimumLineHeight = pitch
        style.maximumLineHeight = pitch
        return [.font: hand, .foregroundColor: ink.ui, .paragraphStyle: style, .ink: ink.rawValue]
    }

    /// Lay down what the page already holds, each stretch in its ink, and
    /// take up a pen.
    func load(_ runs: [InkRun], pen: Ink) {
        let page = NSMutableAttributedString()
        for run in runs {
            page.append(NSAttributedString(string: run.text, attributes: attributes(Ink.named(run.ink))))
        }
        attributedText = page
        ink = pen
        typingAttributes = attributes(pen)
        tintColor = pen.ui
        layRules()
    }

    /// Take up another pen: what's written from here on is in this ink.
    /// What's already on the page keeps the ink it was written in (build
    /// 50; until then a change of ink set the whole page in it), unless
    /// some of it is selected, and then the selection is gone over in it.
    func use(_ ink: Ink) {
        self.ink = ink
        let selection = selectedRange
        if selection.length > 0 {
            textStorage.addAttributes([.foregroundColor: ink.ui, .ink: ink.rawValue], range: selection)
            delegate?.textViewDidChange?(self)
        }
        typingAttributes = attributes(ink)
        tintColor = ink.ui
    }

    /// The pen in hand is what writes next, wherever the cursor is.
    func takeUpPen() {
        // Not in the middle of composing a character: that's the
        // keyboard's to finish.
        guard markedTextRange == nil else { return }
        typingAttributes = attributes(ink)
    }

    /// Anything that arrived without an ink of the page's (pasted from
    /// somewhere else, say) is in the pen in hand, and in the page's hand.
    /// (Only the ink is looked for: the text system puts a font of its
    /// own on an emoji, and that's not a stray.)
    func mend() {
        let whole = NSRange(location: 0, length: textStorage.length)
        guard whole.length > 0 else { return }
        var strays: [NSRange] = []
        textStorage.enumerateAttribute(.ink, in: whole) { value, range, _ in
            if (value as? String).flatMap(Ink.init(rawValue:)) == nil { strays.append(range) }
        }
        guard !strays.isEmpty else { return }
        let selection = selectedRange
        textStorage.beginEditing()
        for range in strays {
            let kept = textStorage.attribute(.ink, at: range.location, effectiveRange: nil) as? String
            textStorage.setAttributes(attributes(kept.flatMap(Ink.init(rawValue:)) ?? ink), range: range)
        }
        textStorage.endEditing()
        selectedRange = selection
    }

    /// The page as it would be kept: its words without the space at either
    /// end, ink by ink.
    func stretches() -> [InkRun] {
        let all = textStorage.string as NSString
        let blank = CharacterSet.whitespacesAndNewlines
        var from = 0
        var to = all.length
        while from < to, let scalar = UnicodeScalar(all.character(at: from)), blank.contains(scalar) { from += 1 }
        while to > from, let scalar = UnicodeScalar(all.character(at: to - 1)), blank.contains(scalar) { to -= 1 }
        var runs: [InkRun] = []
        textStorage.enumerateAttribute(.ink, in: NSRange(location: from, length: to - from)) { value, range, _ in
            let name = (value as? String).flatMap(Ink.init(rawValue:))?.rawValue ?? ink.rawValue
            let words = all.substring(with: range)
            if let last = runs.last, last.ink == name {
                runs[runs.count - 1] = InkRun(ink: name, text: last.text + words)
            } else {
                runs.append(InkRun(ink: name, text: words))
            }
        }
        return runs
    }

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
        let color = BookPaper.ruleUI.resolvedColor(with: traitCollection)
        let made = UIGraphicsImageRenderer(size: size).image { context in
            color.setFill()
            // Where `BookSheet` rules the page, to the half point.
            context.fill(CGRect(x: 0, y: (pitch - rise).rounded(), width: size.width, height: 0.5))
        }
        tile = made
        return made
    }

    /// The rules run from the first line to past the last, and as far as
    /// the page shows, so a short page is still a ruled one.
    func layRules() {
        let height = max(contentSize.height, bounds.height) + bounds.height
        let frame = CGRect(x: 0, y: textContainerInset.top, width: bounds.width, height: height)
        if rules.frame != frame { rules.frame = frame }
        // Ruled only when the paper is (build 52).
        rules.isHidden = !RuledPaper.on
        rules.backgroundColor = UIColor(patternImage: ruleTile())
        sendSubviewToBack(rules)
    }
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
                        .fill(choice.color)
                        .frame(width: 20, height: 20)
                        .padding(4)
                        .overlay {
                            Circle()
                                .strokeBorder(choice.color.opacity(ink == choice ? 0.9 : 0), lineWidth: 1.5)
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
    @AppStorage("stanley.atmosphere") private var raw = "auto"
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
    /// What the page held when writing began; nil until that's known.
    @State private var start: [InkRun]?
    @State private var handle = EditorHandle()
    @State private var saving = false
    @State private var confirmDiscard = false
    @State private var confirmDelete = false
    /// The suggestion over a new page, by its place in `WritingPrompt.all`
    /// (build 63); nil once it's taken or written past, or on a page that
    /// was already written.
    @State private var prompt: Int?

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
    /// The page as it stands, ink by ink.
    private var written: [InkRun] { handle.view?.stretches() ?? [] }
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
    private var changed: Bool { written != (existing?.stretches ?? []) }

    var body: some View {
        let accent = Atmosphere.resolve(raw).palette.accent
        VStack(spacing: 0) {
            Group {
                if let start {
                    RuledEditor(
                        text: $text, ink: ink, start: start, handle: handle, layout: layout, limit: 50_000,
                        lead: prompt == nil ? 0 : layout.pitch
                    )
                } else {
                    Color.clear
                }
            }
            .padding(.top, layout.contentTop)
            // The three inks, where the page's number is when it's read.
            InkPicker(ink: $ink)
                .frame(width: layout.textWidth, height: BookLayout.foot)
                .frame(maxWidth: .infinity)
                .padding(.leading, layout.left)
                .padding(.trailing, layout.width - layout.right)
        }
        .frame(width: layout.width)
        .overlay(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                PageHeading(text: BookType.dayTitle(date), layout: layout)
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
                            color: sharing == nil ? BookPaper.quiet : accent, layout: layout
                        )
                        .contentShape(Rectangle())
                    }
                    .accessibilityLabel(sharing.map { "Shared with \($0)" } ?? "Private")
                    .accessibilityHint("Chooses who reads this page")
                } else {
                    PageTag(
                        text: sharing.map { "Shared with \($0)" } ?? "Private",
                        color: sharing == nil ? BookPaper.quiet : accent, layout: layout
                    )
                }
                HStack(spacing: 18) {
                    Button("Cancel") { cancel() }
                        .wordButton(.subheadline, bold: false)
                        .foregroundStyle(BookPaper.quiet)
                    Button(saving ? "Keeping…" : "Done") { done() }
                        .wordButton(.subheadline)
                        .foregroundStyle(accent)
                        .disabled(saving || (words.isEmpty && existing == nil))
                        .opacity(words.isEmpty && existing == nil ? 0.4 : 1)
                }
                .frame(height: 44)
                .frame(width: layout.textWidth, alignment: .trailing)
                .position(x: layout.middle, y: layout.headY)
            }
            .frame(width: layout.width, height: layout.contentTop, alignment: .topLeading)
        }
        .overlay(alignment: .topLeading) {
            // A suggestion, on the line above where the writing begins.
            if let prompt {
                PromptLine(
                    words: WritingPrompt.all[prompt], layout: layout,
                    take: { take(prompt) },
                    another: { self.prompt = WritingPrompt.after(prompt, fits: fits) ?? prompt }
                )
                .offset(x: layout.left, y: layout.contentTop)
                .transition(.opacity)
            }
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
            let held = existing?.stretches ?? []
            text = existing?.body ?? ""
            if let last = held.last { ink = Ink.named(last.ink) }
            // A new page, and only a new one, is offered somewhere to begin.
            if case .today = target, existing == nil {
                prompt = WritingPrompt.first(fits: fits)
            }
            start = held
        }
        // Written past: the suggestion goes, and the page slides up into
        // the room it had. Nothing is kept of it.
        .onChange(of: text) { _, now in
            guard prompt != nil, !now.isEmpty else { return }
            prompt = nil
        }
        .alert("Today already has a page there", isPresented: Binding(
            get: { taken != nil }, set: { if !$0 { taken = nil } }
        )) {
            Button("Keep Writing", role: .cancel) {}
        } message: {
            Text("A day has one page in each book, and today's in \(taken ?? "that book") is written. Choose another place for this one, or go on with that page there.")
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

    /// Whether a suggestion fits on its one line, with the arrow beside
    /// it, the hand no smaller than `PromptLine.least` of its size.
    private func fits(_ words: String) -> Bool {
        let width = (words as NSString).size(withAttributes: [.font: PromptLine.font(layout)]).width
        return width * PromptLine.least <= layout.textWidth - PromptLine.arrow - 6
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
        let runs = written
        // Nothing rewritten and nowhere new to land: as it was.
        guard runs != (existing?.stretches ?? []) || moves else { close(false); return }
        // Every word rubbed out of a page that was there: it's being torn out.
        if runs.isEmpty {
            confirmDelete = true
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
            let kept: Bool
            if let was = existing {
                var done = runs == was.stretches ? true : await state.editPage(was, runs: runs)
                // Somewhere else chosen for it while it was open (build 52).
                if done, moves {
                    let now = state.journalPages.first { $0.id == was.id } ?? was
                    switch landing {
                    case .asIs: break
                    case .privately: done = await state.sharePage(now, shared: false)
                    case .shared: done = await state.sharePage(now, shared: true)
                    case .person(let person): done = await state.sharePage(now, shared: true, to: person.id)
                    }
                }
                kept = done
            } else {
                // A new page, in the book chosen for it (your own, unless
                // it was a shared one).
                switch landing {
                case .asIs, .privately: kept = await state.writeToday(runs, shared: false)
                case .shared: kept = await state.writeToday(runs, shared: true)
                case .person(let person): kept = await state.writeToday(runs, shared: true, to: person.id)
                }
            }
            saving = false
            if kept {
                Haptics.pageKept()
                close(true)
            }
        }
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

    /// The arrow's target, square.
    static let arrow: CGFloat = 44
    /// How far a long suggestion's hand may shrink to stay on its line.
    static let least: CGFloat = 0.8

    static func font(_ layout: BookLayout) -> UIFont { BookHand.font(layout.fontSize - 3) }

    var body: some View {
        HStack(spacing: 6) {
            Button(action: take) {
                Text(words)
                    .font(Font(Self.font(layout)))
                    .foregroundStyle(BookPaper.quiet.opacity(0.8))
                    .lineLimit(1)
                    .minimumScaleFactor(Self.least)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Suggestion: \(words)")
            .accessibilityHint("Puts it at the top of the page")
            Button(action: another) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .light))
                    .foregroundStyle(BookPaper.quiet.opacity(0.8))
                    .frame(width: Self.arrow, height: Self.arrow)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Another suggestion")
        }
        .frame(width: layout.textWidth, height: layout.pitch)
    }
}
