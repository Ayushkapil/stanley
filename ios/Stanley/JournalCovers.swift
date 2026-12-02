import SwiftUI

// The cover detail (build 99, board 2 of the canvas). Until build 99 the
// Journal tab could step back to a deck of covers, one card to a journal,
// paged sideways (builds 54 to 98). The deck is gone: the landing became
// one page and three gestures, and a second way across the books, a deck
// beside the sideways swipe, was a second screen saying the same thing.
// What the deck's opened cover held is kept, reached from one place: the
// book's name at the foot of its month (`MonthOnPage`). Here: the cover
// large, Last written, This week (your own), Open, and the edit menu
// (Change Photo, Rename, Cover Colour, Use Automatic Photo). At the top,
// the way back to the month, and the book's name as a menu of the books:
// the twin of the swipe across.
//
// The cover photo is the reader's own newest keep in their own book, or a
// photo they chose; a circle's is its newest photo still in the light
// (`sharing.cover`). Nothing reads or ranks keeps (a product decision,
// 2026-11-14, kept in builds 56, 76 and 81). With no photo at all: the
// palette's warm field, a gradient, never a flat gray.

/// One journal on the table.
struct CoverJournal: Identifiable, Hashable {
    /// "mine", or the circle's id.
    let id: String
    let circleId: String?
    /// Small, at the slab's head: whose it is or where it's kept.
    let place: String
    /// In the hand, under that.
    let title: String
    /// Under the cards.
    let name: String
    let subtitle: String
    let cover: URL?
    /// The first real entry; nil while the journal is empty, and then no
    /// dates are shown at all.
    let since: Date?
    /// A circle's journal whose notices you've muted (build 57); nil for
    /// your own, or a server that has no such thing.
    var muted: Bool? = nil
    /// Not a journal: the card at the end of the deck for your days, which
    /// opens the month's answer sheet (build 72).
    var days = false
    /// The warm field chosen for it when it has no photo (build 76); nil is
    /// the caramel every journal starts on.
    var swatch: CoverField.Swatch? = nil
    /// Whoever's looking can rename it (build 76): your own always; a
    /// circle's only by its organizer, since its name is the circle's.
    var canRename = false
    /// The newest day written in it that you can read: "Last written".
    var lastDay: Date? = nil
    /// Your own journal's cover is a photo you chose (build 76).
    var chosen = false

    /// The one card for your days.
    static let daysID = "days"
}

/// The cover detail: one journal's cover, grown, and what's under it.
struct CoverDetail: View {
    @Environment(AppState.self) private var state
    @AppStorage("stanley.coverColours") private var coloursRaw = ""
    @AppStorage("stanley.atmosphere") private var raw = "auto"
    let journalId: String
    let room: CGSize
    /// The safe area its content keeps inside; the room behind runs on
    /// under all of it.
    let insets: EdgeInsets
    /// Another book from the menu at the top.
    let switchTo: (CoverJournal) -> Void
    /// Open: the book, at today's page.
    let open: (CoverJournal) -> Void
    /// Back to the month it was opened from.
    let close: () -> Void
    @Namespace private var cards
    @State private var renaming = false
    @State private var renamingCircle: CoverJournal?
    @State private var name = ""

    private var palette: Atmosphere.Palette { Atmosphere.resolve(raw).palette }

    /// The height of the row at the top.
    static let top: CGFloat = 56

