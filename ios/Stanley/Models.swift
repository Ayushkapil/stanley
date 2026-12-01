import Foundation

// Codable mirrors of the server payloads (server/stanley/serialize.py).
// Snake-case keys are converted by the decoder in APIClient.

struct UserBrief: Codable, Hashable {
    let id: String?
    let displayName: String
    let avatarUrl: String?

    // A person reduced to a face and a name — never a number.
    // Not Identifiable (its id is optional); iterate with ForEach(_, id: \.id).
}

struct PhotoURLs: Codable, Hashable {
    let image: String
    let thumb: String
}

struct Comment: Codable, Identifiable, Hashable {
    let id: String
    let author: UserBrief
    let body: String
    let createdAt: Date
}

struct Photo: Codable, Identifiable, Hashable {
    let id: String
    let owner: UserBrief
    let takenAt: Date
    let caption: String?
    let location: String?
    /// The capture filter's name, or nil. Display only: the look is baked
    /// into the image, and it can't be changed after posting.
    let filter: String?
    let state: String
    let decayProgress: Double
    let stateDeadline: Date?
    let urls: PhotoURLs?
    let comments: [Comment]
    let anchoredByMe: Bool
    let myAnchorNote: String?
    // The caller's own like state only — never a count, never who else (Part 1).
    let likedByMe: Bool
    // 'Who was there' — a memory detail, faces not mentions (Part 3).
    let tagged: [UserBrief]
    /// Yours only (build 18): whether deleting this photo gives you the day
    /// back — today's photo, with the day's one redo unspent. Nil on anyone
    /// else's photo, and from a server older than build 18.
    let retakeOnDelete: Bool?
    /// Yours only (build 26): whether you've written a journal entry on it,
    /// for the small book on your print. Never the words, which are fetched
    /// only when you open it. Nil on anyone else's photo, and from an older
    /// server.
    let hasJournal: Bool?
    // No mark on a day rides on a photo since build 65, not even your own:
    // they're `GET /moods`'s alone.

    /// A person's day in a circle is one entry holding up to three photos.
    /// `urls` stays the first one; this is all of them, in order, the first
    /// with the entry's own id. Nil from an older server, or with no urls.
    let images: [PhotoImage]?
    /// Yours only: whether you may still add or remove photos on this entry
    /// today. Nil on anyone else's photo, and from an older server.
    let editableToday: Bool?

    /// Every picture of the entry, in order: `images`, or just the first
    /// from `urls`. Never a count shown anywhere; only what to draw.
    var pictures: [PhotoImage] {
        if let images, !images.isEmpty { return images }
        guard let urls else { return [] }
        return [PhotoImage(id: id, image: urls.image, thumb: urls.thumb)]
    }

    /// The most an entry holds (`physics.PHOTOS_PER_ENTRY`): only for
    /// deciding what to offer, never shown.
    static let picturesPerEntry = 3
}

/// One picture of an entry. Likes, holds and stories belong to the entry,
/// never to a picture.
struct PhotoImage: Codable, Hashable, Identifiable {
    let id: String
    let image: String
    let thumb: String
}

/// A sticky note on the circle's board (Part 4; one each since build 27). The
/// day erases it — not a chat: there are no replies or reactions to decode,
/// and nothing counts the notes.
struct CommunityNote: Codable, Hashable {
    /// Nil from a server before the board, whose one note had none.
    let id: String?
    let text: String
    let author: UserBrief
    let setAt: Date?
    let updatedAt: Date?

    /// Its place on the board: its id, or for an older server's one note,
    /// whose it is.
    var boardId: String { id ?? author.id ?? text }
}

/// A Today entry: either a standalone photo or a shared moment (Part 3).
struct FeedItem: Codable, Identifiable {
    let kind: String
    let photo: Photo?
    // moment fields
    let location: String?
    let members: [UserBrief]?
    let photos: [Photo]?

    var isMoment: Bool { kind == "moment" }
    /// When it was taken: a moment's newest photo, as the server orders it.
    var takenAt: Date? { photo?.takenAt ?? photos?.first?.takenAt }
    var id: String {
        if isMoment { return "moment:\(location ?? "")|\(photos?.first?.id ?? "")" }
        return photo?.id ?? UUID().uuidString
    }
}

/// The weekly mosaic (Part 2): ephemeral, view-only, no interactions.
struct MosaicTile: Codable, Hashable {
    let thumb: String
    let image: String?
    /// Every photo of the person's day, in order (build 84). Absent from a
    /// server before it, when `thumb`/`image` are the whole tile.
    let images: [PhotoImage]?
    let caption: String?
    let owner: UserBrief

