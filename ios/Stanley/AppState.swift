import AuthenticationServices
import Foundation
import Network
import Observation

/// Everything the screens show. Main-actor isolated: every observed
/// property is written on the main thread, where SwiftUI reads it. The
/// network calls still run off it (`APIClient.send` is its own `async`), so
/// requests and JSON decoding never block the UI. Only the assignments
/// come back here. Without this, Swift 5 ran these `async` methods on a
/// background executor, and `feedItems` and the rest were written off the
/// main thread while SwiftUI read them on it: a data race.
@MainActor
@Observable
final class AppState {
    let api = APIClient()
    /// Captures taken before the network was there. Claims the day locally.
    let queue = OfflineQueue()
    /// Where the phone is, as names, with permission: a photo's place and
    /// the town for the news.
    let whereabouts = Whereabouts()

    var signedIn: Bool
    /// The circle on screen, in full: its roster, its invite code.
    var circle: CircleInfo?
    /// Every circle this person is in, in the order they joined. Up to five
    /// (build 17); Today shows one at a time.
    var circles: [CircleSummary] = []
    var feedItems: [FeedItem] = []
    /// Where Today's next page starts, or nil when everything is here
    /// (the production audit: twenty entries at a time, newest first).
    var todayCursor: String?
    /// Today has been fetched for the circle on screen. Until then an empty
    /// feed means "not here yet", not "nothing posted", so the empty page
    /// doesn't flash up at every launch and circle switch.
    var todayLoaded = false
    /// The circle's board today (build 27): everyone's note, newest first.
    var notes: [CommunityNote] = []
    var mosaic: Mosaic?
    var returned: ReturnedItem?
    /// The circle on screen's question today, and your answer to it (the
    /// weekly question of build 26 became a daily one in build 85). Nil
    /// before it's loaded, and from an older server.
    var question: DayQuestion?
    /// Every revealed day of the circles' questions, for the book (build
    /// 85), newest first, and where the next stretch starts.
    var questionDays: [QuestionDay] = []
    var questionDaysCursor: String?
    /// The circle on screen's letters (build 42): your own for this month,
    /// and whether last month's are open. Nil before it's loaded, and from
    /// a server that doesn't have them.
    var circleLetters: CircleLetterState?
    /// Today's photo, just posted: the one the quiet "Anything else about
    /// today?" slip sits under, until something's written or it's put away.
    /// Doing nothing is skipping it, and it's gone at the next launch.
    var journalOffer: String?
    /// The same photo, for the five dots under that slip (build 52). They
    /// outlast the slip (an entry kept, or "Not now"), until the next launch.
    var moodOffer: String?
    /// The marks on your days, one each (build 52), from `GET /moods`, the
    /// one place they're kept (build 65): yours alone. And whether the
    /// server keeps them at all.
    var moods: [String: Int] = [:]
    var moodsAvailable = false
    /// The server can keep a page for one person (build 52). Known from
    /// the moods route, which came with it: a build 51 server would take a
    /// page meant for one person and share it with the whole circle, so
    /// the choice isn't offered against one.
    var onePersonAvailable: Bool { moodsAvailable }
    /// The week a reflection written now would be about, with your photos
    /// from it: loaded on Sunday evenings, when the You tab asks.
    var thisWeek: ThisWeek?
    /// Your reflections, newest first, and where the next page starts.
    var reflections: [Reflection] = []
    var reflectionsCursor: String?
    /// The journal's own pages (build 45), a day each, oldest first, and
    /// what the journal is called (nil is "My Journal").
    var journalPages: [DayPage] = []
    var journalTitle: String?
    /// The photo on your journal's cover (build 53): your own newest keep.
    var journalCover: String?
    /// And a signed link to its picture (build 56).
    var journalCoverLink: String?
    /// The cover is a photo you chose yourself (build 76): nothing
    /// automatic replaces it until you put the automatic one back.
    var journalCoverChosen = false
    /// The server keeps a chosen cover and refuses a blank name (build 76).
    var journalCoverAvailable = false
    /// The server has the journal, so a page can be written. False against
    /// a server from before build 45: the pages are what's kept, and
    /// there's no page for today.
    var journalWritable = false
    /// The day the Journal widget asked for ("2026-11-14"), until the
    /// journal has gone there; nil is today's page.
    var journalDay: String?
    /// The shared journal of the circle on screen (build 51): its days,
    /// oldest first, each as spreads of two facing pages.
    var sharedDays: [SharedDay] = []
    /// The server keeps a shared journal. False against one from before
    /// build 51: there's "Mine" and nothing else.
    var sharedAvailable = false
    /// The last week of every circle's shared journal, by circle id (build
    /// 88): what the Journal's landing says has been written since you
    /// last looked. Only who wrote, never how many.
    var recentShared: [String: [SharedDay]] = [:]
    var news: [NewsArticle] = []
    /// Headlines from the town the phone is in, and that town's name. Empty
    /// without location permission.
    var nearby: [NewsArticle] = []
    var nearbyTown: String?
    var threads: [MemoryThread] = []
    /// Held has been fetched once, so an empty album is really empty.
    var memoriesLoaded = false
    /// Letters to you (build 42): sealed envelopes, then opened ones. Shown
    /// in Held in a section of its own.
    var lettersReceived = ReceivedLetters(sealed: [], opened: [])
    /// Letters you wrote (build 42): sealed status only, never the words.
    /// Shown on You so you can see what's out there, and withdraw a sealed
    /// one before the day.
    var lettersSent: [Letter] = []
    var lettersLoaded = false
    var profile: MyProfile?
    var myId: String? {
        // The offline queue shows and sends only this account's captures.
        didSet { queue.owner = myId }
    }
    var errorMessage: String?
    var flash: String?  // gentle, transient confirmation (e.g. after resting)
    var checkedCircle = false
    /// A new avatar is on its way up.
    var avatarUploading = false
    /// This account hasn't been through setup yet (`SetupView`). Kept on the
    /// phone per account, so someone who quits halfway is brought back to it.
    var setupPending = false
    /// Stanley can't be reached: no signal, or no answer. Said once, quietly,
    /// under each page's masthead (`OfflineLine`), never as an alert for
    /// something the person didn't ask for. What was on screen stays.
    var offline = false
    /// Bumped whenever what's on screen should be fetched again without
    /// anyone pulling: Stanley answers again after it couldn't be reached,
    /// or a photo's signed link ran out before it was shown. Views that keep
    /// their own copy of something (a member's page, Rested, milestones)
    /// load again on it; what this state holds is loaded here.
    var reloads = 0

    private let path = NWPathMonitor()
    /// Asks whether Stanley answers again, every few seconds, only while it
    /// doesn't.
    private var retrying: Task<Void, Never>?
    /// When signed links last ran out, so a screenful of failed photos asks
    /// for fresh ones once, not once each.
    private var lastRenewal = Date.distantPast
    /// A queued capture is on its way up. Reconnecting and Today's own pass
    /// both send what's waiting; two sends at once would post one and then
    /// strand the other as "already posted".
    private var flushing = false
    /// The next page of Today is on its way.
    private var loadingMoreToday = false
    /// The next page of reflections is on its way.
    private var loadingMoreReflections = false
    /// Today's first page, and each page after it.
    static let todayPage = 20
    /// When the sign-in was last renewed (`refreshSignInIfDue`).
    private static let signInRenewedKey = "stanley.signInRenewedAt"

    init() {
        signedIn = api.token != nil
        api.onTokenRejected { [weak self] token in
            Task { @MainActor in self?.tokenRejected(token) }
        }
        // No network at all is known before any request fails, and its
        // return is the moment to try again.
        path.pathUpdateHandler = { [weak self] path in
            let up = path.status == .satisfied
            Task { @MainActor in
                if up { await self?.checkConnection() } else { self?.lostConnection() }
            }
        }
        path.start(queue: DispatchQueue(label: "stanley.path"))
    }

    /// The server turned down our sign-in, so nothing will work until the
    /// person signs in again. Sign out now and say so once, wherever they
    /// are, rather than answer every request with an error they can't act
    /// on. On the name and circle gates there is no Settings to sign out
    /// from. Only the token we still hold counts: a late answer to a request
    /// sent before a fresh sign-in mustn't undo it.
    private func tokenRejected(_ token: String) {
        guard signedIn, api.token == token else { return }
        signOut()
        errorMessage = APIError.signedOut.errorDescription
    }

    /// Show an error — unless the "error" is the person changing their mind.
    ///
    /// A cancellation is not a failure. `URLError.cancelled` in particular
    /// localizes to the bare word "cancelled", which is how a raw lowercase
    /// alert was reaching the screen whenever a sheet was dismissed mid-request
    /// or a `.task` was torn down on disappear. Nothing to tell anyone.
    func surface(_ error: Error) {
        guard !AppState.isCancellation(error) else { return }
        // `tokenRejected` has already signed out and said why, once. The
        // other requests that fail the same way have nothing to add, and
        // neither does one that left after the sign-out with no token at all.
        if case APIError.signedOut = error { return }
        if case APIError.status(401) = error, !signedIn { return }
        if isOffline(error) { lostConnection() }
        errorMessage = AppState.words(for: error)
    }

    /// A page couldn't load. Without a connection that isn't news to tell
    /// anyone in an alert, once per request, on every tab: it's said under
    /// the masthead, what was showing stays, and it all loads again by itself
    /// when Stanley answers (`checkConnection`). Anything else is said as
    /// usual. Something the person did (a story, a like) still says it
    /// didn't go through, through `surface`.
    func missed(_ error: Error) {
        if isOffline(error) {
            lostConnection()
        } else {
            surface(error)
        }
    }

    /// Stanley is out of reach. Ask again every few seconds until it
    /// answers; that also covers a network that's up while the server
    /// isn't, which no path change would announce.
    func lostConnection() {
        guard !offline else { return }
        offline = true
        Trail.note(.wentOffline)
        guard retrying == nil else { return }
        // Never cancelled from outside: the pass that finds Stanley again
        // runs inside this task, and cancelling it would cancel the very
        // requests that reload the page. It ends by itself once answered.
        retrying = Task { [weak self] in
            repeat {
                try? await Task.sleep(for: .seconds(8))
                await self?.checkConnection()
            } while self?.offline == true
            self?.retrying = nil
        }
    }

