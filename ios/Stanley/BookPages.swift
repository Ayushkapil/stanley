import SwiftUI
import UIKit

// The pages of the journal, drawn (builds 45 and 46). Each is the whole
// page, paper to its edges: ruled where it's written on, plain where
// something is pasted or tucked in, its date small at the head and its
// number at the middle of the foot. This is the one place in Stanley where
// paper is right, so it has a grain; in the dark it's a very dark charcoal,
// so it still reads as a page.

/// What a page can ask the book to do. The book asks before anything is
/// thrown away.
struct BookActions {
    var write: () -> Void = {}
    var edit: (DayPage) -> Void = { _ in }
    var changeInk: (DayPage, Ink) -> Void = { _, _ in }
    var delete: (DayPage) -> Void = { _ in }
    var openPhoto: (HeldPage) -> Void = { _ in }
    var deleteReflection: (Reflection) -> Void = { _ in }
    var deleteLetter: (Letter) -> Void = { _ in }
    var reportLetter: (Letter) -> Void = { _ in }
    /// The circle a page can be shared with (build 51): its name, or nil
    /// where there's no sharing (no circle, or a server that keeps none).
    var shareWith: String?
    var share: (DayPage) -> Void = { _ in }
    var makePrivate: (DayPage) -> Void = { _ in }
    /// In the shared journal: a heart left or taken back, a page reported,
    /// and your own page there edited or taken back.
    var heart: (SharedPage) -> Void = { _ in }
    var reportPage: (SharedPage) -> Void = { _ in }
    var editShared: (SharedPage) -> Void = { _ in }
    var privateShared: (SharedPage) -> Void = { _ in }
    /// The circle's other members (build 52): a page can be shared with one
    /// of them alone.
    var people: [CircleMember] = []
    var shareWithPerson: (DayPage, CircleMember) -> Void = { _, _ in }
    /// A day's question (build 86): someone else's answer reported. Your
    /// own isn't offered (the server refuses it too).
    var myId: String?
    var reportAnswer: (Answer) -> Void = { _ in }
    /// A page's photos (build 87): one put on your own page (by the
    /// page's id), or one taken off it.
    var addPhoto: (String) -> Void = { _ in }
    var removePhoto: (String, PagePhoto) -> Void = { _, _ in }
}

/// A text view that says its words once: as its label, with no value (a
/// text view's value is its text, which VoiceOver would read again).
private final class InkTextView: UITextView {
    override var accessibilityValue: String? {
        get { nil }
        set {}
    }
}

/// Words set by `BookType`, drawn exactly as `Paginator` measured them: the
/// same TextKit, the same fixed line, so they sit on the page's rules.
struct InkText: UIViewRepresentable {
    let text: NSAttributedString

    func makeCoordinator() -> Coordinator { Coordinator() }

    /// Redraws the words when a photo in them has arrived.
    final class Coordinator: NSObject {
        weak var view: UITextView?
        override init() {
            super.init()
            NotificationCenter.default.addObserver(self, selector: #selector(arrived), name: PageArt.arrived, object: nil)
        }
        @objc private func arrived() {
            guard let view else { return }
            view.layoutManager.invalidateDisplay(forCharacterRange: NSRange(location: 0, length: view.textStorage.length))
        }
    }