    /// What to draw: the day's photos, or the one from before build 84.
    var pictures: [PhotoImage] {
        if let images, !images.isEmpty { return images }
        return [PhotoImage(id: thumb, image: image ?? thumb, thumb: thumb)]
    }

    /// The day's id, which places its prints: the entry's, the first photo's.
    var seed: String { images?.first?.id ?? thumb }
}

struct Mosaic: Codable, Hashable {
    let weekStart: String
    let weekEnd: String
    let tiles: [MosaicTile]
}

struct TodayResponse: Codable {
    let mosaic: Mosaic?
    /// The board (build 27): everyone's note today, newest first. Nil from a
    /// server before the board, which sends only `note`.
    let notes: [CommunityNote]?
    let note: CommunityNote?
    let items: [FeedItem]
    /// Where the next page starts, or nil at the end (and from a server
    /// before paging, which sends everything at once).
    let nextCursor: String?
}

/// One headline in The World Today. Text only, and there is nothing to do to
/// it but read it: no like, no save, no share, no comment.
struct NewsArticle: Codable, Identifiable, Hashable {
    let title: String
    let source: String
    let summary: String?
    let publishedAt: Date?
    let url: String

    enum CodingKeys: String, CodingKey {
        case title, source, publishedAt, url
        case summary = "description"
    }

    var id: String { url }

    /// http(s) only. Those are the only links an in-app Safari sheet will
    /// open (it crashes on anything else), and the server sends no others.
    var link: URL? {
        guard let link = URL(string: url),
              let scheme = link.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else { return nil }
        return link
    }
}

/// A quiet, private milestone (Part 4) — a reflection, never a score.
struct Milestone: Codable, Identifiable, Hashable {
    let id: Int
    let kind: String
    let title: String
    let body: String?
    let faces: [UserBrief]?
    let photos: [String]?
}

struct MilestonesResponse: Codable {
    let milestones: [Milestone]
}

/// A memory thread item: either a full artifact or an honest tombstone
/// ("a memory was here"). The server sends different shapes; everything that
/// can be absent is optional here.
struct Memory: Codable, Identifiable, Hashable {
    // Absent in the Returned "rescue" payload (a raw photo), so optional.
    let tombstone: Bool?
    var isTombstone: Bool { tombstone ?? false }
    // tombstone shape
    let photoId: String?
    let date: String?
    // full-artifact shape (photo payload fields)
    let photoPayloadId: String?
    let takenAt: Date?
    let caption: String?
    let location: String?
    let urls: PhotoURLs?
    /// Every photo of the kept day, in order (build 81's entry, read since
    /// build 84). Absent from an older server and from a tombstone.
    let images: [PhotoImage]?
    let comments: [Comment]?
    let tagged: [UserBrief]?
    // both
    let note: String?
    let anchoredAt: Date?
    /// Which circle it's from. Held gathers every circle (build 17). Absent
    /// from a server before that, and from Returned's rescue payload.
    let circleName: String?
    /// The journal entry you wrote on your own held photo (build 26), there
    /// beneath it in the album. Only ever on your own photos, for you.
    let journal: String?

    var id: String { photoId ?? photoPayloadId ?? UUID().uuidString }

    /// Every picture of the day, in order: `images`, or just the first from
    /// `urls`. Nothing shows how many; only what to draw.
    var pictures: [PhotoImage] {
        if let images, !images.isEmpty { return images }
        guard let urls else { return [] }
        return [PhotoImage(id: id, image: urls.image, thumb: urls.thumb)]
    }

    enum CodingKeys: String, CodingKey {
        case tombstone, photoId, date, takenAt, caption, location, urls, images, comments, tagged, note, anchoredAt
        case circleName, journal
        case photoPayloadId = "id"
    }
}

struct MemoryThread: Codable, Identifiable, Hashable {
    let friend: UserBrief
    let memories: [Memory]
    var id: String { friend.id ?? friend.displayName }
}

struct MemoriesResponse: Codable {
    let threads: [MemoryThread]
}

struct ReturnedItem: Codable, Hashable {
    let source: String
    let photo: Memory
}

struct ReturnedResponse: Codable {
    let item: ReturnedItem?
}

struct CircleMember: Codable, Identifiable, Hashable {
    let id: String
    let displayName: String?
    let avatarUrl: String?
    let joinedAt: Date
    let isCreator: Bool?
}