    /// Does Stanley answer? If it does after it didn't, everything on
    /// screen loads again and anything waiting goes up, with nothing to
    /// pull or tap. Also asked when the network comes back and when the app
    /// comes to the front.
    func checkConnection() async {
        guard offline else { return }
        do {
            let _: Empty = try await api.send("GET", "/health")
        } catch {
            return
        }
        guard offline else { return }
        offline = false
        Trail.note(.cameBack)
        // Before the circle is known, the launch's own pass does it all
        // (`RootView`), as soon as this is false.
        guard signedIn, checkedCircle else { return }
        await reloadEverything()
        if news.isEmpty { await loadNews() }
        await flushPendingCapture()
    }

    /// A photo's signed link ran out before the photo was shown: links last
    /// fifteen minutes (§9), and a page left open longer still holds the
    /// old ones. Fetch everything this state holds again, which signs every
    /// link afresh, at most once every half minute however many photos ask.
    func linksExpired() {
        guard signedIn, checkedCircle, !offline,
              Date.now.timeIntervalSince(lastRenewal) > 30 else { return }
        lastRenewal = .now
        Trail.note(.renewedLinks)
        Task { await reloadEverything() }
    }

    /// Today, the circle's faces, Held and the profile, fetched again; then
    /// everything that keeps its own copy is told to.
    ///
    /// All at once (build 79): they were one after another, about eight
    /// round trips, three or four seconds from India. The circle on screen
    /// is already known by now, so nothing here waits on another.
    private func reloadEverything() async {
        lastRenewal = .now
        async let circle: Void = loadCircle()
        async let today: Void = refreshToday()
        async let question: Void = loadQuestion()
        async let letters: Void = loadCircleLetters()
        async let kept: Void = refreshMemories()
        async let profile: Void = loadProfile()
        // The journal's cover link runs out with the rest (build 56).
        async let journal: Void = journalWritable ? loadJournal() : ()
        _ = await (circle, today, question, letters, kept, profile, journal)
        reloads += 1
    }

    /// When the app went to the background, for renewing links ahead of time.
    @ObservationIgnored private var leftAt: Date?

    func wentToBackground() { leftAt = .now }

    /// Back to the front (build 79). Away longer than the links last, every
    /// photo on screen would be refused on its first try and then wait for a
    /// renewal; renew now instead, before anything asks. Photos already on
    /// the phone (`PhotoDisk`) need no link at all. Returns whether it did.
    func cameBack() async -> Bool {
        defer { leftAt = nil }
        guard let leftAt, Date.now.timeIntervalSince(leftAt) > Self.linkLife,
              signedIn, checkedCircle, !offline else { return false }
        Trail.note(.renewedLinks)
        await reloadEverything()
        return true
    }

    /// How long a signed link lasts on the server (§9), less a minute.
    /// `STANLEY_LINK_LIFE` (seconds) shortens it in a Debug build, to see a
    /// return renew without waiting a quarter of an hour.
    static let linkLife: TimeInterval = {
        #if DEBUG
        if let s = ProcessInfo.processInfo.environment["STANLEY_LINK_LIFE"], let t = TimeInterval(s) { return t }
        #endif
        return 14 * 60
    }()

    /// Every error in Stanley's voice. The system's own descriptions ("The
    /// Internet connection appears to be offline.", "The data couldn't be
    /// read because it isn't in the correct format.") never reach the screen.
    nonisolated static func words(for error: Error) -> String {
        switch error {
        case let api as APIError: return api.errorDescription ?? APIError.words(forStatus: 0)
        case is URLError: return APIError.unreachable
        case is DecodingError: return "Something didn't load right. Try again in a moment."
        case is ASAuthorizationError: return APIError.appleSignInFailed
        default: return "Something went wrong. Try again in a moment."
        }
    }