    func makeUIView(context: Context) -> UITextView {
        // TextKit 1, with the layout manager that draws a highlight as a
        // highlighter does (build 91).
        let storage = NSTextStorage()
        let manager = HighlightLayoutManager()
        storage.addLayoutManager(manager)
        let container = NSTextContainer(size: CGSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        manager.addTextContainer(container)
        let view = InkTextView(frame: .zero, textContainer: container)
        context.coordinator.view = view
        view.isEditable = false
        view.isSelectable = false
        view.isScrollEnabled = false
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.layoutManager.usesFontLeading = false
        view.clipsToBounds = false
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        view.showsVerticalScrollIndicator = false
        view.showsHorizontalScrollIndicator = false
        // Read as the words and nothing else (build 67). A text view is a
        // scroll view, and left to itself it put its two scroll bars in
        // the tree ("Vertical scroll bar, 1 page") under every written
        // page and each half of a spread. As one element of its own,
        // static text with the words as its label, it has no children.
        view.isAccessibilityElement = true
        view.accessibilityTraits = .staticText
        view.accessibilityLabel = PageText.spoken(text)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        if view.attributedText != text {
            view.attributedText = text
            view.accessibilityLabel = PageText.spoken(text)
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, let height = proposal.height else { return nil }
        return CGSize(width: width, height: height)
    }
}

/// The paper of a page: its color, its grain, the rules if it's a written
/// page, the shade where it meets the spine and where it falls away at its
/// outer edge.
struct BookSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(RuledPaper.key) private var ruled = false
    let layout: BookLayout
    let lined: Bool

    var body: some View {
        let dark = colorScheme == .dark
        ZStack(alignment: .topLeading) {
            BookPaper.page
            // The paper's tooth: specks in daylight; in the dark the same
            // specks barely catching the light.
            Image(uiImage: PaperGrain.tile)
                .resizable(resizingMode: .tile)
                .opacity(dark ? 0.16 : 0.3)
                .blendMode(dark ? .screen : .normal)
            if lined && ruled {
                Canvas { context, size in
                    var path = Path()
                    for row in 1...layout.rows {
                        let y = (layout.contentTop + CGFloat(row) * layout.pitch - layout.ruleRise).rounded() + 0.25
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    context.stroke(path, with: .color(BookPaper.rule), lineWidth: 0.5)
                }
            }
            // Where the page curves down into the spine. Always the left:
            // on a phone one page shows at a time, and every page turns on
            // its left edge.
            LinearGradient(
                colors: [.black.opacity(dark ? 0.4 : 0.07), .clear],
                startPoint: .leading, endPoint: .trailing
            )
            .frame(width: 26)
            .frame(maxWidth: .infinity, alignment: .leading)
            // And the other side, where it falls away to the pages under it.
            LinearGradient(
                colors: [.clear, .black.opacity(dark ? 0.22 : 0.035)],
                startPoint: .leading, endPoint: .trailing
            )
            .frame(width: 7)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(width: layout.width, height: layout.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// What's printed small at the head of a page, top left: its date. It's
/// the page's furniture, not its writing (build 68): the small tracked
/// capitals labels have everywhere, in the secondary, so it doesn't
/// compete with what's written under it. The hand is for the writing.
/// (Build 67 had it in the hand at full strength; before that, in the
/// hand at 70% of the page's ink, which the accessibility audit failed.)
/// Since build 93's type scale report it's Caption 2's size, 11 at the
/// default and growing to AX2's 24 (`BookLayout.headLabel`); it was 10,
/// and could shrink to 7 to stay on its line.
struct PageHeading: View {
    let text: String
    let layout: BookLayout
    /// How wide it may run: the text's width on a page being read, and in
    /// the editor short of Cancel and Done when they share its line.
    var width: CGFloat? = nil

    var body: some View {
        let width = width ?? layout.textWidth
        Text(text)
            .font(.system(size: layout.headLabel, weight: .semibold))
            .tracking(layout.headLabel * 0.11)
            .textCase(.uppercase)
            .foregroundStyle(BookPaper.quiet)
            .lineLimit(1)
            .minimumScaleFactor(0.9)
            .frame(width: width, alignment: .leading)
            .position(x: layout.left + width / 2, y: layout.headY)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Under the date, the same size: whether a page is shared, and with
/// whom. On a page being read it's there only when the page is shared; on
/// a page being written it always says where the page will land. It was
/// 9.5 and fixed until build 93's type scale report.
struct PageTag: View {
    let text: String
    var color: Color = BookPaper.quiet
    let layout: BookLayout

    var body: some View {
        Text(text)
            .font(.system(size: layout.headLabel, weight: .semibold))
            .tracking(layout.headLabel * 0.09)
            .textCase(.uppercase)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.9)
            .frame(width: layout.textWidth, alignment: .leading)
            .position(x: layout.middle, y: layout.tagY)
    }
}

/// The cursor on a blank page, waiting where the first word will go.
private struct WaitingCaret: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let color: Color
    let height: CGFloat
    /// Off in the grid of small pages: nothing blinks there.
    let blinks: Bool
    @State private var lit = true

    var body: some View {
        RoundedRectangle(cornerRadius: 1, style: .continuous)
            .fill(color)
            .frame(width: 2, height: height)
            .opacity(lit ? 1 : 0)
            .onAppear {
                guard blinks, !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.5).delay(0.3).repeatForever(autoreverses: true)) { lit = false }
            }
            .accessibilityHidden(true)
    }
}

/// One page of the journal, whole.
struct BookPageView: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var colorScheme
    /// The ink a new page starts in: the last one used, or the one picked
    /// from the three at the foot of today's blank page.
    @AppStorage(InkWell.key) private var inkRaw = Ink.black.rawValue
    let page: BookPage
    /// Its number, from 1.
    let number: Int
    let layout: BookLayout
    var actions = BookActions()
    /// Off for a thumbnail in the page grid: nothing on it is pressed.
    var live = true
    /// On the Journal's landing (build 88): the book's name, said in the
    /// running head with the page's number (today's) or its day (any
    /// other); the inks at the foot's left and the number in its corner.
    var landing: String? = nil

    var body: some View {
        ZStack(alignment: .topLeading) {
            BookSheet(layout: layout, lined: page.lined)
            // Read in the page's order (build 67): its date, where it's
            // shared, what's on it, its number. Left to the stack, the
            // date came after the words.
            if let heading = runningHead {
                PageHeading(text: heading, layout: layout)
                    .accessibilitySortPriority(3)
            }
            // A page of your own that's in a circle's shared journal says so.
            if case .written(let written) = page.kind, let with = written.sharedWith, page.part == 0 {
                PageTag(text: "Shared with \(with)", layout: layout)
                    .accessibilitySortPriority(2)
            }
            // A page for one person says so, whichever side of it you're on.
            if case .single(let single) = page.kind {
                PageTag(text: single.mine ? "Shared with \(single.to?.displayName ?? "one person")" : "For you", layout: layout)
                    .accessibilitySortPriority(2)
            }
            content
            foot
                .accessibilitySortPriority(-1)
        }
        .frame(width: layout.width, height: layout.height)
        .contentShape(Rectangle())
        .modifier(TodayTap(page: page, actions: actions, live: live))
        .modifier(PageMenu(page: page, actions: actions, live: live))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(page.name)
    }

    /// What the head of the page says: its day; on the landing, whose book
    /// and where in it (the day is over the page already, for today's).
    private var runningHead: String? {
        guard let landing else { return page.heading }
        let place = page.isToday ? "Page \(number)" : page.heading
        return [landing, place].compactMap { $0 }.joined(separator: " · ")
    }

    /// The middle of the foot: the page's number when it's read. Today's
    /// blank page has the three inks there instead, since it's being
    /// written; a month's opening page has nothing, as in a printed book.
    @ViewBuilder
    private var foot: some View {
        switch page.kind {
        case .chapter, .oursEmpty:
            EmptyView()
        case _ where landing != nil:
            // The landing (build 88): the inks at the left on today's
            // blank page, the number in the corner on every page.
            ZStack(alignment: .topLeading) {
                if case .today = page.kind, live {
                    InkPicker(ink: Binding(get: { Ink.named(inkRaw) }, set: { inkRaw = $0.rawValue }))
                        .position(x: layout.left + 54, y: layout.numberY)
                }
                Text("\(number)")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(BookPaper.quiet)
                    // Furniture, like the date: it stops growing at AX2,
                    // where it would otherwise outgrow the foot.
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .position(x: layout.right - 6, y: layout.numberY)
                    .accessibilityLabel("Page \(number)")
            }
        case .today where live:
            InkPicker(ink: Binding(get: { Ink.named(inkRaw) }, set: { inkRaw = $0.rawValue }))
                .position(x: layout.middle, y: layout.numberY)
        default:
            Text("\(number)")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(BookPaper.quiet)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .position(x: layout.middle, y: layout.numberY)
                .accessibilityLabel("Page \(number)")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch page.kind {
        case .chapter:
            chapter
        case .written, .reflection, .question:
            written
        case .today:
            blank
        case .photo(let held):
            pasted { photo(held) }
        case .tombstone(let memory):
            pasted { tombstone(memory) }
        case .letter(let letter):
            pasted { self.letter(letter) }
        case .spread(let spread, let odd):
            SpreadView(day: page.date, spread: spread, oddOneOut: odd, layout: layout, actions: actions, live: live)
        case .oursEmpty:
            SpreadView(day: page.date, spread: nil, layout: layout, actions: actions, live: live)
        case .single(let single):
            SingleView(page: single, layout: layout, actions: actions, live: live)
        }
    }

    // MARK: a month's opening page

    private var chapter: some View {
        ZStack(alignment: .topLeading) {
            // What the journal is called, small, where a day's page has
            // its date (it had a cover to be written on until build 46).
            PageHeading(text: JournalName.shown(state.journalTitle), layout: layout)
            month
        }
        .frame(width: layout.width, height: layout.height)
    }

    private var month: some View {
        VStack(spacing: 14) {
            Text(page.date.formatted(.dateTime.month(.wide)))
                .font(.custom(BookHand.font(44, bold: true).fontName, size: 44, relativeTo: .largeTitle))
                .foregroundStyle(Ink.black.color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Rectangle()
                .fill(BookPaper.quiet.opacity(0.5))
                .frame(width: 44, height: 0.5)
            Text(page.date.formatted(.dateTime.year()))
                .font(.custom(BookHand.font(22).fontName, size: 22, relativeTo: .title3))
                .foregroundStyle(BookPaper.quiet)
        }
        .frame(width: layout.textWidth)
        .position(x: layout.middle, y: layout.height * 0.44)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    // MARK: a written page

    private var written: some View {
        ZStack(alignment: .topLeading) {
            // The photos its writer put on it (build 87), at the head of
            // its first page; the words begin on the line below them.
            if case .written(let day) = page.kind, page.band > 0, case let photos = BookType.loose(day.photos), !photos.isEmpty {
                PagePrints(photos: photos, pageId: day.id, remove: live ? { actions.removePhoto(day.id, $0) } : nil)
                    .frame(width: layout.textWidth, height: page.band)
            }
            if let text = page.text {
                InkText(text: text)
                    .frame(width: layout.textWidth, height: layout.textHeight - page.band, alignment: .topLeading)
                    .offset(y: page.band)
                    .accessibilityLabel(PageText.spoken(text))
                    // The words, then the photos.
                    .accessibilitySortPriority(1)
            }
            // The week's photos that are still there, under a reflection's
            // last lines when there's room on the page for them.
            if case .reflection(let reflection) = page.kind, page.part == page.parts - 1,
               !reflection.photos.isEmpty,
               page.textHeight + layout.pitch + 64 <= layout.textHeight {
                HStack(spacing: 10) {
                    ForEach(reflection.photos.prefix(7)) { photo in
                        WeekPhotoThumb(photo: photo, width: 36)
                    }
                }
                .offset(y: page.textHeight + layout.pitch * 0.6)
            }
        }
        .frame(width: layout.textWidth, height: layout.textHeight, alignment: .topLeading)
        .offset(x: layout.left, y: layout.contentTop)
    }

    /// Today's page, waiting: ruled, its date at the head, and the cursor
    /// on the first line. A tap anywhere on the page begins writing
    /// (`TodayTap`); this is the same thing for VoiceOver.
    private var blank: some View {
        ZStack(alignment: .topLeading) {
            WaitingCaret(color: Ink.named(inkRaw).color, height: layout.pitch - 7, blinks: live)
                .offset(x: layout.left, y: layout.contentTop + 4)
            // A faint line in the hand, where the first words will go
            // (build 88): the page says what it's for until it's written.
            // Since build 93 the hand grows past 25 with the text size,
            // and at the largest it takes a second ruled line rather than
            // stopping at "tod…"; the first line sits where it always did.
            let gap = max(layout.pitch - layout.font.lineHeight, 0)
            Text("What happened today?")
                .font(Font(layout.font))
                .lineSpacing(gap)
                .foregroundStyle(BookPaper.quiet.opacity(0.55))
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .padding(.top, gap / 2)
                .frame(width: max(layout.textWidth - 10, 0), height: layout.pitch * 2, alignment: .topLeading)
                .offset(x: layout.left + 10, y: layout.contentTop)
                .accessibilityHidden(true)
            Button(action: actions.write) {
                Color.clear
                    .frame(width: layout.textWidth, height: layout.textHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!live)
            .offset(x: layout.left, y: layout.contentTop)
            .accessibilityLabel("Today's page is blank. Write it.")
        }
    }

    // MARK: something pasted or tucked in

    /// A plain page with one thing on it, under the date.
    private func pasted<Inner: View>(@ViewBuilder _ inner: () -> Inner) -> some View {
        inner()
            .frame(width: layout.textWidth, height: layout.textHeight, alignment: .top)
            .offset(x: layout.left, y: layout.contentTop)
    }

    /// A kept photo, pasted in a little crooked, with what was written
    /// under it in a hand.
    private func photo(_ held: HeldPage) -> some View {
        let memory = held.memory
        let mine = state.myId != nil && held.friend.id == state.myId
        // The print gives up height to the words under it, never the
        // other way.
        let room = layout.textHeight
        let width = min(layout.textWidth * 0.84, (room * 0.6) * PhotoShape.aspect)
        let lean = max(0.7, abs(PrintTilt.degrees(memory.id)) * 1.6) * (number.isMultiple(of: 2) ? 1 : -1)
        let pictures = memory.pictures
        // A day of several photos (build 84) is pasted in as the scrapbook
        // lays it in Today, as tall as one print would be and a little wider.
        let page = min(layout.textWidth * 0.94, room * 0.6 * Placement.pageAspect)
        return VStack(alignment: .leading, spacing: 14) {
            Button { actions.openPhoto(held) } label: {
                if pictures.count > 1 {
                    Scrapbook(pictures: pictures, seed: memory.id, shadow: colorScheme == .dark ? 0 : 4) { picture in
                        heldPrint(picture).asPrint(corner: 4)
                    }
                    .frame(width: page)
                } else {
                    heldPrint(pictures.first)
                        .frame(width: width, height: width / PhotoShape.aspect)
                        .asPrint(corner: 4, tilt: lean)
                        // Pasted in: the page shows a little shadow under it.
                        .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.10), radius: 6, y: 3)
                }
            }
            .buttonStyle(PressedPrint())
            .disabled(!live)
            .frame(maxWidth: .infinity)
            .padding(.top, 14)
            .accessibilityLabel(memory.caption.flatMap { $0.isEmpty ? nil : "Held photo: \($0)" } ?? "Held photo")
            .accessibilityHint("Opens it large")

            VStack(alignment: .leading, spacing: 4) {
                if let caption = memory.caption, !caption.isEmpty {
                    Text(caption)
                        .font(.custom(layout.font.fontName, fixedSize: layout.fontSize))
                        .foregroundStyle(Ink.black.color)
                        .lineLimit(3)
                }
                Text(photoLine(held, mine: mine))
                    .font(.footnote)
                    .foregroundStyle(BookPaper.quiet)
                    .lineLimit(2)
                // What you wrote about the day on your own photo.
                if let words = memory.journal, !words.isEmpty {
                    Text(words)
                        .font(.custom(layout.font.fontName, fixedSize: layout.fontSize - 2))
                        .foregroundStyle(Ink.black.color.opacity(0.85))
                        .lineLimit(5)
                        .padding(.top, 6)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, (layout.textWidth - width) / 2)
        }
    }

    /// "From Ines · Collins · Climbing Club": whose it was, where, and the
    /// circle once there's more than one to tell apart.
    /// One photo of a kept day, filling its print.
    private func heldPrint(_ picture: PhotoImage?) -> some View {
        Color.clear
            .overlay {
                SignedImage(url: picture.flatMap { state.api.absoluteURL($0.image) }) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    Rectangle().fill(BookPaper.quiet.opacity(0.15))
                }
            }
            .clipped()
    }

    private func photoLine(_ held: HeldPage, mine: Bool) -> String {
        var parts = [mine ? "Yours" : "From \(held.friend.displayName)"]
        if let place = held.memory.location, !place.isEmpty { parts.append(place) }
        if state.circles.count > 1, let circle = held.memory.circleName { parts.append(circle) }
        return parts.joined(separator: " · ")
    }

    /// An honest absence: where the photo was, and that it was.
    private func tombstone(_ memory: Memory) -> some View {
        let width = layout.textWidth * 0.62
        return VStack(spacing: 6) {
            Text("A memory was here")
                .font(.custom(layout.font.fontName, fixedSize: layout.fontSize))
                .foregroundStyle(BookPaper.quiet)
        }
        .frame(width: width, height: width / PhotoShape.aspect)
        .overlay {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(BookPaper.quiet.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
        .rotationEffect(.degrees(number.isMultiple(of: 2) ? 0.8 : -0.8))
        .padding(.top, 28)
        .accessibilityElement(children: .combine)
    }

    /// A letter written to you, lying open on the page on its own paper.
    private func letter(_ letter: Letter) -> some View {
        let inset = BookLayout.letterInset
        return Group {
            if let text = page.text {
                InkText(text: text)
                    .frame(width: layout.letterTextWidth, height: page.textHeight, alignment: .topLeading)
                    .padding(inset)
                    .creamPaper(corner: 3, tilt: number.isMultiple(of: 2) ? 0.5 : -0.5)
                // (The words say themselves, once: `InkText`.)
            }
        }
        .padding(.top, 10)
    }
}

/// Today's page is still open: a tap anywhere on it begins writing, or
/// goes on with what's written. Older pages are changed from the long
/// press, so that reading one doesn't raise the keyboard.
private struct TodayTap: ViewModifier {
    let page: BookPage
    let actions: BookActions
    let live: Bool

    func body(content: Content) -> some View {
        if live, page.isToday {
            switch page.kind {
            case .written(let written):
                content
                    .onTapGesture { actions.edit(written) }
                    .accessibilityAction(named: "Write More") { actions.edit(written) }
            default:
                content.onTapGesture { actions.write() }
            }
        } else if live, let mine = ownToday {
            // Your own page today in a circle's book (build 88): a tap
            // writes more, as on today's page in your own.
            content
                .onTapGesture { actions.editShared(mine) }
                .accessibilityAction(named: "Write More") { actions.editShared(mine) }
        } else {
            content
        }
    }

    /// Today's page of yours on a spread or a page for one person.
    private var ownToday: SharedPage? {
        let today = WidgetSnapshot.day(.now)
        switch page.kind {
        case .spread(let spread, _):
            return [spread.left, spread.right].compactMap { $0 }.first { $0.mine && $0.day == today }
        case .single(let single):
            return single.mine && single.day == today ? single : nil
        default:
            return nil
        }
    }
}

/// A long press on a page: what can be done with it. A written page can be
/// edited, set in another ink, or torn out; the rest have their own few.
private struct PageMenu: ViewModifier {
    let page: BookPage
    let actions: BookActions
    let live: Bool

    func body(content: Content) -> some View {
        if live, hasMenu {
            content.contextMenu { items }
        } else {
            content
        }
    }

    private var hasMenu: Bool {
        switch page.kind {
        // A spread's two pages, and a single, have a menu of their own.
        case .chapter, .tombstone, .spread, .oursEmpty, .single: return false
        // A day's question: only when someone else answered (build 86).
        case .question(let day): return !others(day).isEmpty
        default: return true
        }
    }

    /// The answers on a day's page that aren't yours.
    private func others(_ day: QuestionDay) -> [Answer] {
        day.answers.filter { $0.author.id == nil || $0.author.id != actions.myId }
    }

    @ViewBuilder
    private var items: some View {
        switch page.kind {
        case .written(let written):
            Button { actions.edit(written) } label: { Label("Edit", systemImage: "pencil") }
            Menu {
                ForEach(Ink.allCases) { ink in
                    Button { actions.changeInk(written, ink) } label: {
                        // Ticked only where the whole page is in it.
                        if written.stretches.count == 1, Ink.named(written.ink) == ink {
                            Label(ink.name, systemImage: "checkmark")
                        } else {
                            Text(ink.name)
                        }
                    }
                }
            } label: {
                Label("Change Ink", systemImage: "pencil.tip")
            }
            // Up to two photos, as illustrations (build 87).
            if (written.photos ?? []).count < PagePrints.most {
                Button { actions.addPhoto(written.id) } label: { Label("Add Photo", systemImage: "photo.badge.plus") }
            }
            // Into the circle's shared journal, to one person in it (build
            // 52), or back to being yours alone (build 51).
            if let circle = actions.shareWith {
                if !(written.isShared && written.recipient == nil) {
                    Button { actions.share(written) } label: { Label("Share with \(circle)", systemImage: "person.2") }
                }
                if !actions.people.isEmpty {
                    Menu {
                        ForEach(actions.people) { person in
                            Button { actions.shareWithPerson(written, person) } label: {
                                if written.recipient?.id == person.id {
                                    Label(person.displayName ?? "Someone", systemImage: "checkmark")
                                } else {
                                    Text(person.displayName ?? "Someone")
                                }
                            }
                        }
                    } label: {
                        Label("Share with One Person", systemImage: "person")
                    }
                }
            }
            if written.isShared {
                Button { actions.makePrivate(written) } label: { Label("Make Private", systemImage: "lock") }
            }
            Button(role: .destructive) { actions.delete(written) } label: { Label("Delete", systemImage: "trash") }
        case .today:
            Button(action: actions.write) { Label("Write Today's Page", systemImage: "pencil") }
        case .photo(let held):
            Button { actions.openPhoto(held) } label: { Label("Open", systemImage: "arrow.up.left.and.arrow.down.right") }
        case .letter(let letter):
            Button { actions.reportLetter(letter) } label: { Label("Report Letter", systemImage: "exclamationmark.bubble") }
            Button(role: .destructive) { actions.deleteLetter(letter) } label: { Label("Delete Letter", systemImage: "trash") }
        case .reflection(let reflection):
            Button(role: .destructive) { actions.deleteReflection(reflection) } label: {
                Label("Delete Reflection", systemImage: "trash")
            }
        case .question(let day):
            // By whose it is, as the page names them; one answer, no menu
            // within the menu.
            let answers = others(day)
            if answers.count == 1, let answer = answers.first {
                Button { actions.reportAnswer(answer) } label: {
                    Label("Report \(answer.author.displayName)'s Answer", systemImage: "flag")
                }
            } else {
                Menu {
                    ForEach(answers) { answer in
                        Button(answer.author.displayName) { actions.reportAnswer(answer) }
                    }
                } label: {
                    Label("Report an Answer", systemImage: "flag")
                }
            }
        case .chapter, .tombstone, .spread, .oursEmpty, .single:
            EmptyView()
        }
    }
}

// MARK: - The shared journal's facing pages

/// A spread of the shared journal (build 51): two people's pages from the
/// same day, facing each other. On a phone the two are one above the other
/// with a thin rule between; on a screen wide enough for a book lying open
/// (the Duo's inner display) they're side by side, the fold as the spine.
/// With `spread` nil it's the shared journal with nothing in it yet. The
/// page left over when an odd number wrote is alone on its spread,
/// centered, the page that would face it blank.
struct SpreadView: View {
    @Environment(\.colorScheme) private var colorScheme
    let day: Date
    let spread: SharedSpread?
    var oddOneOut = false
    let layout: BookLayout
    let actions: BookActions
    let live: Bool

    /// What a facing page says when nobody's writing is on it.
    private var facing: String? {
        guard spread != nil else {
            return "Nobody has written here yet. Tap + and choose “Write to the shared journal”."
        }
        // Today there's still time for someone to; a day that's over is
        // simply a blank page.
        return Calendar.current.isDateInToday(day) ? "Waiting for someone else" : nil
    }

    /// Wide enough for a book lying open: two pages side by side.
    private var sideBySide: Bool {
        #if DEBUG
        // For looking at the open spread on a simulator that can't unfold.
        if ProcessInfo.processInfo.environment["STANLEY_WIDE_SPREAD"] == "1" { return true }
        #endif
        return layout.width >= BookLayout.spreadWidth
    }

    /// The margins of a page of an open spread: at the book's outer edge
    /// and at the spine. Narrower where the two pages are (the Duo's
    /// inner display with a dock down its side leaves each about 280pt).
    private func sides(_ half: CGFloat) -> (outer: CGFloat, spine: CGFloat) {
        half < 320 ? (22, 16) : (30, 22)
    }

    var body: some View {
        let top = layout.contentTop
        let tall = layout.contentBottom - top
        if oddOneOut, let spread {
            // The odd one out: one page, alone and centered. Nothing faces it.
            if sideBySide {
                let half = ((layout.width - layout.safeLeading) / 2).rounded(.down)
                SharedHalf(
                    page: spread.left, note: nil, layout: layout, size: CGSize(width: half, height: tall),
                    leading: (sides(half).outer + sides(half).spine) / 2, trailing: (sides(half).outer + sides(half).spine) / 2,
                    actions: actions, live: live
                )
                .offset(x: layout.safeLeading + ((layout.width - layout.safeLeading - half) / 2).rounded(), y: top)
            } else {
                let size = CGSize(width: layout.width, height: ((tall - 13) / 2).rounded(.down))
                SharedHalf(
                    page: spread.left, note: nil, layout: layout, size: size,
                    leading: layout.left, trailing: layout.width - layout.right, actions: actions, live: live
                )
                .offset(y: top + ((tall - size.height) / 2).rounded())
            }
        } else if sideBySide {
            // A book lying open: two pages, the spine between them.
            let half = ((layout.width - layout.safeLeading) / 2).rounded(.down)
            let size = CGSize(width: half, height: tall)
            ZStack(alignment: .topLeading) {
                SharedHalf(
                    page: spread?.left, note: nil, layout: layout, size: size,
                    leading: sides(half).outer, trailing: sides(half).spine, actions: actions, live: live
                )
                .offset(x: layout.safeLeading, y: top)
                SharedHalf(
                    page: spread?.right, note: facing, layout: layout, size: size,
                    leading: sides(half).spine, trailing: sides(half).outer, actions: actions, live: live
                )
                .offset(x: layout.safeLeading + half, y: top)
                LinearGradient(
                    colors: [.clear, .black.opacity(colorScheme == .dark ? 0.45 : 0.09), .clear],
                    startPoint: .leading, endPoint: .trailing
                )
                .frame(width: 34, height: layout.height)
                .offset(x: layout.safeLeading + half - 17)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        } else {
            let gap: CGFloat = 13
            let size = CGSize(width: layout.width, height: ((tall - gap) / 2).rounded(.down))
            let inset = layout.width - layout.right
            ZStack(alignment: .topLeading) {
                SharedHalf(
                    page: spread?.left, note: nil, layout: layout, size: size,
                    leading: layout.left, trailing: inset, actions: actions, live: live
                )
                .offset(y: top)
                // The thin rule between the two pages.
                Rectangle()
                    .fill(BookPaper.quiet.opacity(0.45))
                    .frame(width: layout.textWidth, height: 0.5)
                    .offset(x: layout.left, y: top + size.height + gap / 2)
                    .accessibilityHidden(true)
                SharedHalf(
                    page: spread?.right, note: facing, layout: layout, size: size,
                    leading: layout.left, trailing: inset, actions: actions, live: live
                )
                .offset(y: top + size.height + gap)
            }
        }
    }
}

/// One page of a spread: someone's words on ruled paper, in their inks,
/// their name small at the foot, and the heart. The foot is the heart's:
/// a tap there leaves yours or takes it back. On your own page it shows who
/// left one, as faces, never a number; nobody else is shown them. A day
/// too long for the page scrolls on it.
private struct SharedHalf: View {
    static let foot: CGFloat = 36

    @Environment(AppState.self) private var state
    @AppStorage("stanley.atmosphere") private var raw = "auto"
    @AppStorage(RuledPaper.key) private var ruled = false
    let page: SharedPage?
    /// What a page with nobody's writing on it says, if anything.
    let note: String?
    let layout: BookLayout
    /// The whole of this page, margins and all; the words sit inside
    /// `leading` and `trailing`.
    let size: CGSize
    let leading: CGFloat
    let trailing: CGFloat
    let actions: BookActions
    let live: Bool

    private var column: CGFloat { size.width - leading - trailing }
    private var area: CGFloat { size.height - (page == nil ? 0 : Self.foot) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            words
                .frame(width: size.width, height: area, alignment: .topLeading)
                .clipped()
            if let page {
                footer(page)
                    .padding(.leading, leading)
                    .padding(.trailing, trailing)
                    .frame(width: size.width, height: Self.foot)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .contentShape(Rectangle())
        .modifier(HalfMenu(page: page, actions: actions, live: live))
    }

    /// The ruled lines of this page: as many as show, or as the words need.
    private func rules(_ rows: Int) -> some View {
        Canvas { context, canvas in
            guard ruled else { return }
            var path = Path()
            for row in 1...max(rows, 1) {
                let y = (CGFloat(row) * layout.pitch - layout.ruleRise).rounded() + 0.25
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: canvas.width, y: y))
            }
            context.stroke(path, with: .color(BookPaper.rule), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var words: some View {
        let showing = Int(area / layout.pitch)
        if let page {
            let api = state.api
            let text = BookType.shared(page, layout: layout, width: column, most: area, url: { api.absoluteURL($0.url) })
            let tall = Paginator.height(text, width: column)
            // Photos from before build 91 at its head, the words below them
            // (since 91 they're in the words); the page scrolls if the two
            // together are longer than it.
            let photos = BookType.loose(page.photos)
            let band = photos.isEmpty ? 0 : PagePlacement.band(
                width: column, area: area, pitch: layout.pitch, share: 0.6, leave: 0
            )
            let rows = max(showing, Int(((band + tall) / layout.pitch).rounded(.up)))
            ScrollView(.vertical, showsIndicators: false) {
                ZStack(alignment: .topLeading) {
                    rules(rows)
                    if band > 0 {
                        PagePrints(
                            photos: photos, pageId: page.id,
                            remove: page.mine && live ? { actions.removePhoto(page.id, $0) } : nil
                        )
                        .frame(width: column, height: band)
                        .offset(x: leading)
                    }
                    InkText(text: text)
                        .frame(width: column, height: max(tall, layout.pitch), alignment: .topLeading)
                        .offset(x: leading, y: band)
                        .accessibilityLabel(page.body)
                        .accessibilitySortPriority(1)
                }
                .frame(width: size.width, height: CGFloat(rows) * layout.pitch, alignment: .topLeading)
            }
            .scrollDisabled(!live || band + tall <= area)
            .scrollBounceBehavior(.basedOnSize)
        } else {
            ZStack(alignment: .topLeading) {
                rules(showing)
                if let note {
                    Text(note)
                        .font(.custom(layout.font.fontName, fixedSize: layout.fontSize))
                        .foregroundStyle(BookPaper.quiet.opacity(0.85))
                        .lineSpacing(layout.pitch - layout.font.lineHeight)
                        .frame(width: column, alignment: .leading)
                        .offset(x: leading, y: (layout.pitch - layout.font.lineHeight) / 2)
                }
            }
        }
    }

    /// The foot of the page: whose it is, and the heart.
    @ViewBuilder
    private func footer(_ page: SharedPage) -> some View {
        let accent = Atmosphere.resolve(raw).palette.accent
        // Since build 93 the hand grows without a cap; the name keeps to
        // 21, its largest before, whose line (≈ 1.62×) fits the 36pt foot.
        let name = Text("— \(page.writer.displayName)")
            .font(.custom(layout.font.fontName, fixedSize: min(layout.headSize, 21)))
            .foregroundStyle(Ink.black.color.opacity(0.62))
            .lineLimit(1)
        if page.mine {
            // Your own page: who left a heart, as faces. Nobody else is
            // sent these, and there's never a number.
            HStack(spacing: 8) {
                name
                Spacer(minLength: 8)
                let faces = (page.hearts ?? []).filter { $0.id != nil }
                if !faces.isEmpty {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(accent.opacity(0.8))
                        .accessibilityHidden(true)
                    HStack(spacing: -7) {
                        ForEach(faces.prefix(8), id: \.id) { face in
                            AvatarView(url: face.avatarUrl, name: face.displayName, size: 20, circular: true)
                                .overlay(Circle().stroke(BookPaper.page, lineWidth: 1.5))
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Hearts from " + faces.map(\.displayName).formatted(.list(type: .and)))
                }
            }
        } else {
            // Someone else's: the foot of the page is the heart's.
            Button { actions.heart(page) } label: {
                HStack(spacing: 8) {
                    name
                    Spacer(minLength: 8)
                    Image(systemName: page.hearted ? "heart.fill" : "heart")
                        .font(.system(size: 15, weight: .light))
                        .foregroundStyle(page.hearted ? accent : BookPaper.quiet)
                        .frame(width: 24)
                }
                .frame(maxWidth: .infinity, minHeight: Self.foot)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!live)
            .accessibilityLabel("Page by \(page.writer.displayName)")
            .accessibilityValue(page.hearted ? "Your heart is on it" : "")
            .accessibilityHint(page.hearted ? "Takes your heart back" : "Leaves a heart. Only they see who.")
        }
    }
}

/// A page shared with one person (build 52), in their book and its
/// writer's: a whole page of its own, never one of a pair, its writer's
/// name and the heart at its foot as on a spread.
struct SingleView: View {
    let page: SharedPage
    let layout: BookLayout
    let actions: BookActions
    let live: Bool

    var body: some View {
        SharedHalf(
            page: page, note: nil, layout: layout,
            size: CGSize(width: layout.width, height: layout.contentBottom - layout.contentTop),
            leading: layout.left, trailing: layout.width - layout.right, actions: actions, live: live
        )
        .offset(y: layout.contentTop)
    }
}

/// A long press on one page of a spread: someone else's can be reported;
/// your own can be gone on with, or taken back to being yours alone.
private struct HalfMenu: ViewModifier {
    let page: SharedPage?
    let actions: BookActions
    let live: Bool

    func body(content: Content) -> some View {
        if live, let page {
            content.contextMenu {
                if page.mine {
                    Button { actions.editShared(page) } label: { Label("Edit", systemImage: "pencil") }
                    if (page.photos ?? []).count < PagePrints.most {
                        Button { actions.addPhoto(page.id) } label: {
                            Label("Add Photo", systemImage: "photo.badge.plus")
                        }
                    }
                    Button { actions.privateShared(page) } label: { Label("Make Private", systemImage: "lock") }
                } else {
                    Button { actions.reportPage(page) } label: {
                        Label("Report Page", systemImage: "exclamationmark.bubble")
                    }
                }
            }
        } else {
            content
        }
    }
}

/// A page made small, for the grid of pages: its top, cut to a print's
/// shape, so six sit on a screen.
struct BookThumb: View {
    let page: BookPage
    let number: Int
    let layout: BookLayout
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        let scale = width / layout.width
        // Its top edge is the screen's status bar: start under it.
        let lift = layout.safeTop * 0.6
        BookPageView(page: page, number: number, layout: layout, live: false)
            // Nothing on a small page is pressed; the whole of it is.
            .allowsHitTesting(false)
            .offset(y: -lift)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: width, height: height, alignment: .topLeading)
            .contentShape(Rectangle())
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(BookPaper.quiet.opacity(0.35), lineWidth: 0.5)
            }
            .overlay(alignment: .bottom) {
                Text("\(number)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(BookPaper.quiet)
                    .padding(6)
            }
    }
}

// MARK: - Photos on a page

/// The photos a writer put on a page (build 87), at its head, as
/// illustrations: placed, never gridded. Two are different sizes, the
/// smaller lower and over the larger's edge, each leaning about a degree,
/// with the design system's small radius and photo shadow. They belong to
/// the page: never in Today, never kept, never fading.
struct PagePrints: View {
    /// A page holds two (`physics.PHOTOS_PER_PAGE`); the server refuses a third.
    static let most = 2

    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var colorScheme
    let photos: [PagePhoto]
    let pageId: String
    /// Set on your own page, open: a print's menu takes it off.
    var remove: ((PagePhoto) -> Void)?

    var body: some View {
        GeometryReader { geo in
            let shown = Array(photos.prefix(Self.most))
            let frames = PagePlacement.frames(
                aspects: shown.map(\.aspect), in: geo.size, flip: PagePlacement.flips(pageId)
            )
            ZStack(alignment: .topLeading) {
                ForEach(Array(zip(shown, frames).enumerated()), id: \.element.0.id) { _, pair in
                    photoView(pair.0)
                        .frame(width: pair.1.width, height: pair.1.height)
                        .rotationEffect(.degrees(pair.0.turn))
                        // shadow-photo: 0 2px 5px, a warm brown at 18%.
                        .shadow(
                            color: Color(red: 80 / 255, green: 65 / 255, blue: 40 / 255)
                                .opacity(colorScheme == .dark ? 0 : 0.18),
                            radius: 2.5, y: 2
                        )
                        .modifier(PrintOff(photo: pair.0, remove: remove))
                        .offset(x: pair.1.minX, y: pair.1.minY)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
    }

    private func photoView(_ photo: PagePhoto) -> some View {
        Color.clear
            .overlay {
                SignedImage(url: state.api.absoluteURL(photo.url)) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    Rectangle().fill(BookPaper.quiet.opacity(0.15))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .accessibilityElement()
            .accessibilityLabel("Photo on this page")
            .accessibilityAddTraits(.isImage)
    }
}

/// A print's own menu on your page: it can come off.
private struct PrintOff: ViewModifier {
    let photo: PagePhoto
    let remove: ((PagePhoto) -> Void)?

    func body(content: Content) -> some View {
        if let remove {
            content
                .contextMenu {
                    Button(role: .destructive) { remove(photo) } label: {
                        Label("Take Off Page", systemImage: "minus.circle")
                    }
                }
                .accessibilityAction(named: "Take Off Page") { remove(photo) }
        } else {
            content
        }
    }
}