/// One of the circles a person is in, for the switcher atop Today. A name,
/// and nothing that ranks one circle above another.
struct CircleSummary: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let isCreator: Bool
    /// Build 53: the photo on this circle's journal cover (your own newest
    /// keep in it, nil with none), and the day you joined, where its volume
    /// begins for you. Nil from an older server.
    var coverPhotoId: String? = nil
    var since: String? = nil
    /// Build 56: a signed link to that cover's picture, and the first day
    /// of its journal you can read (nil while it's empty).
    var coverUrl: String? = nil
    var firstDay: String? = nil
    /// Whether you've quieted this circle (build 89's Quiet This Circle;
    /// build 57's journal mute, the field's old name kept).
    var journalMuted: Bool? = nil
    /// Build 76: the newest day of its journal you can read, for the
    /// opened cover's "Last written" (a date, never a number).
    var lastDay: String? = nil
}

struct CirclesResponse: Codable {
    let circles: [CircleSummary]
}

struct CircleInfo: Codable {
    let id: String
    let name: String
    let inviteToken: String?
    let isCreator: Bool?
    let members: [CircleMember]?
    /// Build 35: something this one circle is counting toward, nil for every
    /// other circle.
    let countdown: Countdown?
}

extension CircleInfo {
    /// A countdown that won't decode is dropped, never allowed to take the
    /// circle down with it: a circle that fails to load is a trouble page.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        inviteToken = try c.decodeIfPresent(String.self, forKey: .inviteToken)
        isCreator = try c.decodeIfPresent(Bool.self, forKey: .isCreator)
        members = try c.decodeIfPresent([CircleMember].self, forKey: .members)
        countdown = try? c.decodeIfPresent(Countdown.self, forKey: .countdown)
    }
}

struct AuthResponse: Codable {
    struct AuthedUser: Codable {
        let id: String
        // Nullable, unlike every other name on the wire. The auth routes build
        // this dict inline from User.display_name instead of going through
        // serialize.py's user_brief, which is the one place that substitutes
        // DEPARTED for a missing name — so a first Apple sign-in by someone who
        // declined to share their name arrives here as null. Decoding that into
        // a non-optional String threw valueNotFound, which the app surfaced as
        // "The data couldn't be read because it is missing."
        let displayName: String?
    }

    let token: String
    let user: AuthedUser
    /// True when this sign-in made the account, so setup comes next. Absent
    /// from a server before build 16, which reads as false.
    let newAccount: Bool?
}

struct MeSettings: Codable {
    let lastLightNoticeEnabled: Bool
    /// The evening note (build 18). Absent from an older server.
    let digestEnabled: Bool?
    /// "{name} shared a moment" (build 37). Absent from an older server.
    let circlePostsEnabled: Bool?
    /// Written to You (build 57's Journal Entries, narrowed in build 59):
    /// "{name} wrote you a page", "{name} sent you a letter". Absent from
    /// an older server.
    let journalPostsEnabled: Bool?
    /// The two reminders (build 39), and the hour of the day each is set
    /// for. Nil from a server before them, which then offers neither.
    let noteReminderEnabled: Bool?
    let noteReminderHour: Int?
    let photoReminderEnabled: Bool?
    let photoReminderHour: Int?
    /// "{name} is still waiting on you" (build 85): on until turned off.
    /// Absent from an older server.
    let questionNudgesEnabled: Bool?
}

/// Own profile (GET /me, PATCH /me/profile). Identity only — the API has no
/// counts to decode, and neither does this struct.
struct MyProfile: Codable {
    let id: String
    let displayName: String?
    let username: String?
    let bio: String?
    let avatarUrl: String?
    let createdAt: Date?
    let lastLightNoticeEnabled: Bool?
    /// How many moments you've shared, ever (build 19). Yours alone: only
    /// `/me` carries it, for one quiet line on your own You tab.
    let momentsShared: Int?
}

/// Another circle member's profile: their face, name and words, nothing else.
struct MemberProfile: Codable {
    let id: String
    let displayName: String?
    let username: String?
    let bio: String?
    let avatarUrl: String?
    /// Since build 19: when they joined the circle on screen (or the first
    /// one you share), whether they started it, and their own photos still
    /// in the light. Nil from an older server. Never a count of anything.
    let memberSince: Date?
    let isOrganizer: Bool?
    let photos: [Photo]?
}

struct AvatarResponse: Codable {
    let avatarUrl: String?
}

/// GET /me/username_check — the edit sheet's real-time availability answer.
struct UsernameCheck: Codable {
    let valid: Bool
    let available: Bool
}

struct InviteResponse: Codable {
    let inviteToken: String
}

/// Owner-only faces of who liked a photo — never a count (Part 1).
struct LikesResponse: Codable {
    let faces: [UserBrief]
}

/// The people you've blocked (build 18), so you can unblock them. Never
/// who has blocked you.
struct BlockedPeople: Codable {
    let people: [UserBrief]
}

