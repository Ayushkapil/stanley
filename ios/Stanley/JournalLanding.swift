import SwiftUI

// The Journal's landing (build 88, from the brief of 2026-11-29, "Make the
// Journal tab open on today's page"; board L2). The tab opens on today's
// page in the book chosen, not the covers: over it the date and the
// weekday; under it a row of the books, yours and then one for each
// circle; under that, what's been written since you last looked. The
// covers are still there, a tap on the book's name or a long press on its
// card away (`BookView`).
//
// Nothing here counts anything. Who wrote is said as faces and at most two
// names ("Ruby and Sam wrote in Third Floor"; build 89 took out "…and
// others", a worded count): the faces carry the rest. A letter is "a
// letter", the question open or not. The unread dot is a presence. A
// quiet circle (Quiet This Circle) has neither dot nor row.

/// One row of the strip.
struct LandingRow: Identifiable, Hashable {
    enum Kind: Hashable {
        /// Someone wrote in a circle's book: opens it at the first new page.
        case wrote(circleId: String, firstPage: String?)
        /// A letter to you whose day has come.
        case letter(String)
        /// Today's question in the circle on screen, still to answer.
        case question
    }

    let kind: Kind
    var faces: [UserBrief] = []
    /// What's said: in the circle's name, bold.
    let text: AttributedString
    /// What VoiceOver says.
    let spoken: String

    var id: String {
        switch kind {
        case .wrote(let circle, _): "w-\(circle)"
        case .letter(let id): "l-\(id)"
        case .question: "q"
        }
    }
}

// MARK: - The head

/// The day over the page: the date in small tracked capitals, the weekday
/// large in the hand; and at the right, the book's name, which opens the
/// covers. Since build 90 the date opens this book's month as a calendar.
struct LandingHeader: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The date and the book's name: Caption 1, 12 at the default size and
    /// growing with it as far as 24 (build 93; they were 11, fixed).
    @ScaledMetric(relativeTo: .caption) private var scaled: CGFloat = 12
    let bookName: String
    let showCovers: () -> Void
    var showMonth: () -> Void = {}

    private var label: CGFloat { min(scaled, 24) }

    var body: some View {
        // At the accessibility sizes the day has the width to itself, and
        // the book's name goes under it.
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                day
                book
            }
        } else {
            HStack(alignment: .bottom, spacing: 12) {
                day
                Spacer(minLength: 8)
                book
            }
        }
    }

    private var day: some View {
        Button(action: showMonth) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: label * 0.45) {
                    Text(Date.now.formatted(.dateTime.month(.wide).day()).uppercased())
                        .font(.system(size: label, weight: .semibold))
                        .tracking(label * 0.2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.9)
                    Image(systemName: "calendar")
                        .font(.system(size: label * 0.9, weight: .semibold))
                }
                .foregroundStyle(TextTone.label)
                Text(Date.now.formatted(.dateTime.weekday(.wide)))
                    .font(.hand(32, relativeTo: .largeTitle))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityValue(MonthGrid.showMonth)
        .accessibilityHint(MonthGrid.showMonthHint)
        .accessibilityAddTraits([.isHeader, .isButton])
    }

    private var book: some View {
        Button(action: showCovers) {
            HStack(spacing: label * 0.45) {
                Text(bookName.uppercased())
                    .font(.system(size: label, weight: .semibold))
                    .tracking(label * 0.14)
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
                Image(systemName: "chevron.down")
                    .font(.system(size: label * 0.8, weight: .bold))
            }
            .foregroundStyle(TextTone.label)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(bookName)
        .accessibilityHint("Shows the covers of your journals")
    }

    /// How tall the day is at the default size and the larger ones short of
    /// the accessibility sizes, where the landing fits one screen: 56 at
    /// the default, growing as Large Title does, as the weekday does.
    static func height() -> CGFloat {
        (56 * UIFontMetrics(forTextStyle: .largeTitle).scaledValue(for: 34) / 34).rounded()
    }
}

