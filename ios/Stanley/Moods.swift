import SwiftUI

// The mark on a day (build 52; the answer sheet since build 65; since
// build 90 in each book's month, `MonthCalendar.swift`). After a photo
// goes up, five small empty circles under the journal's question; a tap
// fills one. In your own book's calendar, a tap on today opens today's
// row of the answer sheet under the grid: five bubbles with no labels and
// no numbers, faint registration squares in three corners as a real form
// has. Only today's row takes a mark (`MarkSheet`: the phone's own day); a
// day gone by is never filled in, and the days to come are faint. Each
// day's square in the calendar is shaded by its mark. Nothing is counted,
// joined, averaged or said about it. Yours alone, it never fades, and
// it's kept in one place, `day_moods`. (Build 72's standalone answer
// sheet, `MarkSheetScreen`, is gone: the calendar replaced it.)

/// The five dots under today's photo. The one filled is a little larger,
/// in the accent; a tap on it again empties it.
struct MoodDots: View {
    @AppStorage("stanley.atmosphere") private var raw = "auto"
    let score: Int?
    let set: (Int?) -> Void
    /// Shown at once, before the server has it.
    @State private var picked: Int??

    private var shown: Int? { picked ?? score }

    var body: some View {
        let accent = Atmosphere.resolve(raw).palette.accent
        HStack(spacing: 0) {
            ForEach(1...5, id: \.self) { at in
                Button {
                    let next = shown == at ? nil : at
                    picked = .some(next)
                    if next != nil { Haptics.moodMarked() }
                    set(next)
                } label: {
                    MoodDot(filled: shown == at, accent: accent, empty: Color.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(MarkSheet.spokenBubble(.now, at))
                .accessibilityAddTraits(shown == at ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("A mark on your day. Only you see it.")
        .onChange(of: score) { _, _ in picked = nil }
    }

}

/// One circle of five: filled, 14pt in the accent; empty, 12pt and faint.
struct MoodDot: View {
    let filled: Bool
    let accent: Color
    let empty: Color
    var filledSize: CGFloat = 14
    var emptySize: CGFloat = 12
    /// How strong an empty circle is: a little more under a fresh photo,
    /// where it's asking to be tapped; very faint on the month's sheet.
    var faint: Double = 0.35

    var body: some View {
        ZStack {
            if filled {
                Circle().fill(accent).frame(width: filledSize, height: filledSize)
            } else {
                Circle().strokeBorder(empty.opacity(faint), lineWidth: 0.75).frame(width: emptySize, height: emptySize)
            }
        }
        .frame(width: filledSize, height: filledSize)
    }
}

/// The card at the end of the covers (build 72): your days, which belong to
/// no journal. Visibly not a book: plain paper with the form's registration
/// squares, no glass, no title page, no volume line. The month's name in the
/// hand, its year small, and the month as a small calendar of squares, one
/// a day, each in as much ink as its mark; today ringed; the days to come
/// barely there. A tap opens the sheet.
struct DaysCard: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var colorScheme
    let size: CGSize
    let open: () -> Void

    var body: some View {
        let scale = size.width / 290
        let ink = Ink.black.color
        let now = Date.now
        let rows = MarkSheet.rows(month: now, marks: state.moods, now: now)
        let corner = 30 * scale
        let inset = 26 * scale
        Button(action: open) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(BookPaper.page)
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(ink.opacity(0.12), lineWidth: 0.5)
                VStack(alignment: .leading, spacing: 0) {
                    Text(now.formatted(.dateTime.month(.wide)))
                        .font(.custom(BookHand.font(44, bold: true).fontName, fixedSize: 40 * scale))
                        .foregroundStyle(ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(now.formatted(.dateTime.year()))
                        .font(.system(size: 9 * scale, weight: .semibold))
                        .tracking(2.6 * scale)
                        .foregroundStyle(BookPaper.quiet)
                        .padding(.top, 2 * scale)
                    Spacer(minLength: 12 * scale)
                    MonthSquares(rows: rows, ink: ink, width: size.width - 2 * inset)
                    Spacer(minLength: 12 * scale)
                }
                .padding(.horizontal, inset)
                .padding(.top, inset + 10 * scale)
                .padding(.bottom, inset)
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                // The form's three registration squares.
                ForEach(Array(corners(scale: scale).enumerated()), id: \.offset) { _, point in
                    Rectangle()
                        .fill(ink.opacity(0.2))
                        .frame(width: 6 * scale, height: 6 * scale)
                        .offset(x: point.x, y: point.y)
                }
            }
            .frame(width: size.width, height: size.height)
            .compositingGroup()
            .shadow(color: CoverTone.shadow(colorScheme), radius: 18 * scale, x: 8 * scale, y: 12 * scale)
            .contentShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        }
        .buttonStyle(PressedCard())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(MarkSheet.daysName), \(now.formatted(.dateTime.month(.wide).year())). \(MarkSheet.daysLine).")
        .accessibilityHint(MarkSheet.daysHint)
        .accessibilityAddTraits(.isButton)
    }

    private func corners(scale: CGFloat) -> [CGPoint] {
        let side = 6 * scale
        let edge = 16 * scale
        return [
            CGPoint(x: edge, y: edge),
            CGPoint(x: size.width - edge - side, y: edge),
            CGPoint(x: edge, y: size.height - edge - side),
        ]
    }
}

/// The month as a calendar of small squares, a week to a line from the
/// calendar's own first weekday, with no numbers and no weekday letters.
private struct MonthSquares: View {
    let rows: [MarkSheet.Row]
    let ink: Color
    let width: CGFloat

    var body: some View {
        let calendar = Calendar.current
        let lead = rows.first.map { (calendar.component(.weekday, from: $0.date) - calendar.firstWeekday + 7) % 7 } ?? 0
        let cells: [MarkSheet.Row?] = Array(repeating: nil, count: lead) + rows.map { Optional($0) }
        let gap = (width * 0.035).rounded()
        let side = min(28, ((width - 6 * gap) / 7).rounded(.down))
        let columns = Array(repeating: GridItem(.fixed(side), spacing: gap), count: 7)
        LazyVGrid(columns: columns, alignment: .leading, spacing: gap) {
            ForEach(cells.indices, id: \.self) { index in
                if let row = cells[index] {
                    cell(row, side: side)
                } else {
                    Color.clear.frame(width: side, height: side)
                }
            }
        }
        .frame(width: 7 * side + 6 * gap, alignment: .leading)
    }

    private func cell(_ row: MarkSheet.Row, side: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: side * 0.14, style: .continuous)
        return shape
            .fill(ink.opacity(MarkSheet.shade(row.level)))
            .overlay {
                shape.strokeBorder(
                    ink.opacity(row.when == .today ? 0.7 : row.when == .future ? 0.08 : 0.22),
                    lineWidth: row.when == .today ? 1.2 : 0.5
                )
            }
            .frame(width: side, height: side)
    }
}

/// A card that gives a little under the thumb, as the covers do.
private struct PressedCard: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// One bubble on the sheet: a ring, and filled in pencil once marked, a
/// little inside the ring as a pencilled answer is. The same ink for all
/// five: which bubble it is says the mark.
struct Bubble: View {
    let filled: Bool
    let size: CGFloat
    let ink: Color
    /// How strong the empty ring is: stronger on today's row.
    var strength: Double = 0.3

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(ink.opacity(filled ? 0.5 : strength), lineWidth: 0.8)
            if filled {
                Circle()
                    .fill(ink.opacity(0.82))
                    .padding(size * 0.14)
            }
        }
        .frame(width: size, height: size)
    }
}

/// The last few days on your journal's cover (build 65): five bubbles,
/// oldest first and today last, each in as much ink as that day's mark,
/// or an empty ring. Read from the one store of marks, nothing else.
struct LastFiveDays: View {
    let levels: [Int?]
    let ink: Color
    var size: CGFloat = 11

    var body: some View {
        HStack(spacing: size * 0.55) {
            ForEach(levels.indices, id: \.self) { at in
                ZStack {
                    Circle().strokeBorder(ink.opacity(0.45), lineWidth: 0.8)
                    if let level = levels[at] {
                        Circle().fill(ink.opacity(MarkSheet.shade(level)))
                    }
                }
                .frame(width: size, height: size)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(MarkSheet.lastFewName)
        .accessibilityHint(MarkSheet.lastFewHint)
    }
}