/// Owner-only entry of who held a photo. Faces, not numbers (A2).
struct HeldByEntry: Codable, Identifiable, Hashable {
    let user: UserBrief
    let createdAt: Date
    let note: String?
    var id: String { user.id ?? UUID().uuidString }
}

struct HeldByResponse: Codable {
    let anchors: [HeldByEntry]
}

// MARK: - Writing things down (build 26)

/// What you wrote about your own photo: "Anything else about today?" Yours
/// alone. The server answers only your own request for it, never a feed.
struct JournalEntry: Codable, Hashable {
    let photoId: String
    let body: String
    let updatedAt: Date?
}

/// One of your own photos from a week, for its reflection: still in Today
/// and fading as it does there, or held by you and at full light. The rest
/// of the week has faded, and a reflection doesn't bring it back.
struct WeekPhoto: Codable, Identifiable, Hashable {
    let id: String
    let takenAt: Date
    let thumb: String
    let image: String?
    let caption: String?
    let held: Bool
    let decayProgress: Double
}

/// How your week was, in your words. Read by no one else, and it doesn't fade.
struct Reflection: Codable, Identifiable, Hashable {
    let id: String
    /// The week's Monday and Sunday, as days ("2026-11-02").
    let weekStart: String
    let weekEnd: String
    let body: String
    let createdAt: Date
    let photos: [WeekPhoto]
}

struct ReflectionsPage: Codable {
    let reflections: [Reflection]
    let nextCursor: String?
}

/// The week a reflection written now would be about: its days, your photos
/// from it, and the reflection once it's written.
struct ThisWeek: Codable, Hashable {
    let weekStart: String
    let weekEnd: String
    let photos: [WeekPhoto]
    let reflection: Reflection?
}

/// The circle's question of the week. Answers open together at `revealsAt`
/// (Saturday, 00:00 UTC).
struct Question: Codable, Identifiable, Hashable {
    let id: String
    let text: String
    let weekStart: String
    let weekEnd: String
    let revealsAt: Date
}

/// Someone's answer to it: a face and a name, and their words. No count of
/// anything goes with it.
struct Answer: Codable, Identifiable, Hashable {
    let id: String
    let author: UserBrief
    let body: String
    let createdAt: Date
}

// MARK: - The journal as a book (build 45)

/// A day's page in your journal: what you wrote, in the ink you wrote it
/// in. Read by no one else.
struct DayPage: Codable, Identifiable, Hashable {
    let id: String
    /// The day it's about ("2026-11-14"), your own.
    let day: String
    let body: String
    /// The ink the page begins in; all of it, when it's one ink.
    let ink: String
    /// The page ink by ink, when it's in more than one (build 50). Nil
    /// for a page in one ink, and from a server that keeps only one.
    let runs: [InkRun]?
    /// Whether its writer has put it in a circle's shared journal (build
    /// 51), and whose. Nil from a server that keeps only private pages.
    let shared: Bool?
    let circleId: String?
    let circleName: String?
    /// The one person it's shared with (build 52), in that circle; nil
    /// for a page shared with the whole circle, or kept to yourself.
    let recipient: UserBrief?
    let createdAt: Date
    let updatedAt: Date
    /// The photos its writer put on it (build 87), at most two. Nil from a
    /// server before 87.
    var photos: [PagePhoto]? = nil
    /// The page as it's kept since build 91: words with their inks and
    /// marks, and each photo where it sits. Nil from an older server.
    var pieces: [PagePiece]? = nil

    /// The page as stretches of ink, whichever way it was kept: one
    /// stretch for a page in one ink.
    var stretches: [InkRun] { InkRun.stretches(body: body, ink: ink, runs: runs) }
    /// The page as pieces, whichever way it came: an older server's photos
    /// first, as they were shown, then its stretches.
    var laid: [PagePiece] { PagePiece.laid(pieces, body: body, stretches: stretches, photos: photos) }
    var isShared: Bool { shared == true }
    /// Where it is, in a few words: "Third Floor", "Ruby"; nil if it's yours alone.
    var sharedWith: String? {
        guard isShared else { return nil }
        return recipient?.displayName ?? circleName ?? "your circle"
    }
}

