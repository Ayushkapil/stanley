import CryptoKit
import SwiftUI
import UIKit
import WidgetKit

// What the app leaves for its home screen widget (build 40). Whenever Today
// has something new, the app writes a small snapshot of it, and a few of the
// circle's newest photos made small, into the App Group folder it shares
// with the widget (`WidgetSnapshot`), and asks the widget to look again. The
// widget never fetches anything itself.
//
// Photos and the note are left only while a Stanley widget is actually on
// the home screen. It's the widget that clears them out once they're stale;
// with no widget there'd be nobody to, and a photo taken back by whoever
// posted it would sit in the folder until the app was next opened.

/// Sits unseen behind the app and keeps the widget's folder up to date: it
/// writes whenever what the widget shows has changed, and once more as the
/// app leaves the screen, so the widget's day of freshness starts then.
struct WidgetFeeder: View {
    @Environment(AppState.self) private var state
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("stanley.atmosphere") private var atmosphere = "auto"
    @AppStorage("stanley.appLock") private var appLock = false

    var body: some View {
        let draft = WidgetFeed.Draft(state, atmosphere: atmosphere, locked: appLock)
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .task(id: draft) { await WidgetFeed.leave(draft) }
            // Leaving, so the widget's day of freshness starts now; and coming
            // back, in case a widget was added or taken away meanwhile.
            .onChange(of: scenePhase) { _, phase in
                if phase != .inactive { Task { await WidgetFeed.leave(draft) } }
            }
    }
}

enum WidgetFeed {
    static let kind = "StanleyWidget"
    /// How many of the circle's newest photos are left for the widget. Its
    /// large size shows three; yours is added if it isn't among them.
    private static let newest = 3
    /// A picture's longest side in the folder: plenty for a print two inches
    /// wide, and small enough that a handful of them is nothing.
    private static let side: CGFloat = 480
    /// The day's other photos (build 84) lie smaller, overlapping the first.
    private static let sideMore: CGFloat = 360

    /// Everything the widget shows, gathered from the app as it stands.
    struct Draft: Equatable {
        struct Shot: Equatable {
            let id: String
            let name: String
            let mine: Bool
            let takenAt: Date
            /// Every photo of the day, in order (build 84; one until then).
            let pictures: [Picture]
        }

        struct Picture: Equatable {
            /// The photo as Today shows it (already in memory, if it's been
            /// seen) and its small copy (fetched if it hasn't).
            let image: URL?
            let thumb: URL?
        }

        /// Nothing to write yet: signed in, but Today hasn't answered, so
        /// what's in the folder is still the best there is.
        let pending: Bool
        let signedIn: Bool
        let circleName: String?
        let atmosphere: String
        let locked: Bool
        let countdown: Countdown?
        let posted: Bool
        let note: WidgetSnapshot.Note?
        let shots: [Shot]

        @MainActor
        init(_ state: AppState, atmosphere: String, locked: Bool) {
            signedIn = state.signedIn
            pending = state.signedIn && (!state.checkedCircle || (state.circle != nil && !state.todayLoaded))
            circleName = state.circle?.name
            self.atmosphere = atmosphere
            self.locked = locked
            countdown = state.circle?.countdown
            posted = state.sharedToday != nil || state.holdsTheDay
            let today = WidgetSnapshot.day(.now)
            note = locked ? nil : state.notes.first.map {
                .init(text: $0.text, name: Self.first($0.author.displayName), day: today)
            }
            let photos = state.feedItems
                .flatMap { item in item.photo.map { [$0] } ?? item.photos ?? [] }
                .sorted { $0.takenAt > $1.takenAt }
            var picked = Array(photos.prefix(WidgetFeed.newest))
            if let mine = photos.first(where: { $0.owner.id == state.myId }),
               !picked.contains(where: { $0.id == mine.id }) {
                picked.append(mine)
            }
            shots = locked ? [] : picked.map { photo in
                Shot(
                    id: photo.id,
                    name: Self.first(photo.owner.displayName),
                    mine: state.myId != nil && photo.owner.id == state.myId,
                    takenAt: photo.takenAt,
                    pictures: photo.pictures.map {
                        Picture(image: state.api.absoluteURL($0.image), thumb: state.api.absoluteURL($0.thumb))
                    }
                )
            }
        }

        private static func first(_ name: String) -> String {
            name.split(separator: " ").first.map(String.init) ?? name
        }
    }