    /// True for every flavour of "the user backed out" we can be handed.
    nonisolated static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let urlError = error as? URLError, urlError.code == .cancelled { return true }
        if let authError = error as? ASAuthorizationError, authError.code == .canceled { return true }
        let ns = error as NSError
        switch (ns.domain, ns.code) {
        // Sheets, pickers and share sheets dismissed by the person.
        case (NSCocoaErrorDomain, NSUserCancelledError): return true
        // PHPhotosError.userCancelled, and the Photos picker's own cancel.
        case ("PHPhotosErrorDomain", 3072): return true
        case (ASAuthorizationError.errorDomain, ASAuthorizationError.canceled.rawValue): return true
        case (NSURLErrorDomain, NSURLErrorCancelled): return true
        default: return false
        }
    }

    /// Setup comes before the circle gate for a new account, and for anyone
    /// we have no name for. Apple hands over a name only on the very first
    /// authorization, and only if the person agrees to share it. Decline,
    /// and we genuinely do not know what to call them.
    var needsSetup: Bool {
        if setupPending { return true }
        guard let profile else { return false }
        return (profile.displayName ?? "").trimmingCharacters(in: .whitespaces).isEmpty
    }

    private static func setupKey(_ userId: String) -> String { "stanley.setupPending.\(userId)" }
    /// The circle last on screen, per account, so the app opens where it was.
    private static func circleKey(_ userId: String) -> String { "stanley.activeCircle.\(userId)" }

    /// Setup is done, or was finished from its last step.
    func finishSetup() {
        if let myId { UserDefaults.standard.removeObject(forKey: Self.setupKey(myId)) }
        setupPending = false
    }

    // MARK: auth & circle

    /// Sign in with Apple: exchange Apple's identity token for a Stanley JWT.
    func appleSignIn(identityToken: String, name: String?) async {
        do {
            var body: [String: Any?] = ["identity_token": identityToken]
            if let name, !name.isEmpty { body["name"] = name }
            let auth: AuthResponse = try await api.send("POST", "/auth/apple", json: body)
            await startSession(auth)
        } catch {
            surface(error)
        }
    }

    func devSignIn(name: String) async {
        do {
            let auth: AuthResponse = try await api.send(
                "POST", "/auth/dev", json: ["display_name": name]
            )
            await startSession(auth)
        } catch {
            surface(error)
        }
    }

    /// A new account is marked for setup before anything else happens, so
    /// quitting right after signing in still brings setup back. The profile
    /// loads before the circle, because setup reads the name.
    private func startSession(_ auth: AuthResponse) async {
        if auth.newAccount == true {
            UserDefaults.standard.set(true, forKey: Self.setupKey(auth.user.id))
        }
        api.token = auth.token
        UserDefaults.standard.set(Date.now, forKey: Self.signInRenewedKey)
        // Signing in agrees to the Privacy Policy as it stands (Welcome
        // says so), so its notice has nothing to tell (build 70).
        PolicyNotice.acknowledge()
        myId = auth.user.id
        setupPending = UserDefaults.standard.bool(forKey: Self.setupKey(auth.user.id))
        signedIn = true
        Trail.note(.signedIn)
        await loadProfile()
        await loadCircle()
        // If this phone already allows notifications, its token now belongs
        // to this account.
        await Push.shared.refresh()
    }

    /// Keep a sign-in that's in use from running out (the production audit).
    /// A token lasts thirty days; once a day, while the app is open and
    /// Stanley answers, it's traded for a fresh one, so someone who opens
    /// Stanley at least once a month is never signed out by the calendar.
    /// A phone left unopened for a month still is, and signs in again. A
    /// token the server refuses signs out as any refused request does
    /// (`tokenRejected`); any other failure waits for tomorrow.
    func refreshSignInIfDue() async {
        guard signedIn, !offline, api.token != nil else { return }
        let last = UserDefaults.standard.object(forKey: Self.signInRenewedKey) as? Date ?? .distantPast
        guard Date.now.timeIntervalSince(last) > 24 * 60 * 60 else { return }
        struct Renewed: Decodable { let token: String }
        do {
            let renewed: Renewed = try await api.send("POST", "/auth/refresh")
            guard signedIn else { return }
            api.token = renewed.token
            UserDefaults.standard.set(Date.now, forKey: Self.signInRenewedKey)
            Trail.note(.refreshedSignIn)
        } catch {
            // Refused: already signed out by `tokenRejected`. Otherwise,
            // tomorrow's open tries again.
        }
    }

    func signOut() {
        Trail.note(.signedOut)
        // This phone stops hearing from this account: the token goes, under
        // the sign-in that registered it, before that sign-in is dropped.
        if let push = Push.shared.token, let auth = api.token {
            let api = self.api
            Task.detached {
                let _: Empty? = try? await api.send(
                    "DELETE", "/me/push-token", json: ["token": push],
                    headers: ["Authorization": "Bearer \(auth)"]
                )
            }
        }
        api.token = nil
        api.circleId = nil
        signedIn = false
        setupPending = false
        avatarUploading = false
        circle = nil
        circles = []
        checkedCircle = false
        feedItems = []
        todayCursor = nil
        todayLoaded = false
        notes = []
        mosaic = nil
        returned = nil
        question = nil
        circleLetters = nil
        journalOffer = nil
        moodOffer = nil
        moods = [:]
        moodsAvailable = false
        thisWeek = nil
        reflections = []
        reflectionsCursor = nil
        questionDays = []
        questionDaysCursor = nil
        journalPages = []
        journalTitle = nil
        journalCover = nil
        journalCoverLink = nil
        journalCoverChosen = false
        journalCoverAvailable = false
        journalWritable = false
        journalDay = nil
        sharedDays = []
        sharedAvailable = false
        // The landing's "while you were away" (build 88): another person
        // signing in here mustn't be told of the last one's pages.
        recentShared = [:]
        loadedAt["recentShared"] = nil
        news = []
        nearby = []
        nearbyTown = nil
        threads = []
        memoriesLoaded = false
        // Letters to and from this account (build 77: they outlived a
        // sign-out, and the next account's book took the opened ones as
        // its own pages).
        lettersReceived = ReceivedLetters(sealed: [], opened: [])
        lettersSent = []
        lettersLoaded = false
        journalBanner = nil
        journalPageAsked = nil
        errorMessage = nil
        flash = nil
        // What's kept in memory beside the state: the book laid out from
        // this account's pages, and the photos it was shown.
        BookBuilder.forget()
        PhotoMemory.forget()
        liked.forgetAll()
        held.forgetAll()
        profile = nil
        myId = nil
    }

    /// Which circles this person is in, and the one on screen in full. The
    /// one on screen is the one they last chose, while they're still in it,
    /// else the first they joined.
    /// `unlessWithin`: a load that only might be needed (a view appearing,
    /// a renewal's ripple) joins one on its way, or does nothing if one
    /// finished that recently (build 79). Left out, it always loads.
    func loadCircle(unlessWithin fresh: TimeInterval? = nil) async {
        await once("circle", unlessWithin: fresh) { await self.fetchLoadCircle() }
    }

    private func fetchLoadCircle() async {
        // Unanswered isn't answered: without a connection, nobody has been
        // told they have no circle, and the gate is for people who don't.
        // Launched offline, the app waits for Stanley instead (`RootView`).
        var answered = true
        defer { if answered { checkedCircle = true } }
        do {
            let list: CirclesResponse
            do {
                list = try await api.send("GET", "/circles")
            } catch APIError.status(404) {
                // A server from before multiple circles: the one it knows.
                api.circleId = nil
                let only: CircleInfo = try await api.send("GET", "/circles/mine")
                circle = only
                circles = [CircleSummary(id: only.id, name: only.name, isCreator: only.isCreator ?? false)]
                return
            }
            circles = list.circles
            guard let first = circles.first else {
                circle = nil
                api.circleId = nil
                return
            }
            queue.adopt(into: first.id)
            // Whose saved choice it is: at launch the profile is fetched
            // beside the circles (build 79), so wait for it if it's out.
            if myId == nil, let profile = profileLoading { await profile.value }
            let chosen = myId.flatMap { UserDefaults.standard.string(forKey: Self.circleKey($0)) }
            api.circleId = (circles.first { $0.id == chosen } ?? first).id
            circle = try await api.send("GET", "/circles/mine") as CircleInfo
        } catch APIError.server(code: "no_circle", status: _) {
            circle = nil
            circles = []
            api.circleId = nil
        } catch let error where isOffline(error) || AppState.isCancellation(error) {
            // A launch pass cut short (its view gave way to the offline
            // page) hasn't heard either.
            answered = false
            if isOffline(error) { lostConnection() }
        } catch {
            surface(error)
        }
    }

    /// This phone's APNs token, for the notices this person has turned on.
    /// Sent on every launch that has one; the server keeps one row per token.
    func sendPushToken(_ token: String) async {
        guard signedIn else { return }
        let _: Empty? = try? await api.send(
            "POST", "/me/push-token", json: ["token": token, "environment": Push.environment]
        )
    }

    /// The organizer renames the circle on screen.
    func renameCircle(_ name: String) async -> Bool {
        guard let circle else { return false }
        do {
            let _: Empty = try await api.send("PATCH", "/circles/\(circle.id)", json: ["name": name])
            await loadCircle()
            return true
        } catch {
            surface(error)
            return false
        }
    }

    /// Show another of this person's circles. Today empties at once, so the
    /// last circle's photos never sit under the new circle's name.
    func switchCircle(to id: String) async {
        if let myId { UserDefaults.standard.set(id, forKey: Self.circleKey(myId)) }
        guard id != circle?.id else { return }
        api.circleId = id
        Trail.note(.switchedCircle)
        feedItems = []
        todayCursor = nil
        todayLoaded = false
        notes = []
        mosaic = nil
        question = nil
        circleLetters = nil
        journalOffer = nil
        moodOffer = nil
        sharedDays = []
        await loadCircle()
        await refreshToday()
        await loadQuestion()
        await loadCircleLetters()
        await loadShared()
    }

    /// The circle on screen is gone (left, or removed, on another phone).
    /// Back to one they're in, or the gate if there's none.
    private func lostCircle() async {
        if let myId { UserDefaults.standard.removeObject(forKey: Self.circleKey(myId)) }
        feedItems = []
        todayCursor = nil
        todayLoaded = false
        notes = []
        mosaic = nil
        question = nil
        circleLetters = nil
        journalOffer = nil
        moodOffer = nil
        await loadCircle()
    }

    /// Start a circle, and show it.
    func createCircle(name: String) async -> Bool {
        do {
            let made: CircleInfo = try await api.send("POST", "/circles", json: ["name": name])
            Trail.note(.startedCircle)
            await switchCircle(to: made.id)
            return true
        } catch {
            surface(error)
            return false
        }
    }

    /// Join a circle by its code, and show it.
    func joinCircle(code: String) async -> Bool {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "That invite code doesn't look right."
            return false
        }
        do {
            let joined: CircleInfo = try await api.send("POST", "/circles/join", json: ["code": trimmed])
            Trail.note(.joinedCircle)
            await switchCircle(to: joined.id)
            return true
        } catch APIError.status(404) {
            // No circle has this code — mistyped, or rotated since it was shared.
            errorMessage = "That invite code doesn't look right."
        } catch {
            surface(error)
        }
        return false
    }

    var inviteCode: String? {
        guard let circle, let token = circle.inviteToken else { return nil }
        return token
    }

    // MARK: surfaces

    /// Today, fetched again. Asks for everything already showing in one
    /// request (at least a page, at most the server's 200), so a like or a
    /// story deep in an evening's scrolling refreshes the page it's on
    /// instead of folding Today back to its first twenty.
    func refreshToday() async {
        let asked = api.circleId
        let since = Date()
        let wanted = min(max(Self.todayPage, feedItems.count), 200)
        do {
            // Returned beside Today, not after it (build 79).
            async let returnedAsk: ReturnedResponse = api.send(
                "GET", "/feed/returned", query: ["tz": TimeZone.current.identifier]
            )
            let response: TodayResponse = try await api.send(
                "GET", "/feed/today", query: ["limit": String(wanted)]
            )
            // Switched circles while this was on its way: it's the old one's.
            guard api.circleId == asked else { _ = try? await returnedAsk; return }
            feedItems = response.items
            forgetTapsBefore(since)
            todayCursor = response.nextCursor
            todayLoaded = true
            notes = response.notes ?? response.note.map { [$0] } ?? []
            mosaic = response.mosaic
            let returnedResponse = try await returnedAsk
            returned = returnedResponse.item
        } catch APIError.server(code: "not_in_circle", status: _) {
            await lostCircle()
            if circle != nil { await refreshToday() }
        } catch {
            missed(error)
        }
    }

    /// The next page of Today, when the end of what's showing comes into
    /// view. Only ever one on its way; an answer that arrives after a
    /// refresh or a circle switch has replaced the pages is dropped.
    func loadMoreToday() async {
        guard let cursor = todayCursor, !loadingMoreToday else { return }
        loadingMoreToday = true
        defer { loadingMoreToday = false }
        let asked = api.circleId
        do {
            let response: TodayResponse = try await api.send(
                "GET", "/feed/today", query: ["limit": String(Self.todayPage), "cursor": cursor]
            )
            guard api.circleId == asked, todayCursor == cursor else { return }
            let showing = Set(feedItems.map(\.id))
            feedItems += response.items.filter { !showing.contains($0.id) }
            todayCursor = response.nextCursor
            Trail.note(.loadedMoreToday)
        } catch {
            missed(error)
        }
    }

    /// The World Today. A failure here is never surfaced, because the news
    /// is a convenience, not part of the circle. This loads when the World
    /// tab appears and on pull, so headlines don't shift under someone
    /// reading them. The national stories don't wait for a location fix:
    /// they load for the country the phone was last found in, and again only
    /// if this fix finds it somewhere else.
    func loadNews() async {
        let assumed = whereabouts.foundCountry
        async let national: Void = loadNational(country: assumed)
        async let local: Void = loadNearby()
        _ = await (national, local)
        if let found = whereabouts.foundCountry, found != (assumed ?? "US") {
            await loadNational(country: found)
        }
    }

    /// PBS for a phone in the US, BBC World elsewhere. Without a country (no
    /// location permission, or no fix yet) the server assumes the US, where
    /// the pilot is.
    private func loadNational(country: String?) async {
        var headers: [String: String] = [:]
        if let country { headers["X-Stanley-Country"] = country }
        do {
            news = try await api.send("GET", "/news/today", headers: headers)
        } catch {
            // Keep whatever was showing.
        }
    }

    /// The town's headlines. Only the town's name and country go to the
    /// server, in headers so they never reach an access log, and the town is
    /// percent-encoded because a header is ASCII and a town may not be.
    private func loadNearby() async {
        guard whereabouts.allowed else {
            nearby = []
            nearbyTown = nil
            return
        }
        guard let here = await whereabouts.here(), let town = here.town else { return }
        let ascii = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        var headers = ["X-Stanley-Town": town.addingPercentEncoding(withAllowedCharacters: ascii) ?? ""]
        if let country = here.country { headers["X-Stanley-Country"] = country }
        do {
            nearby = try await api.send("GET", "/news/nearby", headers: headers)
            nearbyTown = here.townName
        } catch {
            // Keep whatever was showing.
        }
    }

    /// Your note on the board today, if you've written one.
    var myNote: CommunityNote? { notes.first(where: isMine) }

    func isMine(_ note: CommunityNote) -> Bool { myId != nil && note.author.id == myId }

    /// Pin your note to the board, or change it. True once it's up.
    @discardableResult
    func setNote(_ text: String) async -> Bool {
        guard let circle else { return false }
        do {
            do {
                let _: CommunityNote = try await api.send(
                    "PUT", "/circles/\(circle.id)/notes/mine", json: ["text": text, "tz": TimeZone.current.identifier]
                )
            } catch APIError.status(404) {
                // A server from before the board: its one note.
                let _: CommunityNote = try await api.send(
                    "PUT", "/circles/\(circle.id)/note", json: ["text": text]
                )
            }
            Trail.note(.leftNote)
            await loadNotes()
            return true
        } catch {
            surface(error)
            return false
        }
    }

    /// Take your note off the board.
    func deleteNote() async {
        guard let circle else { return }
        do {
            let _: Empty = try await api.send("DELETE", "/circles/\(circle.id)/notes/mine")
            notes.removeAll(where: isMine)
        } catch {
            surface(error)
        }
    }

    /// The board again, on its own: after writing, and when every note is
    /// opened to read. A server before the board has no such list, and
    /// Today's own refresh brings its one note instead.
    func loadNotes() async {
        guard let circleId = circle?.id else { return }
        struct Board: Decodable { let notes: [CommunityNote] }
        do {
            let board: Board = try await api.send("GET", "/circles/\(circleId)/notes")
            guard circle?.id == circleId else { return }
            notes = board.notes
        } catch APIError.status(404) {
            await refreshToday()
        } catch {
            missed(error)
        }
    }

    /// `unlessWithin`: a load that only might be needed (a view appearing,
    /// a renewal's ripple) joins one on its way, or does nothing if one
    /// finished that recently (build 79). Left out, it always loads.
    func refreshMemories(unlessWithin fresh: TimeInterval? = nil) async {
        await once("memories", unlessWithin: fresh) { await self.fetchRefreshMemories() }
    }

    private func fetchRefreshMemories() async {
        // Held and the letters at once (build 79; the letters waited).
        async let letters: Void = refreshLetters()
        do {
            let response: MemoriesResponse = try await api.send("GET", "/me/anchored")
            threads = response.threads
            memoriesLoaded = true
        } catch {
            missed(error)
        }
        await letters
    }

    // MARK: letters (build 42)

    func refreshLetters() async {
        async let received: ReceivedLetters = api.send("GET", "/me/letters/received")
        async let sent: SentLetters = api.send("GET", "/me/letters/sent")
        do {
            let (r, s) = try await (received, sent)
            lettersReceived = r
            lettersSent = s.letters
            lettersLoaded = true
        } catch {
            missed(error)
        }
    }

    @discardableResult
    func sendLetter(recipientId: String, body: String, occasion: String?, deliverAt: Date) async -> Bool {
        // The day picked, on the phone's calendar, and the zone it's in, so
        // the server's "at least a week" is from the sender's today (build 64).
        let payload: [String: Any?] = [
            "recipient_id": recipientId,
            "body": body,
            "occasion": occasion?.isEmpty == true ? nil : occasion,
            "deliver_at": LocalDay.text(of: deliverAt),
            "tz": TimeZone.current.identifier,
        ]
        do {
            let _: Letter = try await api.send("POST", "/me/letters/send", json: payload)
            await refreshLetters()
            sentToSomeone()
            return true
        } catch {
            surface(error)
            return false
        }
    }

    /// Break the seal on a letter you've been sent. Returns the opened
    /// letter on success, or nil (an alert is already up).
    func openLetter(_ letterId: String) async -> Letter? {
        do {
            let opened: Letter = try await api.send("POST", "/me/letters/\(letterId)/open")
            await refreshLetters()
            return opened
        } catch {
            surface(error)
            return nil
        }
    }

    func deleteLetter(_ letterId: String) async {
        do {
            let _: Empty = try await api.send("DELETE", "/me/letters/\(letterId)")
            await refreshLetters()
        } catch {
            surface(error)
        }
    }

    // MARK: profile

    @ObservationIgnored private var profileLoading: Task<Void, Never>?

    func loadProfile() async {
        let task = Task { @MainActor in await self.fetchProfile() }
        profileLoading = task
        await task.value
        if profileLoading == task { profileLoading = nil }
    }

    private func fetchProfile() async {
        do {
            profile = try await api.send("GET", "/me") as MyProfile
            myId = profile?.id
            if let myId {
                setupPending = UserDefaults.standard.bool(forKey: Self.setupKey(myId))
            }
        } catch {
            missed(error)
        }
    }

    func uploadAvatar(jpeg: Data) async {
        avatarUploading = true
        defer { avatarUploading = false }
        do {
            _ = try await api.uploadAvatar(jpeg: jpeg)
            await loadProfile()
            await loadCircle()  // so the roster shows the new face
        } catch {
            surface(error)
        }
    }

    func updateProfile(displayName: String, username: String, bio: String) async -> Bool {
        var body: [String: Any?] = ["display_name": displayName, "bio": bio]
        if !username.isEmpty {
            body["username"] = username
        }
        do {
            profile = try await api.send("PATCH", "/me/profile", json: body) as MyProfile
            return true
        } catch {
            surface(error)
            return false
        }
    }

    /// Change only the fields given; the server leaves the rest as they are.
    /// Setup saves one step at a time this way.
    func patchProfile(_ fields: [String: Any?]) async -> Bool {
        do {
            profile = try await api.send("PATCH", "/me/profile", json: fields) as MyProfile
            return true
        } catch {
            surface(error)
            return false
        }
    }

    func loadMember(_ memberId: String) async throws -> MemberProfile {
        try await api.send("GET", "/members/\(memberId)")
    }

    /// Real-time username availability for the edit sheet. Nil on network
    /// trouble — the caller treats that as "unknown", never as a block; the
    /// server re-validates on save regardless.
    func checkUsername(_ candidate: String) async -> UsernameCheck? {
        // As a query item, not part of the path: `send` builds the path with
        // `appending(path:)`, which encoded a "?u=" into the path itself, so
        // the server answered 404 and this check never ran.
        try? await api.send("GET", "/me/username_check", query: ["u": candidate])
    }

    // MARK: gestures

    /// The capture waiting for signal in the circle on screen.
    var pendingHere: PendingCapture? { queue.pending(in: circle?.id) }

    /// The circle on screen has a capture waiting: its day is spoken for.
    var holdsTheDay: Bool { pendingHere != nil }

    /// Today's photo in the circle on screen, when it's already posted: the
    /// day is spent, and the capture sheet says so before anyone frames a
    /// photo the server would refuse. Only a photo still in Today counts, so
    /// one deleted with its redo unspent leaves the day open, as it is. (A
    /// redo already spent can't be seen from here; the server's refusal
    /// says the same words.)
    var sharedToday: Photo? {
        guard let myId else { return nil }
        let photos = feedItems.flatMap { item in item.photo.map { [$0] } ?? item.photos ?? [] }
        return photos.first { $0.owner.id == myId && Calendar.current.isDateInToday($0.takenAt) }
    }

    /// Who the people a story mentions are, in the circle on screen, and
    /// their tones (`Mentions.swift`).
    var mentions: MentionDirectory { MentionDirectory(circle: circle) }
    /// The people a story being written could mention, shown above the
    /// keyboard by whatever screen holds the story's field.
    let mentionOffer = MentionOffer()
    /// Taps on the tab already showing, for its page to scroll to its top or
    /// refresh (`TabTaps.swift`).
    let tabTaps = TabTaps()
    /// Bumped when the home screen widget asks for Today (build 40).
    var todayAsked = 0
    /// Bumped when the journal should go to a page: today's, each time
    /// the tab is come to; `journalDay`'s, when its widget asks.
    var journalAsked = 0

    /// Post today's photo. The entry when it's up; nil when there was no
    /// signal and it's kept on the phone to go up later. `more` is the rest
    /// of the day's photos chosen with it (build 94): only kept with it for
    /// later here; while there's signal the capture sheet adds them itself,
    /// so it can hold on to any that don't go.
    @discardableResult
    func capture(
        jpeg: Data, caption: String?, location: String?, tagged: [String], more: [Data] = []
    ) async throws -> Photo? {
        let circleId = circle?.id
        // The day is already spoken for by something waiting to go up. The
        // law holds offline too, so this is refused here, not at the server.
        if queue.isHoldingTheDay(in: circleId) {
            throw APIError.message("Your photo for today is still waiting to upload.")
        }
        do {
            let posted = try await api.uploadPhoto(
                jpeg: jpeg, caption: caption, location: location, tagged: tagged,
                circleId: circleId
            )
            Trail.note(.postedPhoto)
            // Only a photo posted now, never one sent later from the queue:
            // by then the moment to ask has passed.
            journalOffer = posted.id
            moodOffer = posted.id
            // In Today at once (build 77), so the sheet can close as soon as
            // the upload's done; a fresh Today, grouping it into a moment if
            // it belongs in one, follows without anyone waiting on it.
            if circle?.id == circleId, !feedItems.contains(where: { $0.photo?.id == posted.id }) {
                feedItems.insert(FeedItem(kind: "photo", photo: posted, location: nil, members: nil, photos: nil), at: 0)
            }
            Task { await refreshToday() }
            return posted
        } catch APIError.server(code: "not_in_circle", status: let status) {
            await lostCircle()
            throw APIError.server(code: "not_in_circle", status: status)
        } catch {
            guard isOffline(error) else {
                // The server answered and failed (it rolls the request back,
                // so the day is untouched). A refusal with a reason keeps it.
                if let api = error as? APIError, case .status(let status) = api, status >= 500 {
                    throw APIError.message(APIError.photoNotPosted)
                }
                throw error
            }
            // No signal: keep the moment, claim the day, send it later.
            queue.enqueue(
                jpeg: jpeg, caption: caption, location: location, tagged: tagged,
                circleId: circleId, more: more
            )
            Trail.note(.keptPhotoForLater)
            flash = "Saved. It'll go up when you're back online."
            return nil
        }
    }

    /// Try the waiting captures again, each to the circle it was taken for.
    /// Safe to call often — it no-ops unless something is actually pending
    /// and still sendable.
    func flushPendingCapture() async {
        guard !flushing else { return }
        flushing = true
        defer { flushing = false }
        var sent = false
        var short = false
        for item in queue.mine where item.rejection == nil {
            guard let jpeg = queue.jpeg(item) else { continue }
            do {
                let posted = try await api.uploadPhoto(
                    jpeg: jpeg, caption: item.caption, location: item.location, tagged: item.tagged,
                    filter: item.filter, circleId: item.circleId
                )
                // The rest of the day's photos join it, in order. They were
                // chosen from the library, so one that doesn't go is still
                // there to add by hand; the entry is up either way.
                for extra in queue.extraJPEGs(item) {
                    do {
                        _ = try await api.addImage(to: posted.id, jpeg: extra, circleId: item.circleId)
                    } catch {
                        short = true
                        break
                    }
                }
                queue.clear(item)
                sent = true
            } catch let error as APIError {
                // The server refused the slot - another device got there
                // first, or the circle is gone. Strand it honestly rather than
                // retrying forever.
                if case .server(let code, _) = error {
                    switch code {
                    case "slot_used", "too_soon":
                        queue.markRejected(item, "Today's photo was already posted from another device.")
                    case "not_in_circle":
                        queue.markRejected(item, "You're no longer in the circle this was for.")
                    case "words_not_allowed":
                        // Its caption or place won't ever go up as written.
                        queue.markRejected(item, APIError.wordsNotAllowed)
                    default:
                        // A pause (slow_down) or a passing failure: it
                        // waits for the next try.
                        break
                    }
                }
            } catch {
                // Still offline. Keep waiting; nothing to tell the user.
                break
            }
        }
        if sent {
            flash = short
                ? "Your photo went up, but not the rest. They're still in your library."
                : "Your photo went up."
            await refreshToday()
        }
    }

    // MARK: writing things down (build 26)
    //
    // Three kinds, none counted and none notified: a private entry on your
    // own photo, your reflection on the week, and the circle's question of
    // the week, sealed until Saturday and then read together.

    /// The circle on screen's question today. Loaded when Today is, on a
    /// switch of circle, when the day turns and when the app comes back.
    func loadQuestion() async {
        guard let circleId = circle?.id else {
            question = nil
            return
        }
        do {
            let loaded: DayQuestion = try await api.send(
                "GET", "/circles/\(circleId)/question", query: ["tz": TimeZone.current.identifier]
            )
            guard circle?.id == circleId else { return }
            question = loaded
        } catch APIError.status(404) {
            // A server from before the daily question.
            question = nil
        } catch {
            // Keep what was showing; Today says if it's offline.
        }
    }

    /// Answer today's question, once. True when it's in; the words stay
    /// in the field otherwise, with the reason said.
    func answerQuestion(_ text: String) async -> Bool {
        guard let circleId = circle?.id else { return false }
        do {
            let answered: DayQuestion = try await api.send(
                "POST", "/circles/\(circleId)/question/answer",
                json: ["body": text, "tz": TimeZone.current.identifier]
            )
            Trail.note(.answeredQuestion)
            if circle?.id == circleId { question = answered }
            // The day's page in the circle's book: yours, waiting, or the
            // whole day if yours was the last answer (build 87).
            Task { await freshenQuestionDays() }
            return true
        } catch {
            surface(error)
            // Already answered (on another phone), or closed: show it as it is.
            if case APIError.server = error { await loadQuestion() }
            return false
        }
    }

    /// A nudge to those who haven't answered: once a day, and it never says
    /// to how many. True once it's sent.
    func nudge() async -> Bool {
        guard let circleId = circle?.id else { return false }
        do {
            let nudged: DayQuestion = try await api.send(
                "POST", "/circles/\(circleId)/question/nudge", json: ["tz": TimeZone.current.identifier]
            )
            Trail.note(.nudged)
            if circle?.id == circleId { question = nudged }
            return true
        } catch {
            surface(error)
            if case APIError.server = error { await loadQuestion() }
            return false
        }
    }

    /// A notice about the day's question was tapped: Today, in that circle.
    func openQuestion(circleId: String) async {
        if circles.contains(where: { $0.id == circleId }), circle?.id != circleId {
            await switchCircle(to: circleId)
        }
        todayAsked += 1
    }

    /// The question days in your circles' books, from the newest: the
    /// revealed ones, and before them those you've answered that haven't
    /// opened, with only your answer (build 87).
    func loadQuestionDays() async {
        do {
            let page: QuestionDaysPage = try await api.send("GET", "/me/questions", query: ["limit": "50"])
            questionDays = Shelf.questionDays(page)
            questionDaysCursor = page.nextCursor
        } catch APIError.status(404) {
            questionDays = []
            questionDaysCursor = nil
        } catch {
            missed(error)
        }
    }

    /// The newest stretch again, the older days already here kept: after
    /// an answer, a day that was waiting may have opened.
    func freshenQuestionDays() async {
        guard questionDaysCursor != nil || !questionDays.isEmpty else { return await loadQuestionDays() }
        do {
            let page: QuestionDaysPage = try await api.send("GET", "/me/questions", query: ["limit": "50"])
            let fresh = Shelf.questionDays(page)
            let ids = Set(fresh.map(\.id))
            questionDays = fresh + questionDays.filter { !$0.isPending && !ids.contains($0.id) }
        } catch {
            missed(error)
        }
    }

    func loadMoreQuestionDays() async {
        guard let cursor = questionDaysCursor else { return }
        do {
            let page: QuestionDaysPage = try await api.send(
                "GET", "/me/questions", query: ["cursor": cursor, "limit": "50"]
            )
            guard questionDaysCursor == cursor else { return }
            let showing = Set(questionDays.map(\.id))
            questionDays += page.days.filter { !showing.contains($0.id) }
            questionDaysCursor = page.nextCursor
        } catch {
            missed(error)
        }
    }

    /// Every revealed day, not only the newest stretch: the book has a
    /// page for each.
    func loadAllQuestionDays(unlessWithin fresh: TimeInterval? = nil) async {
        await once("questionDays", unlessWithin: fresh) { await self.fetchLoadAllQuestionDays() }
    }

    private func fetchLoadAllQuestionDays() async {
        await loadQuestionDays()
        for _ in 0..<20 where questionDaysCursor != nil {
            await loadMoreQuestionDays()
        }
    }

    // MARK: letters to the circle (build 42)
    //
    // One unsigned letter each a month, sealed until the month is over and
    // then read together for seven days. The server never says whose a
    // letter is; the app knows its own person's only from asking for it.

    /// Your letter this month and whether last month's are open. Loaded
    /// with Today, like the question.
    func loadCircleLetters() async {
        guard let circleId = circle?.id else {
            circleLetters = nil
            return
        }
        do {
            let loaded: CircleLetterState = try await api.send(
                "GET", "/circles/\(circleId)/letters/mine", query: ["tz": TimeZone.current.identifier]
            )
            guard circle?.id == circleId else { return }
            circleLetters = loaded
        } catch APIError.status(404) {
            // A server from before the letters.
            circleLetters = nil
        } catch {
            // Keep what was showing; Today says if it's offline.
        }
    }

    /// Seal this month's letter, or change it. True once the server has it;
    /// otherwise the words stay where they were written, with the reason
    /// said.
    func sealCircleLetter(_ text: String) async -> Bool {
        guard let circleId = circle?.id else { return false }
        do {
            let sealed: CircleLetterState = try await api.send(
                "POST", "/circles/\(circleId)/letters",
                json: ["body": text, "tz": TimeZone.current.identifier]
            )
            Trail.note(.sealedCircleLetter)
            if circle?.id == circleId { circleLetters = sealed }
            return true
        } catch {
            surface(error)
            // The month's letters opened meanwhile: show it as it is.
            if case APIError.server = error { await loadCircleLetters() }
            return false
        }
    }

    /// Take your letter back: this month's while it's sealed, or (naming
    /// its month) one that has opened, which goes for everyone. True once
    /// it's gone.
    func takeBackCircleLetter(month: String? = nil) async -> Bool {
        guard let circleId = circle?.id else { return false }
        var query = ["tz": TimeZone.current.identifier]
        if let month { query["month"] = month }
        do {
            let _: Empty = try await api.send("DELETE", "/circles/\(circleId)/letters/mine", query: query)
            await loadCircleLetters()
            return true
        } catch {
            surface(error)
            return false
        }
    }

    /// The circle's letters, once they've opened. Nil when they can't be
    /// had (still sealed, gone, or no connection).
    func openedCircleLetters() async -> OpenedLetters? {
        guard let circleId = circle?.id else { return nil }
        do {
            let opened: OpenedLetters = try await api.send("GET", "/circles/\(circleId)/letters/reveal")
            Trail.note(.readCircleLetters)
            return opened
        } catch {
            missed(error)
            return nil
        }
    }

    /// A page of the circle journal: past weeks' questions and answers.
    func circleJournal(cursor: String?) async throws -> CircleJournalPage {
        guard let circleId = circle?.id else { return CircleJournalPage(prompts: [], nextCursor: nil) }
        var query: [String: String] = [:]
        if let cursor { query["cursor"] = cursor }
        return try await api.send("GET", "/circles/\(circleId)/prompts", query: query)
    }

    /// Your entry on your own photo, or nil when there isn't one.
    func journalEntry(_ photoId: String) async throws -> JournalEntry? {
        do {
            return try await api.send("GET", "/photos/\(photoId)/journal")
        } catch APIError.status(404) {
            return nil
        }
    }

    /// Write or rewrite your entry. True when it's kept; Today's book and
    /// Held's words follow.
    func writeJournal(_ photoId: String, _ body: String) async -> Bool {
        do {
            let _: JournalEntry = try await api.send("PUT", "/photos/\(photoId)/journal", json: ["body": body])
            Trail.note(.wroteJournal)
            if journalOffer == photoId { journalOffer = nil }
            await refreshToday()
            if memoriesLoaded { await refreshMemories() }
            return true
        } catch {
            surface(error)
            return false
        }
    }

    func deleteJournal(_ photoId: String) async -> Bool {
        do {
            let _: Empty = try await api.send("DELETE", "/photos/\(photoId)/journal")
            await refreshToday()
            if memoriesLoaded { await refreshMemories() }
            return true
        } catch {
            surface(error)
            return false
        }
    }

    /// The week a reflection would be about, asked for only while the
    /// evening for writing one is open (`ReflectionWindow`).
    /// `unlessWithin`: a load that only might be needed (a view appearing,
    /// a renewal's ripple) joins one on its way, or does nothing if one
    /// finished that recently (build 79). Left out, it always loads.
    func loadThisWeek(unlessWithin fresh: TimeInterval? = nil) async {
        await once("week", unlessWithin: fresh) { await self.fetchLoadThisWeek() }
    }

    private func fetchLoadThisWeek() async {
        guard ReflectionWindow.isOpen() else {
            thisWeek = nil
            return
        }
        do {
            thisWeek = try await api.send(
                "GET", "/me/reflections/this-week", query: ["tz": TimeZone.current.identifier]
            )
        } catch APIError.status(404) {
            thisWeek = nil
        } catch {
            missed(error)
        }
    }

    /// Your reflections, from the newest.
    func loadReflections() async {
        do {
            let page: ReflectionsPage = try await api.send("GET", "/me/reflections")
            reflections = page.reflections
            reflectionsCursor = page.nextCursor
        } catch APIError.status(404) {
            reflections = []
            reflectionsCursor = nil
        } catch {
            missed(error)
        }
    }

    func loadMoreReflections() async {
        guard let cursor = reflectionsCursor, !loadingMoreReflections else { return }
        loadingMoreReflections = true
        defer { loadingMoreReflections = false }
        do {
            let page: ReflectionsPage = try await api.send("GET", "/me/reflections", query: ["cursor": cursor])
            guard reflectionsCursor == cursor else { return }
            let showing = Set(reflections.map(\.id))
            reflections += page.reflections.filter { !showing.contains($0.id) }
            reflectionsCursor = page.nextCursor
        } catch {
            missed(error)
        }
    }

    /// This week's reflection. True once it's in your journal.
    func writeReflection(_ body: String) async -> Bool {
        do {
            let _: Reflection = try await api.send(
                "POST", "/me/reflections", json: ["body": body, "tz": TimeZone.current.identifier]
            )
            Trail.note(.wroteReflection)
            await loadThisWeek()
            await loadReflections()
            return true
        } catch {
            surface(error)
            if case APIError.server(code: "already_reflected", status: _) = error {
                await loadThisWeek()
                await loadReflections()
            }
            return false
        }
    }

    func deleteReflection(_ reflection: Reflection) async {
        do {
            let _: Empty = try await api.send("DELETE", "/me/reflections/\(reflection.id)")
            reflections.removeAll { $0.id == reflection.id }
            if thisWeek?.reflection?.id == reflection.id { await loadThisWeek() }
        } catch {
            surface(error)
        }
    }

    // MARK: the journal as a book (build 45)

    /// Everything the book is made of: its written pages, every reflection,
    /// what's held, and the letters opened.
    func loadBook(unlessWithin fresh: TimeInterval? = nil) async {
        async let pages: Void = loadJournal(unlessWithin: fresh)
        async let kept: Void = refreshMemories(unlessWithin: fresh)
        async let weeks: Void = loadAllReflections(unlessWithin: fresh)
        async let dots: Void = loadMoods(unlessWithin: fresh)
        async let asked: Void = loadAllQuestionDays(unlessWithin: fresh)
        _ = await (pages, kept, weeks, dots, asked)
    }

    // MARK: loads that needn't be repeated (build 79)

    @ObservationIgnored private var loading: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var loadedAt: [String: Date] = [:]

    /// Runs `work`, unless `fresh` is given and the same load is on its way
    /// (then waits for that one) or finished within `fresh` seconds. A load
    /// that ended offline doesn't count as finished.
    private func once(_ key: String, unlessWithin fresh: TimeInterval?, _ work: @escaping @MainActor () async -> Void) async {
        if let fresh {
            if let running = loading[key] { await running.value; return }
            if let done = loadedAt[key], Date.now.timeIntervalSince(done) < fresh { return }
        }
        let task = Task { @MainActor in await work() }
        loading[key] = task
        await task.value
        if loading[key] == task { loading[key] = nil }
        if !offline { loadedAt[key] = .now }
    }

    /// A journal's notice, showing as Stanley's own banner (build 57).
    var journalBanner: Push.JournalNotice?
    /// A journal page asked for by a notice: its circle's shared journal,
    /// at that page.
    var journalPageAsked: Push.JournalNotice?

    /// Open the page a notice is about: the Journal tab, that circle's
    /// shared journal, that page.
    func openJournalPage(_ notice: Push.JournalNotice) {
        journalBanner = nil
        journalPageAsked = notice
        journalDay = nil
        journalAsked += 1
    }

    // MARK: asking to notify (build 61)

    /// Where this account's `AskToNotify` is kept on the phone.
    private var askKey: String? { myId.map { "stanley.askToNotify.\($0)" } }

    private var askToNotify: AskToNotify {
        get {
            guard let askKey, let data = UserDefaults.standard.data(forKey: askKey),
                  let kept = try? JSONDecoder().decode(AskToNotify.self, from: data) else { return AskToNotify() }
            return kept
        }
        set {
            guard let askKey, let data = try? JSONEncoder().encode(newValue) else { return }
            UserDefaults.standard.set(data, forKey: askKey)
        }
    }

    /// You came upon letters or pages written to you (Letters, or a page
    /// for you in a circle's journal): a moment, if any is new.
    func cameUponWrittenToYou(_ ids: [String]) {
        var ask = askToNotify
        let moment = ask.cameUpon(ids)
        askToNotify = ask
        if moment { Task { await offerToNotify() } }
    }

    /// You sent a letter, or wrote a page to one person: a moment.
    func sentToSomeone() {
        Task { await offerToNotify() }
    }

    /// At a moment: Stanley's own sheet, if iOS hasn't been asked, Written
    /// to You is on and the sheet hasn't been put off too often; iOS's
    /// prompt only on Continue. Never on launch or on opening a tab.
    private func offerToNotify() async {
        guard signedIn, await Push.shared.authorization() == .notDetermined else { return }
        guard let me: MeSettings = try? await api.send("GET", "/me") else { return }
        guard askToNotify.offers(iosUndecided: true, switchOn: me.journalPostsEnabled == true) else { return }
        // Let whatever just closed (a letter being written) finish closing.
        try? await Task.sleep(for: .milliseconds(700))
        AskToNotifySheet.present(
            continue: { [weak self] in
                guard let self else { return }
                var ask = self.askToNotify
                ask.choseContinue()
                self.askToNotify = ask
                Task { _ = await Push.shared.requestPermission() }
            },
            notNow: { [weak self] in
                guard let self else { return }
                var ask = self.askToNotify
                ask.choseNotNow()
                self.askToNotify = ask
            }
        )
    }

    /// Mute a circle, or unmute it (build 57; since build 59 its pages and
    /// letters written to you, "… wrote you a page"): stops for you alone. Shown at once, put back if refused.
    func setJournalMuted(_ circleId: String, _ muted: Bool) async {
        func set(_ value: Bool) {
            if let at = circles.firstIndex(where: { $0.id == circleId }) { circles[at].journalMuted = value }
        }
        let was = circles.first { $0.id == circleId }?.journalMuted ?? false
        set(muted)
        do {
            let now: MuteState = try await api.send("PUT", "/circles/\(circleId)/journal/mute", json: ["muted": muted])
            set(now.muted)
        } catch {
            set(was)
            surface(error)
        }
    }

    /// A held photo's picture, by its id, for a journal's cover (build 53):
    /// covers are always your own keeps, so it's among what you've held.
    func coverURL(_ photoId: String?) -> URL? {
        guard let photoId else { return nil }
        for thread in threads {
            if let memory = thread.memories.first(where: { $0.id == photoId }), let urls = memory.urls {
                return api.absoluteURL(urls.image)
            }
        }
        return nil
    }

    /// The marks on your days, all of them (build 52; from `GET /moods`
    /// since build 65).
    /// `unlessWithin`: a load that only might be needed (a view appearing,
    /// a renewal's ripple) joins one on its way, or does nothing if one
    /// finished that recently (build 79). Left out, it always loads.
    func loadMoods(unlessWithin fresh: TimeInterval? = nil) async {
        await once("moods", unlessWithin: fresh) { await self.fetchLoadMoods() }
    }

    private func fetchLoadMoods() async {
        do {
            let got: DayMarks = try await api.send("GET", "/moods")
            moods = Dictionary(got.moods.map { ($0.day, $0.level) }, uniquingKeysWith: { _, last in last })
            moodsAvailable = true
        } catch APIError.status(404) {
            moods = [:]
            moodsAvailable = false
        } catch {
            missed(error)
        }
    }

    /// Mark today, change today's mark, or take it back (nil): today on
    /// the phone's own calendar, the zone sent with it (build 65). Shown at
    /// once, and put back if the server says no. True once it has it.
    func setMark(_ level: Int?) async -> Bool {
        let day = LocalDay.text(of: .now)
        let before = moods[day]
        moods[day] = level
        do {
            let _: DayMarkState = try await api.send(
                "PUT", "/moods/\(day)",
                json: ["level": level.map { $0 as Any } ?? NSNull(), "tz": TimeZone.current.identifier]
            )
            return true
        } catch {
            moods[day] = before
            surface(error)
            return false
        }
    }

    /// One month of a book, as the calendar shows it (build 90): your own
    /// (`circleId` nil) or a circle's. Its photo links last fifteen
    /// minutes, so the calendar asks again when `reloads` moves. Nil when
    /// it can't be had (a server from before build 90, or offline).
    func month(_ month: String, circleId: String?) async -> MonthBook? {
        let path = circleId.map { "/circles/\($0)/month" } ?? "/me/month"
        do {
            let got: MonthBook = try await api.send("GET", path, query: ["month": month])
            return got
        } catch APIError.status(404) {
            return nil
        } catch {
            missed(error)
            return nil
        }
    }

    /// One entry, for a day in the calendar with its photograph and no page
    /// (build 90). Nil when it can't be seen any more (404): faded and not
    /// held, deleted, or across a block.
    func entry(_ photoId: String) async -> Photo? {
        do {
            let got: Photo = try await api.send("GET", "/photos/\(photoId)")
            return got
        } catch APIError.status(404) {
            return nil
        } catch {
            missed(error)
            return nil
        }
    }

    /// The journal's written pages, all of them, a stretch at a time.
    /// `unlessWithin`: a load that only might be needed (a view appearing,
    /// a renewal's ripple) joins one on its way, or does nothing if one
    /// finished that recently (build 79). Left out, it always loads.
    func loadJournal(unlessWithin fresh: TimeInterval? = nil) async {
        await once("journal", unlessWithin: fresh) { await self.fetchLoadJournal() }
    }

    private func fetchLoadJournal() async {
        do {
            var gathered: [DayPage] = []
            var after: String?
            var title: String?
            var cover: String?
            var coverLink: String?
            var chosen: Bool?
            // A page a day for fifty years is under two hundred stretches.
            for _ in 0..<200 {
                let stretch: JournalStretch = try await api.send(
                    "GET", "/me/journal", query: after.map { ["after": $0] } ?? [:]
                )
                title = stretch.title
                if after == nil {
                    cover = stretch.coverPhotoId
                    coverLink = stretch.coverUrl
                    chosen = stretch.coverChosen
                }
                gathered += stretch.pages
                guard let next = stretch.nextAfter else { break }
                after = next
            }
            journalPages = gathered
            journalTitle = title
            journalCover = cover
            journalCoverLink = coverLink
            journalCoverChosen = chosen ?? false
            journalCoverAvailable = chosen != nil
            journalWritable = true
        } catch APIError.status(404) {
            journalPages = []
            journalWritable = false
        } catch {
            missed(error)
        }
    }

    /// Every reflection, not only the newest page of them: the book has a
    /// page for each.
    /// `unlessWithin`: a load that only might be needed (a view appearing,
    /// a renewal's ripple) joins one on its way, or does nothing if one
    /// finished that recently (build 79). Left out, it always loads.
    func loadAllReflections(unlessWithin fresh: TimeInterval? = nil) async {
        await once("reflections", unlessWithin: fresh) { await self.fetchLoadAllReflections() }
    }

    private func fetchLoadAllReflections() async {
        await loadReflections()
        for _ in 0..<40 where reflectionsCursor != nil {
            await loadMoreReflections()
        }
    }

    /// A page as it now is. Only that page goes: a day has a page in each
    /// book (build 87), and another of the same day stays.
    private func place(_ page: DayPage) {
        journalPages.removeAll { $0.id == page.id }
        journalPages.append(page)
        journalPages.sort { $0.day < $1.day }
    }

    /// A page as it's sent: its words and the ink it begins in, which is
    /// all a server from before build 50 keeps, and ink by ink when
    /// there's more than one.
    private func inked(_ runs: [InkRun]) -> [String: Any?] {
        var fields: [String: Any?] = [
            "body": runs.map(\.text).joined(), "ink": runs.first?.ink ?? Ink.black.rawValue,
        ]
        if runs.count > 1 { fields["runs"] = runs.map { ["ink": $0.ink, "text": $0.text] } }
        return fields
    }

    /// Today's page in one book: written, or written again in place of
    /// what was there. `shared` is the book (build 87: a day has a page in
    /// each, and one never stops the other): true, the shared journal of
    /// the circle on screen, with `to` one person in it; false, your own.
    /// A page as it's sent since build 91: its pieces (words with their
    /// marks, photos where they sit), and its words ink by ink for a
    /// server from before 91, which keeps those and nothing else.
    private func inked(_ pieces: [PagePiece]) -> [String: Any?] {
        var runs: [InkRun] = []
        for words in pieces.compactMap(\.words) {
            if let last = runs.last, last.ink == words.ink {
                runs[runs.count - 1] = InkRun(ink: words.ink, text: last.text + words.text)
            } else {
                runs.append(InkRun(ink: words.ink, text: words.text))
            }
        }
        var fields = inked(runs)
        fields["pieces"] = pieces.map(\.json)
        return fields
    }

    func writeToday(_ pieces: [PagePiece], shared: Bool, to recipient: String? = nil) async -> DayPage? {
        do {
            var fields = inked(pieces)
            fields["tz"] = TimeZone.current.identifier
            fields["shared"] = shared
            if shared, let recipient { fields["recipient_id"] = recipient }
            let was = Shelf.page(on: WidgetSnapshot.day(.now), in: shared ? circle?.id : nil, of: journalPages)
            let page: DayPage = try await api.send("PUT", "/me/journal/today", json: fields)
            if let was, was.id != page.id { journalPages.removeAll { $0.id == was.id } }
            place(page)
            Trail.note(.wroteJournal)
            // The shared journal catches up behind the save (build 77): the page
            // closes as soon as it's kept, and a book opened at it re-places itself
            // as the shared days arrive.
            if page.isShared || was?.isShared == true { Task { await loadShared() } }
            if shared, recipient != nil { sentToSomeone() }
            return page
        } catch {
            surface(error)
            return nil
        }
    }

    /// Rewrite a page already in the book (`pieces`), or set the whole of
    /// it in one ink (`ink`, the long press's Change Ink).
    @discardableResult
    func editPage(_ page: DayPage, pieces: [PagePiece]? = nil, ink: Ink? = nil) async -> DayPage? {
        var fields: [String: Any?] = pieces.map(inked) ?? [:]
        if let ink { fields["ink"] = ink.rawValue }
        do {
            let changed: DayPage = try await api.send("PATCH", "/me/journal/pages/\(page.id)", json: fields)
            place(changed)
            if changed.isShared { Task { await loadShared() } }
            return changed
        } catch {
            surface(error)
            return nil
        }
    }

    /// A photo put on one of your pages (build 87), in whichever book it's
    /// in. A page holds two; the server refuses a third.
    @discardableResult
    func addPagePhoto(to pageId: String, jpeg: Data) async -> DayPage? {
        do {
            let changed = try await api.addPagePhoto(to: pageId, jpeg: jpeg)
            placed(changed)
            return changed
        } catch {
            surface(error)
            return nil
        }
    }

    /// A photo taken off one of your pages; its file goes with it.
    func removePagePhoto(_ photo: PagePhoto, from pageId: String) async {
        do {
            let changed: DayPage = try await api.send("DELETE", "/me/journal/pages/\(pageId)/photos/\(photo.id)")
            placed(changed)
        } catch {
            surface(error)
        }
    }

    /// The page in your own list, and the shared journal again when it's
    /// read there too.
    private func placed(_ page: DayPage) {
        place(page)
        if page.isShared { Task { await loadShared() } }
    }

    /// The photos on one of your pages, wherever it's shown.
    func photosOnPage(_ pageId: String) -> [PagePhoto] {
        journalPages.first { $0.id == pageId }?.photos ?? []
    }

    func deletePage(_ page: DayPage) async {
        do {
            let _: Empty = try await api.send("DELETE", "/me/journal/pages/\(page.id)")
            journalPages.removeAll { $0.id == page.id }
            if page.isShared { Task { await loadShared() } }
        } catch {
            surface(error)
        }
    }

    // MARK: the shared journal (build 51)

    /// The shared journal of the circle on screen, all of it, a stretch of
    /// days at a time.
    /// `unlessWithin`: a load that only might be needed (a view appearing,
    /// a renewal's ripple) joins one on its way, or does nothing if one
    /// finished that recently (build 79). Left out, it always loads.
    func loadShared(unlessWithin fresh: TimeInterval? = nil) async {
        await once("shared", unlessWithin: fresh) { await self.fetchLoadShared() }
    }

    private func fetchLoadShared() async {
        guard let circle else {
            sharedDays = []
            return
        }
        do {
            var gathered: [SharedDay] = []
            var after: String?
            for _ in 0..<400 {
                let stretch: SharedStretch = try await api.send(
                    "GET", "/circles/\(circle.id)/journal", query: after.map { ["after": $0] } ?? [:]
                )
                gathered += stretch.days
                guard let next = stretch.nextAfter else { break }
                after = next
            }
            // The circle may have changed while this was on its way.
            guard circle.id == self.circle?.id else { return }
            sharedDays = gathered
            sharedAvailable = true
        } catch APIError.status(404) {
            sharedDays = []
            sharedAvailable = false
        } catch {
            missed(error)
        }
    }

    /// Each circle's shared journal over the last week (build 88), for the
    /// landing's dots and its "while you were away". The circle is in the
    /// path, so this reads circles other than the one on screen.
    func loadRecentShared(unlessWithin fresh: TimeInterval? = nil) async {
        // Before the circles are in there's nothing to ask, and an empty
        // answer mustn't count as asked: on a cold launch the strip would
        // stay empty for the next twenty seconds of looks.
        guard !circles.isEmpty else { return }
        await once("recentShared", unlessWithin: fresh) { await self.fetchRecentShared() }
    }

    private func fetchRecentShared() async {
        let since = WidgetSnapshot.day(Calendar.current.date(byAdding: .day, value: -8, to: .now) ?? .now)
        var gathered: [String: [SharedDay]] = [:]
        for circle in circles {
            do {
                let stretch: SharedStretch = try await api.send(
                    "GET", "/circles/\(circle.id)/journal", query: ["after": since]
                )
                gathered[circle.id] = stretch.days
            } catch {
                // A circle that couldn't be read just says nothing new.
                gathered[circle.id] = recentShared[circle.id]
            }
        }
        recentShared = gathered
    }

    /// Put a page in the shared journal of the circle on screen, or take
    /// it back. Shared, it's in the circle's book and not your own; taken
    /// back, it's in yours again (build 87). True once it's done.
    /// `to` is one person in the circle on screen (build 52): the page is
    /// theirs and yours alone to read.
    func sharePage(_ page: DayPage, shared: Bool, to recipient: String? = nil) async -> Bool {
        do {
            var fields: [String: Any?] = ["shared": shared]
            if shared, let recipient { fields["recipient_id"] = recipient }
            let changed: DayPage = try await api.send("PATCH", "/journal/\(page.id)", json: fields)
            place(changed)
            Task { await loadShared() }
            if shared, recipient != nil { sentToSomeone() }
            return true
        } catch {
            surface(error)
            return false
        }
    }

    /// Leave your heart on a shared page, or take it back. Shown at once,
    /// and put back as it was if it didn't go through.
    func heartPage(_ page: SharedPage) async {
        func set(_ hearted: Bool) {
            for d in sharedDays.indices {
                for s in sharedDays[d].spreads.indices {
                    if sharedDays[d].spreads[s].left.id == page.id { sharedDays[d].spreads[s].left.hearted = hearted }
                    if sharedDays[d].spreads[s].right?.id == page.id { sharedDays[d].spreads[s].right?.hearted = hearted }
                }
                for s in sharedDays[d].singles.indices where sharedDays[d].singles[s].id == page.id {
                    sharedDays[d].singles[s].hearted = hearted
                }
            }
        }
        set(!page.hearted)
        do {
            let now: HeartState = try await api.send("POST", "/journal/\(page.id)/heart")
            set(now.hearted)
        } catch {
            set(page.hearted)
            surface(error)
        }
    }

    /// What the journal is called. Blank puts "My Journal" back (from
    /// Settings, against an older server); the opened cover never sends one
    /// (build 76).
    func renameJournal(_ title: String) async {
        do {
            if journalCoverAvailable, !title.isEmpty {
                let changed: JournalCoverChange = try await api.send("PATCH", "/me/journal", json: ["title": title])
                journalTitle = changed.title
            } else {
                let named: JournalTitle = try await api.send("PUT", "/me/journal/title", json: ["title": title])
                journalTitle = named.title
            }
        } catch {
            surface(error)
        }
    }

    /// A photo from the library on your journal's cover (build 76). Once
    /// chosen, it stays until you choose another or put the automatic one
    /// back.
    func chooseJournalCover(jpeg: Data) async {
        do {
            took(try await api.uploadJournalCover(jpeg: jpeg))
        } catch {
            surface(error)
        }
    }

    /// The automatic cover again: your own newest keep.
    func useAutomaticCover() async {
        do {
            // A null that reaches the server (`send` drops nil values).
            let body: [String: Any?] = ["cover": NSNull()]
            took(try await api.send("PATCH", "/me/journal", json: body) as JournalCoverChange)
        } catch {
            surface(error)
        }
    }

    private func took(_ change: JournalCoverChange) {
        journalCover = change.coverPhotoId
        journalCoverLink = change.coverUrl
        journalCoverChosen = change.coverChosen ?? false
    }

    /// The organizer renames one of their circles (build 76: from its
    /// journal's opened cover, where the circle's name is the title).
    func renameCircle(id: String, to name: String) async -> Bool {
        do {
            let _: Empty = try await api.send("PATCH", "/circles/\(id)", json: ["name": name])
            await loadCircle()
            return true
        } catch {
            surface(error)
            return false
        }
    }

    // MARK: milestones (Part 4)

    func loadMilestones() async -> [Milestone] {
        do {
            return (try await api.send("GET", "/me/milestones") as MilestonesResponse).milestones
        } catch {
            missed(error)
            return []
        }
    }

    func dismissMilestone(_ id: Int) async {
        do {
            let _: Empty = try await api.send("DELETE", "/me/milestones/\(id)")
        } catch {
            surface(error)
        }
    }

    func toggleAnchor(_ photo: Photo) async {
        let was = isHeld(photo)
        await held.set(photo.id, to: !was, from: was, send: { [api] in
            if was {
                let _: Empty = try await api.send("DELETE", "/photos/\(photo.id)/anchor")
                Trail.note(.letGo)
            } else {
                let _: Empty = try await api.send("POST", "/photos/\(photo.id)/anchor", json: ["note": nil])
                Trail.note(.held)
            }
        }, surface: surface)
    }

    /// Press-and-hold commit: hold a photo into Held. Idempotent — holding an
    /// already-held photo keeps it held (the icon-tap path does the un-hold).
    func hold(_ photo: Photo) async {
        if isHeld(photo) { return }
        await held.set(photo.id, to: true, from: false, send: { [api] in
            let _: Empty = try await api.send("POST", "/photos/\(photo.id)/anchor", json: ["note": nil])
            Trail.note(.held)
        }, surface: surface)
    }

    // MARK: what you just tapped (build 77)

    /// Your own heart and bookmark as you've just set them, shown at once
    /// wherever the photo is (Today, a moment, its stories) while the server
    /// is told, and put back if it says no (`Taps`). A photo's own
    /// `likedByMe` and `anchoredByMe` are what the server last said; these
    /// sit over them until a fresh Today has caught up.
    let liked = Taps()
    let held = Taps()

    func isLiked(_ photo: Photo) -> Bool { liked.value(photo.id, server: photo.likedByMe) }
    func isHeld(_ photo: Photo) -> Bool { held.value(photo.id, server: photo.anchoredByMe) }

    /// A fresh Today asked for at `since` knows everything tapped before it.
    private func forgetTapsBefore(_ since: Date) {
        liked.forget(before: since)
        held.forget(before: since)
    }

    /// The like — double-tap toggles (Part 1). Ephemeral, owner-private, no
    /// count. Shown at once (build 77); it used to wait for the request and
    /// then a reload of all of Today.
    func toggleLike(_ photo: Photo) async {
        let was = isLiked(photo)
        await liked.set(photo.id, to: !was, from: was, send: { [api] in
            if was {
                let _: Empty = try await api.send("DELETE", "/photos/\(photo.id)/like")
                Trail.note(.unliked)
            } else {
                let _: Empty = try await api.send("POST", "/photos/\(photo.id)/like")
                Trail.note(.liked)
            }
        }, surface: surface)
    }

    /// Owner-only: who liked this photo, as faces. Never a count.
    func likeFaces(_ photoId: String) async -> [UserBrief] {
        do {
            return (try await api.send("GET", "/photos/\(photoId)/likes") as LikesResponse).faces
        } catch {
            missed(error)
            return []
        }
    }

    /// Owner-only: who held this photo, as faces. Never a count (A2).
    func heldByFaces(_ photoId: String) async -> [HeldByEntry] {
        do {
            return (try await api.send("GET", "/photos/\(photoId)/anchors") as HeldByResponse).anchors
        } catch {
            missed(error)
            return []
        }
    }

    /// Add a story to a photo. Returns the story as posted, so a thread can
    /// show it even when it's drawn from a copy of the photo that Today's
    /// refresh never reaches (a profile's prints). Nil if it didn't go, with
    /// the reason already said.
    func comment(on photo: Photo, body: String) async -> Comment? {
        struct Posted: Decodable { let id: String }
        do {
            let posted: Posted = try await api.send(
                "POST", "/photos/\(photo.id)/comments", json: ["body": body]
            )
            Trail.note(.addedStory)
            await refreshToday()
            let me = UserBrief(
                id: myId, displayName: profile?.displayName ?? "New member", avatarUrl: profile?.avatarUrl
            )
            return Comment(id: posted.id, author: me, body: body, createdAt: .now)
        } catch {
            surface(error)
            return nil
        }
    }

    // MARK: - Safety (build 18): report, block, delete, untag
    //
    // The server has had all of these since the first pilot builds; the app
    // reaches them through each photo's menu, a story's menu, a member's
    // profile and Settings → Privacy & Security → Blocked.

    /// A report about a photo or a story, with the reason in words. Read by a
    /// person within a day (Terms §5). True once it's in.
    func report(
        photo: Photo? = nil, comment: Comment? = nil, answer: Answer? = nil, dayAnswer: Answer? = nil,
        note: CommunityNote? = nil, circleLetter: CircleLetter? = nil, letter: Letter? = nil, page: SharedPage? = nil, reason: String
    ) async -> Bool {
        do {
            let _: Empty = try await api.send(
                "POST", "/reports",
                json: [
                    "photo_id": photo?.id, "comment_id": comment?.id, "response_id": answer?.id,
                    "question_answer_id": dayAnswer?.id,
                    "note_id": note?.id, "circle_letter_id": circleLetter?.id, "letter_id": letter?.id,
                    "page_id": page?.id, "reason": reason,
                ]
            )
            Trail.note(.reported)
            return true
        } catch {
            surface(error)
            return false
        }
    }

    /// Block someone: neither of you sees the other's photos or stories, in
    /// any circle you share. They aren't told. True once it's done.
    ///
    /// Doesn't refresh Today: blocking happens in a sheet, often one that a
    /// card of theirs presented, and refreshing would remove that card and
    /// tear the sheet down mid-flight. The caller refreshes once its sheet
    /// has gone (`onDisappear`).
    func block(_ person: UserBrief) async -> Bool {
        guard let id = person.id else { return false }
        do {
            let _: Empty = try await api.send("POST", "/blocks", json: ["user_id": id])
            Trail.note(.blocked)
            return true
        } catch {
            surface(error)
            return false
        }
    }

    func unblock(_ person: UserBrief) async -> Bool {
        guard let id = person.id else { return false }
        do {
            let _: Empty = try await api.send("DELETE", "/blocks/\(id)")
            await refreshToday()
            return true
        } catch {
            surface(error)
            return false
        }
    }

    func blockedPeople() async throws -> [UserBrief] {
        (try await api.send("GET", "/blocks") as BlockedPeople).people
    }

    /// Delete one of your own photos: removed everywhere at once, from the
    /// people who held it too, who keep a note that a memory was here. Today's
    /// photo gives the day back once (the redo, §8.4); the server decides.
    func deletePhoto(_ photo: Photo) async {
        do {
            let _: Empty = try await api.send("DELETE", "/photos/\(photo.id)")
            Trail.note(.deletedPhoto)
            await refreshToday()
            flash = photo.retakeOnDelete == true
                ? "Deleted. You can take today's photo again."
                : "Deleted."
        } catch {
            surface(error)
        }
    }

    /// Add a photo to today's entry. Needs the network: nothing is queued.
    /// Throws, so the capture sheet can keep the frame on a failure. The
    /// entry as it is now, with the photo in it.
    @discardableResult
    func addImage(to photo: Photo, jpeg: Data) async throws -> Photo {
        let updated = try await api.addImage(to: photo.id, jpeg: jpeg, circleId: circle?.id)
        replace(updated)
        Trail.note(.postedPhoto)
        return updated
    }

    /// Take one photo off today's entry (never the only one).
    func removeImage(_ imageId: String, from photo: Photo) async {
        do {
            let updated: Photo = try await api.send(
                "DELETE", "/photos/\(photo.id)/images/\(imageId)",
                query: ["tz": TimeZone.current.identifier]
            )
            replace(updated)
            flash = "Removed."
        } catch {
            surface(error)
        }
    }

    /// Put an updated entry where Today holds it, and tell the views that
    /// keep their own copies.
    private func replace(_ updated: Photo) {
        feedItems = feedItems.map { item in
            if item.photo?.id == updated.id {
                return FeedItem(kind: item.kind, photo: updated, location: item.location, members: item.members, photos: item.photos)
            }
            if let photos = item.photos, photos.contains(where: { $0.id == updated.id }) {
                return FeedItem(kind: item.kind, photo: item.photo, location: item.location, members: item.members,
                                photos: photos.map { $0.id == updated.id ? updated : $0 })
            }
            return item
        }
        reloads += 1
        Task { await refreshToday() }
    }

    /// Take your own face off a photo someone tagged you in.
    func untagMe(from photo: Photo) async {
        do {
            let _: Empty = try await api.send("DELETE", "/photos/\(photo.id)/tags/me")
            await refreshToday()
            flash = "You're no longer on that photo."
        } catch {
            surface(error)
        }
    }

    // MARK: Returned card actions

    /// Keep (rescue): anchor the photo so it survives, then refresh — the card
    /// clears because a kept photo no longer needs rescuing.
    func keepReturned(photoId: String) async {
        do {
            let _: Empty = try await api.send("POST", "/photos/\(photoId)/anchor", json: ["note": nil])
            flash = "Kept. It's yours now."
            await refreshToday()
        } catch {
            surface(error)
        }
    }

    /// Dismiss = "not now": clear today's card without resting it.
    func dismissReturned() async {
        do {
            let _: Empty = try await api.send(
                "POST", "/feed/returned/dismiss", query: ["tz": TimeZone.current.identifier]
            )
            returned = nil
        } catch {
            surface(error)
        }
    }

    // MARK: circle admin & account

    func rotateInvite() async {
        guard let circle else { return }
        do {
            let _: InviteResponse = try await api.send("POST", "/circles/\(circle.id)/rotate_invite")
            await loadCircle()  // reload to surface the new token in the UI
        } catch {
            surface(error)
        }
    }

    func removeMember(_ memberId: String) async {
        guard let circle else { return }
        do {
            let _: Empty = try await api.send("DELETE", "/circles/\(circle.id)/members/\(memberId)")
            await loadCircle()
        } catch {
            surface(error)
        }
    }

    /// Leave the circle on screen. Another circle, if there is one, comes
    /// up in its place; with none left, the circle gate.
    func leaveCircle() async {
        guard let circle else { return }
        do {
            let _: Empty = try await api.send("POST", "/circles/\(circle.id)/leave")
            Trail.note(.leftCircle)
            await lostCircle()
            if self.circle != nil { await refreshToday() }
        } catch {
            surface(error)
        }
    }

    func deleteAccount() async {
        do {
            let _: Empty = try await api.send("DELETE", "/me")
            // The places this person named live only on this phone. The
            // account is gone, so they go too.
            if let myId { PlaceBook.erase(userId: myId) }
            signOut()
        } catch {
            surface(error)
        }
    }

    func exportMemories() async -> Data? {
        do {
            return try await api.fetchData("/me/export")
        } catch {
            surface(error)
            return nil
        }
    }
}