/// A page in a circle's shared journal (build 51), as the circle reads it:
/// its words in their inks and who wrote it. `hearted` is the reader's own
/// heart; `hearts` is who left one, as faces, and is only ever sent to the
/// page's writer.
struct SharedPage: Codable, Identifiable, Hashable {
    let id: String
    let day: String
    let body: String
    let ink: String
    let runs: [InkRun]?
    let writer: UserBrief
    let mine: Bool
    var hearted: Bool
    let hearts: [UserBrief]?
    /// The one person it's for (build 52): a page shared with one person
    /// is read by them and its writer alone. Nil for a circle's page.
    let to: UserBrief?
    /// Its photos (build 87): whoever reads the page sees them.
    var photos: [PagePhoto]? = nil
    /// Its words, marks and photos in their places (build 91).
    var pieces: [PagePiece]? = nil

    var stretches: [InkRun] { InkRun.stretches(body: body, ink: ink, runs: runs) }
    var laid: [PagePiece] { PagePiece.laid(pieces, body: body, stretches: stretches, photos: photos) }
}

/// A photo on a journal page (build 87), placed there by its writer as an
/// illustration. It belongs to the page: never in Today, never kept, never
/// fading, never a cover. `turn` is its lean in degrees, the same on every
/// phone; `width` and `height` are its shape.
struct PagePhoto: Codable, Identifiable, Hashable {
    let id: String
    let url: String
    let width: Int
    let height: Int
    let turn: Double
    /// Where it sits in the page's words (build 91), counted in the
    /// server's characters; the pieces say the same thing in a form the
    /// phone uses. Nil for a photo from before 91: it's in the band over
    /// the words, where it always was.
    var at: Int? = nil

    /// Width over height, never zero.
    var aspect: CGFloat { CGFloat(max(width, 1)) / CGFloat(max(height, 1)) }
}

/// Two facing pages of the shared journal: two people's pages from the
/// same day. The right is nil when someone's page has nobody facing it.
struct SharedSpread: Codable, Hashable {
    var left: SharedPage
    var right: SharedPage?
}

/// A day of the shared journal. A day nobody wrote isn't one.
struct SharedDay: Codable, Hashable {
    let day: String
    var spreads: [SharedSpread]
    /// Pages shared with one person (build 52), to you or by you: each a
    /// page of its own, never paired. None from a build 51 server.
    var singles: [SharedPage]

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        day = try c.decode(String.self, forKey: .day)
        spreads = try c.decode([SharedSpread].self, forKey: .spreads)
        singles = try c.decodeIfPresent([SharedPage].self, forKey: .singles) ?? []
    }
}

/// The mark on a day (build 52), one of five: yours alone, from `GET
/// /moods` (build 65).
struct MarkOnADay: Codable, Hashable {
    let day: String
    let level: Int
}

struct DayMarks: Codable {
    let moods: [MarkOnADay]
}

struct DayMarkState: Codable {
    let day: String
    let level: Int?
}

struct MuteState: Codable {
    let muted: Bool
}

/// A stretch of a circle's shared journal, oldest first, and the day to ask
/// after for the next.
struct SharedStretch: Codable {
    let days: [SharedDay]
    let nextAfter: String?
}

/// Whether a heart is on a shared page now.
struct HeartState: Codable {
    let hearted: Bool
}

/// A stretch of a page written in one ink.
struct InkRun: Codable, Hashable {
    let ink: String
    let text: String

    /// A page as stretches of ink, whichever way it was kept: its runs
    /// when they add up to its words, else all of it in its one ink.
    static func stretches(body: String, ink: String, runs: [InkRun]?) -> [InkRun] {
        if let runs, runs.count > 1, runs.map(\.text).joined() == body { return runs }
        return [InkRun(ink: ink, text: body)]
    }
}

/// Words on a page that are alike all through (build 91): one ink, and
/// pressed hard, highlighted or set as a heading, or not; and since build
/// 96 on a line begun with one of the three logging marks, or not.
struct PageWords: Hashable {
    var ink: String
    var text: String
    var bold = false
    var highlight = false
    var heading = false
    var log: PageLog? = nil

    func alike(_ other: PageWords) -> Bool {
        ink == other.ink && bold == other.bold && highlight == other.highlight && heading == other.heading
            && log == other.log
    }

    /// The same marks over other words.
    func with(_ text: String) -> PageWords {
        var out = self
        out.text = text
        return out
    }
}

/// Rapid logging (build 96): a mark at the start of a line, typed or
/// chosen. A filled dot for a task, an open ring for an event, a dash for
/// a note. Writing, not a system: no checkbox, nothing carried to another
/// day, no state beyond the mark itself.
enum PageLog: String, CaseIterable, Hashable {
    case dot, ring, dash

    var title: String {
        switch self {
        case .dot: "Task"
        case .ring: "Event"
        case .dash: "Note"
        }
    }