    var body: some View {
        let journals = JournalShelf.books(state, coloursRaw: coloursRaw)
        let journal = journals.first { $0.id == journalId } ?? journals[0]
        let at = journals.firstIndex(of: journal) ?? 0
        ZStack(alignment: .topLeading) {
            CoverBackdrop(
                journals: journals, progress: CGFloat(at),
                size: CGSize(width: room.width, height: room.height + 160)
            )
            OpenedCover(
                journal: journal,
                namespace: cards,
                hero: false,
                slot: nil,
                room: room,
                insets: EdgeInsets(
                    top: insets.top + Self.top, leading: insets.leading,
                    bottom: insets.bottom, trailing: insets.trailing
                ),
                open: { open(journal) },
                close: close,
                rename: { beginRename(journal) },
                setSwatch: { setSwatch($0, for: journal.id) },
                openDays: close
            )
            .id(journal.id)
            bar(journals, journal)
                .padding(.top, insets.top + 6)
                .padding(.leading, insets.leading + 16)
                .padding(.trailing, insets.trailing + 16)
                .frame(width: room.width, alignment: .top)
        }
        .frame(width: room.width, height: room.height, alignment: .topLeading)
        // Over the month: VoiceOver stays here, and the escape goes back.
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close() }
        .onAppear { Turning.coversShowing(true) }
        .onDisappear { Turning.coversShowing(false) }
        // A name is trimmed, kept short enough for the cover, and never
        // blank (build 76): Save waits for something to save.
        .alert("Name your journal", isPresented: $renaming) {
            TextField(JournalName.fallback, text: $name)
            Button("Save") {
                Task { await state.renameJournal(trimmed(name)) }
            }
            .disabled(trimmed(name).isEmpty)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It's on the cover, and at the head of each month.")
        }
        .alert("Rename the circle", isPresented: present($renamingCircle), presenting: renamingCircle) { journal in
            TextField(journal.title, text: $name)
            Button("Save") {
                guard let id = journal.circleId else { return }
                let wanted = trimmed(name)
                Task { _ = await state.renameCircle(id: id, to: wanted) }
            }
            .disabled(trimmed(name).isEmpty)
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Its journal takes the circle's name. Everyone in the circle sees the new one.")
        }
    }

    /// Back to the month at the left; the book's name in the middle, a
    /// menu of the books (and, for a circle's, Quiet This Circle).
    private func bar(_ journals: [CoverJournal], _ journal: CoverJournal) -> some View {
        ZStack {
            HStack {
                Button(action: close) {
                    GlassCircle(size: 44) {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(TextTone.primary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(CoverDetailWords.back)
                Spacer()
            }
            Menu {
                Picker(CoverDetailWords.books, selection: Binding(
                    get: { journal.id },
                    set: { id in if let next = journals.first(where: { $0.id == id }) { switchTo(next) } }
                )) {
                    ForEach(journals) { book in
                        Text(book.name).tag(book.id)
                    }
                }
                if let circleId = journal.circleId, let muted = journal.muted {
                    Divider()
                    Button {
                        Task { await state.setJournalMuted(circleId, !muted) }
                    } label: {
                        muted
                            ? Label("Stop Quieting This Circle", systemImage: "bell")
                            : Label("Quiet This Circle", systemImage: "bell.slash")
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(journal.name)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if journals.count > 1 {
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                    }
                }
                .foregroundStyle(TextTone.primary)
                .padding(.horizontal, 16)
                .frame(height: 44)
                .glass(in: Capsule())
                .contentShape(Capsule())
            }
            .accessibilityLabel(journal.name)
            .accessibilityHint(journals.count > 1 ? CoverDetailWords.booksHint : "")
            .padding(.horizontal, 60)
        }
        .frame(height: 44)
    }

    // MARK: cover colours (build 76)

    private var colourKey: String { state.myId ?? "signed-out" }

    private var colours: [String: [String: String]] {
        (try? JSONDecoder().decode([String: [String: String]].self, from: Data(coloursRaw.utf8))) ?? [:]
    }

    private func setSwatch(_ swatch: CoverField.Swatch, for journal: String) {
        var all = colours
        all[colourKey, default: [:]][journal] = swatch.rawValue
        if let data = try? JSONEncoder().encode(all) { coloursRaw = String(decoding: data, as: UTF8.self) }
    }

    // MARK: renaming

    private func present<Item>(_ item: Binding<Item?>) -> Binding<Bool> {
        Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
    }

    private func trimmed(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(JournalName.limit))
    }

    private func beginRename(_ journal: CoverJournal) {
        if journal.circleId == nil {
            name = state.journalTitle ?? ""
            renaming = true
        } else if journal.canRename {
            name = journal.title
            renamingCircle = journal
        }
    }
}

/// The card's outline: corners of 30 (scaled with the card).
func cardShape(_ scale: CGFloat) -> RoundedRectangle {
    RoundedRectangle(cornerRadius: 30 * scale, style: .continuous)
}

/// One journal's card: its photo (or the warm field), the slab of glass
/// over it, and what's written on the slab. It fills whatever frame it's
/// given and lays itself out for it, so it can grow from the deck into the
/// opened cover (build 76) as one card changing shape, never a cross-fade.
struct CoverCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let journal: CoverJournal
    let open: () -> Void
    let rename: (() -> Void)?
    var hint = "Shows its cover"

    /// The words' ink (build 69): on a photo always the off-white; on the
    /// warm field, whichever the field's light asks for (`CoverField.ink`),
    /// near-black on a light one, with the journal's chosen colour if any.
    private var ink: CoverField.Ink {
        journal.cover == nil
            ? CoverField.ink(for: journal.id, dark: colorScheme == .dark, swatch: journal.swatch)
            : .light
    }

    /// The card's scale from its frame: by its width in the deck, by its
    /// height once it's grown wider than it's tall.
    static func scale(_ size: CGSize) -> CGFloat { max(0.4, min(size.width / 290, size.height / 360)) }

    var body: some View {
        GeometryReader { geo in
            card(geo.size)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(journal.title), \(journal.place)" + (dates.isEmpty ? "" : ". \(dates)") + ", volume one")
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open() }
        .accessibilityActions {
            if let rename { Button("Rename", action: rename) }
        }
    }

    private func card(_ size: CGSize) -> some View {
        let scale = Self.scale(size)
        let shape = cardShape(scale)
        return ZStack(alignment: .topLeading) {
            picture(size)
            // Dark only where words in the off-white sit on the picture:
            // under the head and under the foot. Near-black words on a
            // light field have none (it would only darken what they need
            // light).
            if ink == .light {
                VStack(spacing: 0) {
                    LinearGradient(colors: [CoverTone.scrimHead, .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: size.height * CoverField.scrimHeadReach)
                    Spacer(minLength: 0)
                    LinearGradient(colors: [.clear, CoverTone.scrimFoot], startPoint: .top, endPoint: .bottom)
                        .frame(height: size.height * CoverField.scrimFootReach)
                }
            }
            // The slab: a little white, a sheen across its top left, a thin
            // white edge.
            shape.fill(CoverTone.slab(colorScheme))
            shape.fill(LinearGradient(
                colors: [CoverTone.sheen, .clear],
                startPoint: .topLeading, endPoint: UnitPoint(x: 0.45, y: 0.35)
            ))
            words(size, scale: scale)
        }
        .frame(width: size.width, height: size.height)
        .clipShape(shape)
        .overlay(shape.strokeBorder(CoverTone.edge, lineWidth: 0.5))
        .shadow(color: CoverTone.shadow(colorScheme), radius: 18 * scale, x: 8 * scale, y: 12 * scale)
        .contentShape(shape)
        .onTapGesture(perform: open)
    }

    /// The cover photo filling the card; with none, the warm field.
    @ViewBuilder
    private func picture(_ size: CGSize) -> some View {
        if let cover = journal.cover {
            SignedImage(url: cover) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                field(size)
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        } else {
            field(size)
        }
    }

    /// The journal's warmth, graded: a field, never flat gray.
    private func field(_ size: CGSize) -> some View {
        ZStack {
            // A warm ground (the journal's chosen colour, build 76, or the
            // caramel every journal starts on), the journal's own warmth
            // laid lightly over it (the same the room glows with, build 58),
            // and light coming in from the top left (`CoverTone`).
            CoverTone.ground(colorScheme, swatch: journal.swatch)
            CoverTone.warmth(journal.id, swatch: journal.swatch).opacity(CoverTone.accentWash(colorScheme))
            LinearGradient(colors: [CoverTone.light(colorScheme, swatch: journal.swatch), .clear], startPoint: .topLeading, endPoint: .bottomTrailing)
            LinearGradient(colors: [.clear, CoverTone.deep(colorScheme, swatch: journal.swatch)], startPoint: .center, endPoint: .bottom)
        }
        .frame(width: size.width, height: size.height)
    }

    private func words(_ size: CGSize, scale: CGFloat) -> some View {
        let inset = 26 * scale
        let label = Font.system(size: 8.5 * scale, weight: .semibold)
        let light = ink == .light
        // The off-white's small capitals are at full strength (build 71; they
        // were at 70% on a shade of their own) and edged in a shadow round
        // each letter; the near-black's need neither.
        let shade = light
        return VStack(alignment: .leading, spacing: 0) {
            Text(journal.place)
                .font(label)
                .tracking(2.6 * scale)
                .textCase(.uppercase)
                .foregroundStyle(light ? TextTone.onPhoto : CoverTone.fieldLabel)
                .lineLimit(1)
                .shadedCapitals(scale, when: shade)
                // Room at the right for the opened cover's edit button.
                .padding(.trailing, 36 * scale)
            Text(journal.title)
                .font(.custom(BookHand.font(44, bold: true).fontName, fixedSize: 44 * scale).leading(.tight))
                .foregroundStyle(light ? TextTone.onPhoto : CoverTone.fieldInk)
                .lineLimit(3)
                .minimumScaleFactor(0.5)
                .padding(.top, 10 * scale)
                .onLongPressGesture(minimumDuration: 0.45) { rename?() }
            Spacer(minLength: 12)
            Rectangle()
                .fill(light ? CoverTone.hairline : CoverTone.fieldHairline)
                .frame(height: max(0.5, 0.5 * scale))
            HStack {
                // Only once there's a first entry: an empty journal says
                // nothing about when it began.
                Text(dates)
                    .shadedCapitals(scale, when: shade && !dates.isEmpty)
                Spacer()
                Text("Vol. I")
                    .shadedCapitals(scale, when: shade)
            }
            .font(label)
            .tracking(2.6 * scale)
            .textCase(.uppercase)
            .foregroundStyle(light ? TextTone.onPhoto : CoverTone.fieldLabel)
            .padding(.top, 12 * scale)
        }
        .padding(inset)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    /// "Oct 2026 – now", this month alone, or nothing at all.
    private var dates: String {
        guard let since = journal.since else { return "" }
        let start = since.formatted(.dateTime.month(.abbreviated).year())
        if Calendar.current.isDate(since, equalTo: .now, toGranularity: .month) { return start }
        return start + " – now"
    }
}

extension View {
    /// The slab's small capitals, each letter edged in a tight shadow
    /// (build 71), so they read over a bright photo with no box behind
    /// them. Two passes: one close for the edge, one a little wider.
    @ViewBuilder
    func shadedCapitals(_ scale: CGFloat, when shown: Bool = true) -> some View {
        if shown {
            self
                .shadow(color: CoverTone.capitalsShadow, radius: 1.5 * scale)
                .shadow(color: CoverTone.capitalsShadow.opacity(0.75), radius: 4 * scale)
        } else {
            self
        }
    }
}

/// The room behind the cards (build 58, from the brief of 2026-11-14,
/// "Three fixes to the Journal cover screen"): the glass needs something
/// behind it. A journal with a cover photo lays it under everything, filling
/// the room, blurred heavily and veiled evenly (build 71: at night to 22% of
/// its brightness, by day to a tint under the card; `CoverTone.backdropVeil`),
/// so the words in the room need no shadow of their own. A journal with no
/// photo glows with its own warm colour, top left and bottom right, over the
/// floor at night and the card by day: never flat black or gray. Paging cross-fades from one journal's
/// room to the next's as the deck moves.
struct CoverBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("stanley.atmosphere") private var raw = "auto"
    let journals: [CoverJournal]
    let progress: CGFloat
    let size: CGSize

    var body: some View {
        let floor = Atmosphere.resolve(raw).palette.floor
        let clamped = min(max(progress, 0), CGFloat(max(journals.count - 1, 0)))
        let under = Int(clamped.rounded(.down))
        let over = clamped - CGFloat(under)
        ZStack {
            floor
            ForEach(Array(journals.enumerated()), id: \.element.id) { index, journal in
                // The journal in view, and the next one coming in over it.
                if index == under || (index == under + 1 && over > 0.001) {
                    room(journal, floor: floor)
                        .opacity(index == under ? 1 : over)
                        .transition(.opacity)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func room(_ journal: CoverJournal, floor: Color) -> some View {
        if journal.days {
            // Your days: the plain floor, no journal's photo or warmth.
            floor
        } else if let cover = journal.cover {
            ZStack {
                floor
                SignedImage(url: cover) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    glow(journal, floor: floor)
                }
                .frame(width: size.width, height: size.height)
                .clipped()
                .blur(radius: CoverTone.backdropBlur, opaque: true)
                CoverTone.backdropVeil(colorScheme, card: Atmosphere.resolve(raw).palette.card)
            }
        } else {
            glow(journal, floor: floor)
        }
    }

    private func glow(_ journal: CoverJournal, floor: Color) -> some View {
        // The journal's own warmth, or the colour chosen for its field
        // (build 76), so the card and the room agree.
        let warmth = journal.swatch.map { CoverTone.ground(.light, swatch: $0) } ?? CoverTone.warmth(journal.id)
        let reach = max(size.width, size.height)
        return ZStack {
            // By day the card's light under it, so the words keep 4.5:1.
            colorScheme == .dark ? floor : Atmosphere.resolve(raw).palette.card
            RadialGradient(
                colors: [warmth.opacity(CoverTone.glowNear(colorScheme)), warmth.opacity(0)],
                center: .topLeading, startRadius: 0, endRadius: reach * 0.85
            )
            RadialGradient(
                colors: [warmth.opacity(CoverTone.glowFar(colorScheme)), warmth.opacity(0)],
                center: .bottomTrailing, startRadius: 0, endRadius: reach * 0.75
            )
        }
    }
}

/// Which way Stanley may turn (build 58). Upright everywhere, as since the
/// QA audit (build 30), except while a journal's cover is on screen (since
/// build 99 the cover detail),
/// which may lie on their side: the brief asked for the covers in
/// landscape. Leaving them (opening a book, another tab) turns the app
/// upright again. The plist lists the landscape orientations so that the
/// app delegate's answer (`AppDelegate`, from `allowed`) can let them in.
@MainActor
enum Turning {
    private(set) static var covers = false

    static var allowed: UIInterfaceOrientationMask { covers ? .allButUpsideDown : .portrait }

    static func coversShowing(_ showing: Bool) {
        guard covers != showing else { return }
        covers = showing
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows {
                window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            if !showing, scene.interfaceOrientation != .portrait {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait)) { _ in }
            }
        }
    }
}


/// The journals on the table, yours and then one for each circle (build 88;
/// since build 99 the books the landing turns through, and the cover
/// detail's menu). Your days aren't a journal and aren't here.
enum JournalShelf {
    @MainActor
    static func books(_ state: AppState, coloursRaw: String) -> [CoverJournal] {
        let colours = (try? JSONDecoder().decode([String: [String: String]].self, from: Data(coloursRaw.utf8))) ?? [:]
        let mineColours = colours[state.myId ?? "signed-out"] ?? [:]
        func swatch(for journal: String) -> CoverField.Swatch? {
            mineColours[journal].flatMap(CoverField.Swatch.init(rawValue:))
        }
        var all = [mine(state, swatch: swatch(for: "mine"))]
        if state.sharedAvailable {
            for circle in state.circles {
                all.append(CoverJournal(
                    id: circle.id, circleId: circle.id,
                    // The circle's name is the title (build 76; it was
                    // "Ours", which now says whose it is, as your own name
                    // does on yours).
                    place: "Ours", title: circle.name,
                    name: circle.name,
                    subtitle: circle.journalMuted == true ? "Shared with your circle · quiet" : "Shared with your circle",
                    cover: circle.coverUrl.flatMap { state.api.absoluteURL($0) } ?? state.coverURL(circle.coverPhotoId),
                    since: circle.firstDay.flatMap(WeekRange.day),
                    muted: circle.journalMuted,
                    swatch: swatch(for: circle.id),
                    canRename: circle.isCreator,
                    lastDay: circle.lastDay.flatMap(WeekRange.day)
                ))
            }
        }
        return all
    }

    @MainActor
    private static func mine(_ state: AppState, swatch: CoverField.Swatch?) -> CoverJournal {
        // The volume begins with the first real thing in the book.
        let calendar = Calendar.current
        let pages = Shelf.mine(state.journalPages)
        var firsts: [Date] = pages.compactMap { WeekRange.day($0.day) }
        firsts += state.reflections.map { calendar.startOfDay(for: $0.createdAt) }
        firsts += state.threads.flatMap(\.memories).compactMap { $0.anchoredAt }
        return CoverJournal(
            id: "mine", circleId: nil,
            place: state.profile?.displayName ?? "Yours",
            title: JournalName.shown(state.journalTitle),
            name: "Mine", subtitle: "Only you read it",
            cover: state.journalCoverLink.flatMap { state.api.absoluteURL($0) } ?? state.coverURL(state.journalCover),
            since: firsts.min(),
            swatch: swatch,
            canRename: true,
            lastDay: pages.compactMap { WeekRange.day($0.day) }.max(),
            chosen: state.journalCoverChosen
        )
    }
}