    /// Write the draft into the shared folder and tell the widget. Signed
    /// out, the folder is emptied: nothing of anyone's stays behind.
    @MainActor
    static func leave(_ draft: Draft) async {
        guard !draft.pending else { return }
        guard draft.signedIn else {
            WidgetStore.prune(keeping: [])
            publish(.signedOut)
            return
        }
        // No widget on the home screen: nobody's photos or words are left
        // behind, only what the widget's own gallery preview needs.
        let wanted = await onHomeScreen()
        var kept: [WidgetSnapshot.Shot] = []
        for shot in wanted ? draft.shots : [] {
            guard let first = shot.pictures.first, let file = name(first),
                  await picture(first, named: file, side: side)
            else { continue }
            // The day's other photos, as far as they can be had: one that
            // can't yet is simply not drawn, never a blank print.
            var more: [String] = []
            for extra in shot.pictures.dropFirst() {
                if let name = name(extra), await picture(extra, named: name, side: sideMore) {
                    more.append(name)
                }
            }
            kept.append(.init(id: shot.id, file: file, name: shot.name, mine: shot.mine,
                              takenAt: shot.takenAt, more: more.isEmpty ? nil : more))
        }
        // Overtaken by a newer draft while the pictures came down: that one
        // writes, not this.
        guard !Task.isCancelled else { return }
        WidgetStore.prune(keeping: Set(kept.flatMap { [$0.file] + ($0.more ?? []) }))
        publish(WidgetSnapshot(
            writtenAt: .now,
            signedIn: true,
            circleName: draft.circleName,
            atmosphere: draft.atmosphere,
            countdown: draft.countdown,
            postedOn: draft.posted ? WidgetSnapshot.day(.now) : nil,
            note: wanted ? draft.note : nil,
            photos: kept,
            locked: draft.locked,
            withheld: wanted ? nil : true
        ))
    }

    /// Whether a Stanley widget is on the home screen (or in Today View)
    /// right now.
    @MainActor
    private static func onHomeScreen() async -> Bool {
        #if DEBUG
        if WidgetGallery.asked { return true }
        #endif
        return await withCheckedContinuation { done in
            WidgetCenter.shared.getCurrentConfigurations { result in
                let found = (try? result.get())?.contains { $0.kind == kind } ?? false
                done.resume(returning: found)
            }
        }
    }

    /// Store the snapshot, and have the widget read it if it says anything
    /// new (or the last one it read is getting old).
    private static func publish(_ snapshot: WidgetSnapshot) {
        let before = WidgetStore.read()
        WidgetStore.write(snapshot)
        var same = before
        same.writtenAt = snapshot.writtenAt
        if same != snapshot || snapshot.writtenAt.timeIntervalSince(before.writtenAt) > 15 * 60 {
            WidgetCenter.shared.reloadTimelines(ofKind: kind)
        }
    }

    /// A picture's file in the folder, named for the blob it was cut from
    /// (its link's path, without the signature, hashed), so a day whose
    /// photos change gets new files rather than an old one under its id.
    private static func name(_ picture: Draft.Picture) -> String? {
        guard let path = (picture.thumb ?? picture.image)?.path, !path.isEmpty else { return nil }
        let digest = SHA256.hash(data: Data(path.utf8))
        return digest.prefix(12).map { String(format: "%02x", $0) }.joined() + ".jpg"
    }