    /// What's typed at a line's start, then a space, to begin it with
    /// this mark.
    static func typed(_ character: String) -> PageLog? {
        switch character {
        case "*", "\u{2022}": .dot
        case "o", "O", "\u{25CB}", "\u{25E6}": .ring
        case "-", "\u{2013}", "\u{2014}": .dash
        default: nil
        }
    }
}

/// A page as it's kept since build 91: its words in pieces, each alike all
/// through, and each photo as a marker where it sits. The words of the text
/// pieces, joined, are the page's body exactly; marks are stored on the
/// server as ranges over that body, never as markup in it. Sent and read
/// as pieces so the phone never counts characters the server's way.
enum PagePiece: Codable, Hashable {
    case words(PageWords)
    case photo(String)

    private enum Key: String, CodingKey { case ink, text, b, hl, h, log, photo }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        if let id = try c.decodeIfPresent(String.self, forKey: .photo) {
            self = .photo(id)
            return
        }
        self = .words(PageWords(
            ink: try c.decodeIfPresent(String.self, forKey: .ink) ?? "black",
            text: try c.decodeIfPresent(String.self, forKey: .text) ?? "",
            bold: try c.decodeIfPresent(Bool.self, forKey: .b) ?? false,
            highlight: try c.decodeIfPresent(Bool.self, forKey: .hl) ?? false,
            heading: try c.decodeIfPresent(Bool.self, forKey: .h) ?? false,
            // A mark this phone doesn't know is left off, not refused.
            log: (try? c.decodeIfPresent(String.self, forKey: .log)).flatMap { $0.flatMap(PageLog.init(rawValue:)) }
        ))
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        switch self {
        case .photo(let id): try c.encode(id, forKey: .photo)
        case .words(let w):
            try c.encode(w.ink, forKey: .ink)
            try c.encode(w.text, forKey: .text)
            if w.bold { try c.encode(true, forKey: .b) }
            if w.highlight { try c.encode(true, forKey: .hl) }
            if w.heading { try c.encode(true, forKey: .h) }
            if let log = w.log { try c.encode(log.rawValue, forKey: .log) }
        }
    }

    /// As it's sent: a flag only when it's set.
    var json: [String: Any] {
        switch self {
        case .photo(let id): return ["photo": id]
        case .words(let w):
            var out: [String: Any] = ["ink": w.ink, "text": w.text]
            if w.bold { out["b"] = true }
            if w.highlight { out["hl"] = true }
            if w.heading { out["h"] = true }
            if let log = w.log { out["log"] = log.rawValue }
            return out
        }
    }

    var words: PageWords? { if case .words(let w) = self { w } else { nil } }
    var photo: String? { if case .photo(let id) = self { id } else { nil } }

    /// A page's words, joined.
    static func text(_ pieces: [PagePiece]) -> String { pieces.compactMap(\.words?.text).joined() }

    /// The page as pieces: the server's when they add up to its words,
    /// else (an older server) its photos first and its stretches.
    static func laid(_ pieces: [PagePiece]?, body: String, stretches: [InkRun], photos: [PagePhoto]?) -> [PagePiece] {
        if let pieces, text(pieces) == body { return pieces }
        return (photos ?? []).map { .photo($0.id) } + stretches.map { .words(PageWords(ink: $0.ink, text: $0.text)) }
    }

    /// Pieces in their one form, the way the server keeps them: the page's
    /// ends trimmed of blank space, a heading never on the line's end,
    /// neighbouring words alike made one, nothing empty, each piece's words
    /// composed. Two cuts of the same page come out equal.
    static func canonical(_ pieces: [PagePiece]) -> [PagePiece] {
        var split: [PagePiece] = []
        // A heading, or a logging mark, is the line's words, not the
        // break after them.
        for piece in pieces {
            guard case .words(let w) = piece, w.heading || w.log != nil, w.text.contains("\n") else {
                split.append(piece)
                continue
            }
            var line = ""
            for ch in w.text {
                if ch == "\n" {
                    if !line.isEmpty { split.append(.words(w.with(line))) }
                    split.append(.words(PageWords(ink: w.ink, text: "\n", bold: w.bold, highlight: w.highlight)))
                    line = ""
                } else {
                    line.append(ch)
                }
            }
            if !line.isEmpty { split.append(.words(w.with(line))) }
        }
        // Words on both sides of a photo with no break between them would
        // run together as plain text (the export, search, a printed book)
        // though the photo stands between them on the page: a break goes
        // in under the photo, where the words already begin a line.
        var glued: [PagePiece] = []
        for (i, piece) in split.enumerated() {
            glued.append(piece)
            guard case .photo = piece, i + 1 < split.count, case .words(let next) = split[i + 1],
                  !next.text.hasPrefix("\n") else { continue }
            let before = split[..<i].last { if case .words = $0 { return true } else { return false } }
            guard case .words(let last)? = before, !last.text.isEmpty, !last.text.hasSuffix("\n") else { continue }
            glued.append(.words(PageWords(ink: next.ink, text: "\n")))
        }
        split = glued
        // The ends trimmed, across pieces, photos left where they are.
        func trim(_ list: inout [PagePiece], leading: Bool) {
            let indices = leading ? Array(list.indices) : Array(list.indices.reversed())
            for i in indices {
                guard case .words(var w) = list[i] else { continue }
                let kept = leading
                    ? String(w.text.drop { $0.isWhitespace || $0.isNewline })
                    : String(w.text.reversed().drop { $0.isWhitespace || $0.isNewline }.reversed())
                w.text = kept
                list[i] = .words(w)
                if !kept.isEmpty { break }
            }
        }
        trim(&split, leading: true)
        trim(&split, leading: false)
        var out: [PagePiece] = []
        for piece in split {
            if case .words(let w) = piece {
                if w.text.isEmpty { continue }
                if case .words(let last)? = out.last, last.alike(w) {
                    out[out.count - 1] = .words(w.with(last.text + w.text))
                    continue
                }
            }
            out.append(piece)
        }
        // Composed (NFC), each piece whole, as the server keeps words: an
        // accent typed as two characters is then the same one on both
        // sides, and the pieces read back are the pieces sent.
        return out.map { piece in
            guard case .words(var w) = piece else { return piece }
            w.text = w.text.precomposedStringWithCanonicalMapping
            return .words(w)
        }
    }
}