// MARK: - The books

/// The row of books under the page: yours first, then one for each circle.
/// The one shown is ringed, never bigger.
struct LandingBooks: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let journals: [CoverJournal]
    let selected: String
    let unread: Set<String>
    let width: CGFloat
    let select: (CoverJournal) -> Void
    let showCovers: (CoverJournal) -> Void

    /// A card's height: 62 at the default size, growing with its name
    /// (Headline) to 124, room for a name of two lines at the
    /// accessibility sizes (build 93; it was 62 at every size).
    static func height() -> CGFloat {
        min(124, UIFontMetrics(forTextStyle: .headline).scaledValue(for: 62)).rounded()
    }
    private static let spacing: CGFloat = 10
    private static let least: CGFloat = 104

    var body: some View {
        let count = CGFloat(max(journals.count, 1))
        let each = max(Self.least, (width - Self.spacing * (count - 1)) / count)
        let fits = each * count + Self.spacing * (count - 1) <= width + 0.5
        let row = HStack(spacing: Self.spacing) {
            ForEach(journals) { journal in
                LandingBookCard(
                    journal: journal,
                    selected: journal.id == selected,
                    unread: unread.contains(journal.id),
                    select: { select(journal) },
                    showCovers: { showCovers(journal) }
                )
                .frame(width: each)
            }
        }
        // The glass under the book shown reaches just past its card: room for it all round.
        .padding(4)
        Group {
            if fits {
                row
            } else {
                ScrollView(.horizontal, showsIndicators: false) { row }
                    .scrollClipDisabled()
            }
        }
        .frame(width: width + 8, height: Self.height() + 8)
        .padding(-4)
    }
}

private struct LandingBookCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("stanley.atmosphere") private var raw = "auto"
    let journal: CoverJournal
    let selected: Bool
    let unread: Bool
    let select: () -> Void
    let showCovers: () -> Void

    private static let unreadInk = Color(TextTone.rgb(0xC9553F))

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        ZStack(alignment: .bottomLeading) {
            field
            if journal.cover != nil {
                LinearGradient(colors: [.clear, CoverTone.scrimFoot], startPoint: .top, endPoint: .bottom)
            }
            // As far as AX2, where it may take two lines; the card has
            // grown to hold them (`LandingBooks.height`).
            Text(journal.name)
                .font(.hand(18, relativeTo: .headline))
                .foregroundStyle(nameInk == .light ? TextTone.onPhoto : CoverTone.fieldInk)
                .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 10)
                .padding(.bottom, 7)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        }
        .frame(height: LandingBooks.height())
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(colorScheme == .dark ? 0.12 : 0.3), lineWidth: 0.5))
        .overlay(alignment: .topTrailing) {
            if unread {
                Circle()
                    .fill(Self.unreadInk)
                    .frame(width: 7, height: 7)
                    .padding(2)
                    .background(Circle().fill(Atmosphere.resolve(raw).palette.floor))
                    .padding(7)
            }
        }
        .shadow(color: CoverTone.shadow(colorScheme).opacity(0.5), radius: 6, y: 3)
        // The book shown: it sits on a pane of glass a little bigger than
        // the card, as the tab shown sits in the tab bar's. After the
        // shadow, since glass casts none.
        .background {
            Color.clear
                .glass(in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(-4)
                .opacity(selected ? 1 : 0)
        }
        .contentShape(shape)
        .onTapGesture(perform: select)
        .onLongPressGesture(minimumDuration: 0.45) {
            Haptics.refreshed()
            showCovers()
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: selected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(unread ? "\(journal.name), something new" : journal.name)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, select)
        .accessibilityAction(named: "Show Covers", showCovers)
    }

    /// The name's ink, as its cover's: off-white over a photo or a dark
    /// field, near-black on a light one (`CoverField.ink`).
    private var nameInk: CoverField.Ink {
        journal.cover == nil
            ? CoverField.ink(for: journal.id, dark: colorScheme == .dark, swatch: journal.swatch)
            : .light
    }

    @ViewBuilder
    private var field: some View {
        let ground = CoverTone.ground(colorScheme, swatch: journal.swatch)
        let warmth = journal.swatch.map { CoverTone.ground(.light, swatch: $0) } ?? CoverTone.warmth(journal.id)
        let glow = LinearGradient(
            colors: [ground, warmth.opacity(0.85)], startPoint: .topLeading, endPoint: .bottomTrailing
        )
        if let cover = journal.cover {
            // Laid over a flexible clear field, so the card keeps its own
            // size: a filled photo in a plain frame took the photo's height,
            // the stack grew with it, and the name at its foot was clipped
            // away with the overflow (build 88 to 90: photo books unnamed).
            Color.clear
                .overlay {
                    SignedImage(url: cover) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        glow
                    }
                }
                .clipped()
        } else {
            glow
        }
    }
}