    /// Make sure a small copy of the picture is in the folder: there
    /// already, or cut down from the photo Today has in memory, or fetched
    /// as the server's own small copy. False when it can't be had right now.
    private static func picture(_ shot: Draft.Picture, named file: String, side: CGFloat) async -> Bool {
        guard let folder = WidgetStore.photos, let target = WidgetStore.photo(file) else { return false }
        if FileManager.default.fileExists(atPath: target.path) { return true }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var data: Data?
        if let image = shot.image.flatMap(PhotoMemory.image(for:)) {
            data = small(image, side: side).jpegData(compressionQuality: 0.82)
        } else if let thumb = shot.thumb,
                  let (fetched, response) = try? await URLSession.shared.data(from: thumb),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let image = UIImage(data: fetched) {
            data = max(image.size.width, image.size.height) * image.scale > side
                ? small(image, side: side).jpegData(compressionQuality: 0.82)
                : fetched
        }
        guard let data else { return false }
        // Readable while the phone is locked after its first unlock, as a
        // widget needs, and never copied off in a backup: it's a cache.
        do {
            try data.write(to: target, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var url = target
            try? url.setResourceValues(values)
            return true
        } catch {
            return false
        }
    }

    private static func small(_ image: UIImage, side: CGFloat) -> UIImage {
        let longest = max(image.size.width, image.size.height) * image.scale
        guard longest > side else { return image }
        let ratio = side / longest
        let size = CGSize(
            width: (image.size.width * image.scale * ratio).rounded(),
            height: (image.size.height * image.scale * ratio).rounded()
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

// MARK: - The Journal widget (build 45)

/// Keeps the Journal widget's few lines up to date, the way `WidgetFeeder`
/// keeps the circle's: unseen, behind the app.
struct JournalWidgetFeeder: View {
    @Environment(AppState.self) private var state
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("stanley.appLock") private var appLock = false

    var body: some View {
        let draft = JournalWidgetFeed.Draft(state, locked: appLock)
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .task(id: draft) { await JournalWidgetFeed.leave(draft, state: state) }
            .onChange(of: scenePhase) { _, phase in
                if phase != .inactive { Task { await JournalWidgetFeed.leave(draft, state: state) } }
            }
    }
}

/// What the app leaves for the Journal widget: the opening lines of the
/// last few days' pages, each with its ink and its number in the book.
/// Only the person's own words, only while a Journal widget is on the Home
/// Screen, and none at all with the app lock on.
enum JournalWidgetFeed {
    static let kind = "StanleyJournalWidget"
    /// Today and yesterday are shown; one more, so a widget read just past
    /// midnight still has yesterday's.
    private static let days = 3

    struct Draft: Equatable {
        let signedIn: Bool
        /// Signed in, but the journal hasn't been fetched: nothing to say yet.
        let pending: Bool
        let locked: Bool
        let title: String?
        let days: [JournalWidgetSnapshot.Day]
        let nextPage: Int?

        @MainActor
        init(_ state: AppState, locked: Bool) {
            signedIn = state.signedIn
            pending = state.signedIn && !state.journalWritable
            self.locked = locked
            title = state.journalTitle
            guard state.signedIn, state.journalWritable, !locked else {
                days = []
                nextPage = nil
                return
            }
            let book = BookBuilder.book(state, layout: .forScreen())
            days = Shelf.mine(state.journalPages).suffix(JournalWidgetFeed.days).reversed().map { page in
                .init(
                    day: page.day,
                    text: String(page.body.prefix(JournalWidgetSnapshot.opening)),
                    ink: page.ink,
                    page: book.index(day: page.day).map { $0 + 1 }
                )
            }
            // The page a new day's writing would be: after the last, or
            // today's own blank one.
            let today = WidgetSnapshot.day(.now)
            nextPage = Shelf.writtenDays(state.journalPages).contains(today) ? book.pages.count + 1 : book.todayIndex + 1
        }
    }

    /// The journal is fetched once for the widget's sake if the Journal tab
    /// hasn't been opened yet this launch.
    @MainActor private static var fetched = false

    @MainActor
    static func leave(_ draft: Draft, state: AppState) async {
        guard draft.signedIn else {
            fetched = false
            publish(.signedOut)
            return
        }
        let wanted = await onHomeScreen()
        if draft.pending {
            if wanted, !fetched {
                fetched = true
                await state.loadJournal()
            }
            return
        }
        guard !Task.isCancelled else { return }
        publish(JournalWidgetSnapshot(
            writtenAt: .now,
            signedIn: true,
            locked: draft.locked,
            withheld: wanted ? nil : true,
            title: wanted && !draft.locked ? draft.title : nil,
            days: wanted ? draft.days : [],
            nextPage: wanted ? draft.nextPage : nil
        ))
    }

    @MainActor
    private static func onHomeScreen() async -> Bool {
        #if DEBUG
        if WidgetGallery.asked { return true }
        #endif
        return await withCheckedContinuation { done in
            WidgetCenter.shared.getCurrentConfigurations { result in
                let found = (try? result.get())?.contains { $0.kind == kind } ?? false
                done.resume(returning: found)
            }
        }
    }

    private static func publish(_ snapshot: JournalWidgetSnapshot) {
        var before = JournalWidgetStore.read()
        before.writtenAt = snapshot.writtenAt
        guard before != snapshot else { return }
        JournalWidgetStore.write(snapshot)
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
    }
}

#if DEBUG
/// The three sizes of the widget laid out on one screen, from whatever the
/// app last left in the shared folder, to be looked at on a simulator: a
/// Debug build launched with `STANLEY_WIDGET_GALLERY=1`. The home screen
/// draws the same views (`Shared/WidgetViews.swift`).
struct WidgetGallery: View {
    @Environment(AppState.self) private var state
    @State private var snapshot = WidgetStore.read()
    @State private var journal = JournalWidgetStore.read()

    static var asked: Bool { ProcessInfo.processInfo.environment["STANLEY_WIDGET_GALLERY"] == "1" }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack(spacing: 14) {
                    tile(.small, width: 158, height: 158)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("written \(snapshot.writtenAt.formatted(date: .omitted, time: .standard))")
                        Text("\(snapshot.photos.count) photos · \(snapshot.note == nil ? "no note" : "note")")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                tile(.medium, width: 338, height: 158)
                tile(.large, width: 338, height: 354)
                // The Journal widget (build 45), small and medium.
                journalTile(.small, width: 158, height: 158)
                    .frame(width: 338, alignment: .leading)
                journalTile(.medium, width: 338, height: 158)
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
        }
        .background(Color(white: 0.5).ignoresSafeArea())
        .task {
            // Today, as the app would load it, then what it left behind.
            await state.loadProfile()
            await state.loadCircle()
            await state.refreshToday()
            await state.loadBook()
            for _ in 0..<20 {
                try? await Task.sleep(for: .milliseconds(500))
                snapshot = WidgetStore.read()
                journal = JournalWidgetStore.read()
            }
        }
    }

    private func journalTile(_ size: WidgetSize, width: CGFloat, height: CGFloat) -> some View {
        JournalWidgetView(snapshot: journal, date: .now, size: size)
            .padding(16)
            .frame(width: width, height: height)
            .background(JournalWidgetBackdrop())
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func tile(_ size: WidgetSize, width: CGFloat, height: CGFloat) -> some View {
        StanleyWidgetView(snapshot: snapshot, date: .now, size: size)
            .padding(16)
            .frame(width: width, height: height)
            .background(WidgetBackdrop(atmosphere: snapshot.atmosphere))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}
#endif