/// A stretch of the journal: its name, pages oldest first, and the day to
/// ask after for the next stretch.
struct JournalStretch: Codable {
    let title: String?
    /// Build 53: the photo on your own journal's cover: your newest keep.
    let coverPhotoId: String?
    /// Build 56: a signed link to its picture.
    let coverUrl: String?
    /// Build 76: the cover is a photo you chose (nil from an older server).
    var coverChosen: Bool? = nil
    let pages: [DayPage]
    let nextAfter: String?
}

/// Your journal's cover as the server has it after a change (build 76).
struct JournalCoverChange: Codable {
    var title: String? = nil
    let coverPhotoId: String?
    let coverUrl: String?
    let coverChosen: Bool?
}

struct JournalTitle: Codable {
    let title: String?
}

/// This week's question for the circle on screen, your own answer if you've
/// given it, and whether everyone's are open yet.
struct WeekQuestion: Codable, Hashable {
    let prompt: Question
    let response: Answer?
    let revealed: Bool
}

struct QuestionAnswers: Codable {
    let prompt: Question
    let responses: [Answer]
}

/// A week in the circle journal: its question and what everyone said.
struct PastQuestion: Codable, Identifiable, Hashable {
    let id: String
    let text: String
    let weekStart: String
    let weekEnd: String
    let revealsAt: Date
    let responses: [Answer]

    var question: Question {
        Question(id: id, text: text, weekStart: weekStart, weekEnd: weekEnd, revealsAt: revealsAt)
    }
}

// MARK: - The daily question (build 85)

/// The day's question for a circle: one a day, the same for everyone.
struct DayQuestionText: Codable, Identifiable, Hashable {
    let id: String
    /// The day it was asked ("2026-11-29").
    let day: String
    let text: String
}

/// Yesterday's question, once it has revealed and has answers.
struct PreviousDayQuestion: Codable, Hashable {
    let question: DayQuestionText
    let answers: [Answer]
}

/// The circle on screen's question today: your answer if you've given it,
/// and, until it reveals, only who is still to answer, as faces. Nothing in
/// it counts anyone.
struct DayQuestion: Codable, Hashable {
    let question: DayQuestionText
    /// Yours.
    let answer: Answer?
    /// You can still answer it.
    let open: Bool
    let revealed: Bool
    /// After you've answered and before it reveals; never you. Empty can
    /// mean someone you can't see is outstanding.
    let waitingOn: [UserBrief]?
    let canNudge: Bool
    /// You nudged today (yours alone). Optional: a server before it says nothing.
    let nudged: Bool?
    /// Everyone's, in the order written, once revealed.
    let answers: [Answer]?
    let previous: PreviousDayQuestion?
}

struct QuestionCircle: Codable, Hashable {
    let id: String
    let name: String
}