// MARK: - While you were away

/// What's come since you last looked, a row each: who wrote where, a letter
/// ready, today's question. Each row goes straight to it.
struct LandingStrip: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The glyphs and faces at the start of a row, and the chevron at its
    /// end, grow with the words, within bounds (build 93; they were fixed).
    @ScaledMetric(relativeTo: .body) private var glyph: CGFloat = 16
    @ScaledMetric(relativeTo: .body) private var face: CGFloat = 24
    @ScaledMetric(relativeTo: .caption) private var chevron: CGFloat = 12
    let rows: [LandingRow]
    let tap: (LandingRow) -> Void

    /// A row's height: 48 at the default size, growing as Body does, to 72.
    /// At the accessibility sizes it's the least a row is: the words wrap,
    /// whole, and the landing scrolls (build 93: Body, a list row's; it was
    /// Subheadline on one line, shrinking to fit).
    static func rowHeight() -> CGFloat {
        min(72, UIFontMetrics(forTextStyle: .body).scaledValue(for: 48)).rounded()
    }

    private var lead: CGFloat { 32 * min(face, 40) / 24 }

    var body: some View {
        let wraps = typeSize.isAccessibilitySize
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 {
                    Rectangle()
                        .fill(Color.primary.opacity(0.1))
                        .frame(height: 0.5)
                        .padding(.leading, 14 + lead + 8)
                }
                Button { tap(row) } label: {
                    HStack(spacing: 10) {
                        leading(row)
                            .frame(minWidth: lead, alignment: .leading)
                        Text(row.text)
                            .font(.body)
                            .foregroundStyle(.primary)
                            .lineLimit(wraps ? nil : 1)
                            .minimumScaleFactor(wraps ? 1 : 0.75)
                            .fixedSize(horizontal: false, vertical: wraps)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.system(size: min(chevron, 20), weight: .semibold))
                            .foregroundStyle(TextTone.secondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, wraps ? 10 : 0)
                    .frame(minHeight: Self.rowHeight(), maxHeight: wraps ? nil : Self.rowHeight())
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(row.spoken)
            }
        }
        .glass(in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    @ViewBuilder
    private func leading(_ row: LandingRow) -> some View {
        switch row.kind {
        case .wrote:
            FaceCluster(
                // The faces carry who wrote; the words name two at most.
                faces: row.faces.prefix(4).enumerated().map { index, face in
                    (id: face.id ?? "\(index)", url: face.avatarUrl, name: face.displayName)
                },
                size: min(face, 40)
            )
            .accessibilityHidden(true)
        case .letter:
            Image(systemName: "envelope")
                .font(.system(size: min(glyph, 30), weight: .regular))
                .foregroundStyle(TextTone.label)
                .accessibilityHidden(true)
        case .question:
            Image(systemName: "questionmark.bubble")
                .font(.system(size: min(glyph, 30), weight: .regular))
                .foregroundStyle(TextTone.label)
                .accessibilityHidden(true)
        }
    }
}
