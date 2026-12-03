import SwiftUI

/// The Journal at rest (board G1, build 100; it was the paper page, build
/// 99). Over the room, which is the circle's three newest photographs far
/// out of focus: the day in a glass pill at the top left, which opens the
/// month; the book, one slab of glass tinted by its own cover photograph,
/// its title in the hand and its name in caps at the foot (the visible twin
/// of the swipe across); a sliver of the next book's glass at the right; one
/// line in the hand under the book for what happened while you were away,
/// not there at all on a quiet day; and the plus, 64pt of glass.
///
/// Nothing here is paper but two things on the cover: the page block at the
/// fore edge, and the ribbon that shows the book is held at today.
struct GlassLanding: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    let size: CGSize
    let insets: EdgeInsets
    let shelf: [CoverJournal]
    let at: Int
    /// The one line of news; nil on a quiet day.
    let news: LandingRow?
    let openMonth: () -> Void
    let openBook: (CoverJournal) -> Void
    let turn: (Int) async -> Void
    let tapNews: (LandingRow) -> Void
    let write: () -> Void

    /// The slab under the finger, across.
    @State private var drag: CGFloat = 0
    /// Set while a book goes out and the next comes in.
    @State private var turning = false
    @State private var tints: [String: UIColor] = [:]

    private var dark: Bool { colorScheme == .dark }
    private var book: CoverJournal? { shelf.indices.contains(at) ? shelf[at] : nil }
    private var next: CoverJournal? {
        guard shelf.count > 1 else { return nil }
        return shelf[(at + 1) % shelf.count]
    }

    // MARK: Geometry

    private static let slabRatio: CGFloat = 262 / 352
    private static let plus: CGFloat = 64

    private struct Plan {
        var slab: CGSize
        var origin: CGPoint
        var newsTop: CGFloat
    }

    /// Board G1 on a 402pt phone: the slab 262 by 352 at (62, 206), the
    /// news under it. On anything shorter it shrinks to fit, keeping its
    /// shape; on the Duo's wide inner display it sits left of centre.
    private var plan: Plan {
        let top = insets.top + 84
        // The stage already stops at the dock (its room is a safe inset).
        let foot = Self.plus + 24
        let newsRoom: CGFloat = 70
        let room = max(160, size.height - top - foot - newsRoom)
        let height = min(352, room)
        let width = height * Self.slabRatio
        let usable = size.width - insets.leading - insets.trailing
        let x = insets.leading + max(20, (usable - width) / 2 - 8)
        let slack = max(0, room - height)
        let y = top + min(slack * 0.35, 40)
        return Plan(slab: CGSize(width: width, height: height), origin: CGPoint(x: x, y: y), newsTop: y + height + 22)
    }

    var body: some View {
        let plan = plan
        ZStack(alignment: .topLeading) {
            Color.clear
            dayPill
                .padding(.top, insets.top + 8)
                .padding(.leading, insets.leading + 20)
            if let next {
                sliver(next, plan: plan)
            }
            if let book {
                slab(book, plan: plan)
                    .offset(x: drag)
                    .position(x: plan.origin.x + plan.slab.width / 2, y: plan.origin.y + plan.slab.height / 2)
                    .frame(width: size.width, height: size.height, alignment: .topLeading)
                    .gesture(swipe)
            }
            if let news {
                newsLine(news, plan: plan)
                    .frame(width: min(size.width - insets.leading - insets.trailing - 40, 420), alignment: .leading)
                    .padding(.leading, plan.origin.x + 4)
                    .padding(.top, plan.newsTop)
                    .transition(.opacity)
            }
            plusButton
                .frame(width: size.width, height: size.height, alignment: .bottomTrailing)
                .padding(.trailing, insets.trailing + 22)
                .padding(.bottom, 18)
                .frame(width: size.width, height: size.height, alignment: .bottomTrailing)
        }
        .frame(width: size.width, height: size.height)
        .task(id: shelf.map { $0.cover?.path ?? $0.id }) { await loadTints() }
    }

    // MARK: The day

    private var dayPill: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let now = context.date
            Button(action: openMonth) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(DayInWords.weekday(now))
                        .font(.custom("Noteworthy-Light", size: 22, relativeTo: .title3))
                        .foregroundStyle(Tokens.ink.color(dark: dark))
                    Text(DayInWords.date(now).uppercased())
                        .font(.system(size: 9, weight: .semibold))
                        .tracking(2)
                        .foregroundStyle(Tokens.inkStrongSmall.color(dark: dark))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
                .frame(minHeight: 44)
                .glass(in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(DayInWords.weekday(now)), \(DayInWords.date(now))")
            .accessibilityHint(MonthGrid.showMonthHint)
            .accessibilityAddTraits(.isHeader)
        }
    }

    // MARK: The book

    private func tint(_ journal: CoverJournal) -> Color? {
        guard let url = journal.cover, let ui = tints[url.path] ?? CoverTint.kept(url) else { return nil }
        return Color(ui).opacity(dark ? 0.20 : 0.14)
    }

    private static let slabShape = UnevenRoundedRectangle(
        topLeadingRadius: 5, bottomLeadingRadius: 5,
        bottomTrailingRadius: 20, topTrailingRadius: 20, style: .continuous
    )

    private func slab(_ journal: CoverJournal, plan: Plan) -> some View {
        let w = plan.slab.width, h = plan.slab.height
        return ZStack(alignment: .topLeading) {
            pageBlock(height: h)
                .offset(x: w - 14)
            Button { openBook(journal) } label: {
                ZStack(alignment: .topLeading) {
                    Self.slabShape.fill(tint(journal) ?? .clear)
                    Text(journal.title)
                        .font(Font(BookHand.font(min(28, w * 0.11), bold: true)))
                        .foregroundStyle(Tokens.ink.color(dark: dark))
                        .lineLimit(3)
                        .minimumScaleFactor(0.7)
                        .padding(.top, 24)
                        .padding(.leading, 22)
                        .padding(.trailing, 40)
                }
                .frame(width: w, height: h)
                .glass(in: Self.slabShape)
                .contentShape(Self.slabShape)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(journal.title)
            .accessibilityHint(RestWords.openBook)
            .accessibilityActions {
                if shelf.count > 1 {
                    Button(RestWords.nextBook) { step(1) }
                    Button(RestWords.previousBook) { step(-1) }
                }
            }
            ribbon
                .offset(x: w - 46, y: -2)
            nameButton(journal)
                .frame(width: w, height: h, alignment: .bottomLeading)
        }
        .frame(width: w, height: h, alignment: .topLeading)
    }

    /// The book's name at its foot, in caps: the swipe's twin.
    private func nameButton(_ journal: CoverJournal) -> some View {
        Button { step(1) } label: {
            Text(journal.name.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(2.4)
                .foregroundStyle(Tokens.inkStrongSmall.color(dark: dark))
                .lineLimit(1)
                .padding(.horizontal, 22)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.bottom, 8)
        .disabled(shelf.count < 2)
        .accessibilityLabel(shelf.count > 1 ? RestWords.nextBook : journal.name)
        .accessibilityValue(shelf.count > 1 ? journal.name : "")
    }

    /// The page block at the fore edge: the leaves seen edge on.
    private func pageBlock(height: CGFloat) -> some View {
        let shade = Tokens.pageBlockShade.color(dark: dark)
        return ZStack(alignment: .leading) {
            UnevenRoundedRectangle(
                topLeadingRadius: 0, bottomLeadingRadius: 0,
                bottomTrailingRadius: 6, topTrailingRadius: 6, style: .continuous
            )
            .fill(Tokens.sheetWhite.color(dark: dark))
            HStack(spacing: 1.5) {
                ForEach(0..<3, id: \.self) { _ in shade.frame(width: 0.5) }
            }
            .padding(.leading, 15)
            .padding(.vertical, 5)
        }
        .frame(width: 20, height: height - 10)
        .offset(y: 5)
        .cast(Tokens.shadowGlass, when: !dark)
        .accessibilityHidden(true)
    }

    /// The ribbon: the book is held at today.
    private var ribbon: some View {
        VStack(spacing: 0) {
            Tokens.ribbon.color(dark: dark)
                .frame(width: 12, height: 38)
            Triangle()
                .fill(Tokens.ribbon.color(dark: dark))
                .frame(width: 12, height: 6)
                .overlay(Triangle().stroke(Tokens.ribbonFoot.color(dark: dark), lineWidth: 0.5))
        }
        .accessibilityHidden(true)
    }

    /// A sliver of the next book's glass, 10pt at the right edge.
    private func sliver(_ journal: CoverJournal, plan: Plan) -> some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: 16, bottomLeadingRadius: 16,
            bottomTrailingRadius: 0, topTrailingRadius: 0, style: .continuous
        )
        return ZStack {
            shape.fill(tint(journal) ?? .clear)
        }
        .frame(width: 40, height: plan.slab.height * 0.94)
        .glass(in: shape)
        // Only 10pt of it, wherever the safe edge is: on the Duo's cover
        // the status column takes the right, and more showed past it.
        .frame(width: 10, alignment: .leading)
        .clipped()
        // Clear of the dock where it stands on the right (the Duo's inner
        // display), so the sliver doesn't read as part of it.
        .position(
            x: size.width - insets.trailing - 5 - (DockPlacement.upright(size) ? Dock.inset + 4 : 0),
            y: plan.origin.y + plan.slab.height / 2
        )
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    // MARK: Turning

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard !turning, shelf.count > 1 else { return }
                let t = value.translation
                guard abs(t.width) > abs(t.height) else { return }
                drag = t.width
            }
            .onEnded { value in
                guard !turning, shelf.count > 1 else { return }
                let dx = value.predictedEndTranslation.width
                if abs(value.translation.width) > abs(value.translation.height), abs(dx) > 90 {
                    step(dx < 0 ? 1 : -1)
                } else {
                    withAnimation(GlassMotion.spring(reduceMotion)) { drag = 0 }
                }
            }
    }

    /// Out one side, the next book in from the other.
    private func step(_ by: Int) {
        guard !turning, shelf.count > 1 else { return }
        turning = true
        let away = size.width * (by > 0 ? -1 : 1)
        Task { @MainActor in
            if reduceMotion {
                withAnimation(.easeInOut(duration: 0.15)) { drag = 0 }
                await turn(by)
            } else {
                withAnimation(.easeIn(duration: 0.18)) { drag = away }
                try? await Task.sleep(for: .milliseconds(180))
                await turn(by)
                var instant = Transaction()
                instant.disablesAnimations = true
                withTransaction(instant) { drag = -away * 0.6 }
                withAnimation(GlassMotion.spring(false)) { drag = 0 }
            }
            turning = false
        }
    }

    // MARK: News

    private func newsLine(_ row: LandingRow, plan: Plan) -> some View {
        Button { tapNews(row) } label: {
            HStack(alignment: .center, spacing: 10) {
                if !row.faces.isEmpty {
                    FaceCluster(
                        faces: row.faces.prefix(2).map { ($0.id ?? $0.displayName, $0.avatarUrl, $0.displayName) },
                        size: 26
                    )
                }
                Text(String(row.text.characters))
                    .font(.custom("Noteworthy-Light", size: 22, relativeTo: .body))
                    .foregroundStyle(Tokens.ink.color(dark: dark))
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.spoken)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: The plus

    private var plusButton: some View {
        Button(action: write) {
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .regular))
                .foregroundStyle(Tokens.ink.color(dark: dark))
                .frame(width: Self.plus, height: Self.plus)
                .glass(in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(RestWords.write)
        .accessibilityHint(RestWords.writeHint)
    }

    // MARK: Tints

    private func loadTints() async {
        for journal in shelf {
            guard let url = journal.cover, tints[url.path] == nil else { continue }
            if let color = await CoverTint.tint(url, state: state) {
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.3)) { tints[url.path] = color }
            }
        }
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.7))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