/// A day's question in one of your circles: a page of that circle's book
/// (build 87; it was in your own book). Revealed, everyone's answers;
/// pending, only yours, until the day opens.
struct QuestionDay: Codable, Identifiable, Hashable {
    let circle: QuestionCircle
    let question: DayQuestionText
    let answers: [Answer]
    /// Answered by you and not yet revealed. Never from the server: made
    /// on the phone from `QuestionDaysPage.pending`.
    var pending: Bool?

    var id: String { "\(circle.id)-\(question.id)" }
    var isPending: Bool { pending == true }
}

/// A day you've answered that hasn't revealed (build 87): your own answer,
/// and nothing of anyone else's.
struct PendingQuestionDay: Codable, Hashable {
    let circle: QuestionCircle
    let question: DayQuestionText
    let answer: Answer
}

struct QuestionDaysPage: Codable {
    let days: [QuestionDay]
    /// Only on the first stretch, and only from a server since build 87.
    let pending: [PendingQuestionDay]?
    let nextCursor: String?
}

struct CircleJournalPage: Codable {
    let prompts: [PastQuestion]
    let nextCursor: String?
}

// MARK: - Letters to the circle (build 42)

/// A letter to the circle: its id and its words, which is all the server
/// ever sends of one. No author, no time, nothing to tell one from another
/// but what it says.
struct CircleLetter: Codable, Identifiable, Hashable {
    let id: String
    let body: String
}

/// What Today's letter cards are drawn from: the month being written for,
/// your own letter for it, when the month's letters open, and whether last
/// month's are out to read. Nothing in it says who else has written.
struct CircleLetterState: Codable, Hashable {
    /// "2026-11".
    let month: String
    /// Whether this month can still be written for.
    let open: Bool
    let revealsAt: Date
    /// Yours this month, sealed. Nil until you've written one.
    let letter: CircleLetter?
    let revealed: Revealed?

    /// A month of letters that has opened, for the seven days it's read.
    struct Revealed: Codable, Hashable {
        let month: String
        let revealedAt: Date
        let fadesAt: Date
        /// Yours among them, if you wrote one: how the app knows which
        /// letter to offer to delete instead of report. The list everyone
        /// gets never says.
        let letter: CircleLetter?
    }
}

/// A month's letters, opened: unsigned, in an order that says nothing.
struct OpenedLetters: Codable, Hashable {
    let month: String
    let revealedAt: Date
    let fadesAt: Date
    let letters: [CircleLetter]
}

// MARK: - Letters to your circle (build 42)

/// One letter the server shows you. A sealed envelope carries sender/date/
/// occasion and nothing of the words; an opened letter carries the body.
/// Both shapes decode into the same struct — fields the other side wouldn't
/// have are optional.
struct Letter: Codable, Identifiable, Hashable {
    let id: String
    /// Set for the recipient: whose words these are. Nil on the sender's own
    /// sent list (the server sends `recipient` instead).
    let sender: UserBrief?
    /// Set for the sender: whom the letter is for.
    let recipient: UserBrief?
    /// YYYY-MM-DD, the day the seal may be broken (UTC).
    let deliverAt: String
    let occasion: String?
    let sealed: Bool
    /// The words, only on an opened letter the recipient is reading.
    let body: String?
    /// True once a sealed letter's day has come, for the recipient's view.
    let deliverable: Bool?
    /// Set on the sender's view of each letter they wrote: true while nobody
    /// has opened it.
    let senderCanDelete: Bool?
    let createdAt: Date?
    let openedAt: Date?

    /// `deliverAt` as the start of that calendar day on the reader's own
    /// calendar, so it's shown as the day it names (build 64; read as UTC,
    /// it was the day before west of Greenwich). When it opens is the
    /// server's to say (`deliverable`).
    var deliveryDay: Date? { LocalDay.date(deliverAt) }
}

struct SentLetters: Codable {
    let letters: [Letter]
}

struct ReceivedLetters: Codable {
    let sealed: [Letter]
    let opened: [Letter]
}

// MARK: a book's month (build 90)

/// A day of a book's month, as the calendar draws it: the day's
/// photograph, if there's one the reader can still see, and in a circle's
/// book the faces of who wrote there that day. Never how many of anything.
struct MonthDay: Codable, Hashable {
    /// "2026-11-15", on the writer's (or poster's) own calendar.
    let day: String
    let photoId: String?
    let photoUrl: String?
    /// Who wrote in the circle's book that day, as the reader can read it.
    /// Nil in your own book.
    let writers: [UserBrief]?
}

/// One month of one book (`GET /me/month`, `GET /circles/{id}/month`).
/// `first` is the reader's first day in that book: the account made, or
/// the day they joined the circle. Nothing turns back past its month.
struct MonthBook: Codable, Hashable {
    let month: String
    let first: String
    let days: [MonthDay]
}
