import SwiftUI

// The Journal's landing (build 88, from the brief of 2026-11-29, "Make the
// Journal tab open on today's page"; board L2). Since build 99 the landing
// itself is `JournalRest`, one page and three gestures; what's here is
// what's been written since you last looked, the rows of the sheet that
// comes up from under the page (board R2), and what's been seen.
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
