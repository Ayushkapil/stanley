import Sentry
import SwiftUI
import UIKit

@main
struct StanleyApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var state = AppState()

    init() {
        // Where a sketched sun turns for pull to refresh, the system's
        // spinner is drawn in no color (build 39, `Polish.swift`).
        SunRefresh.prepare()
        // Photos kept on the phone past their day go at launch too (build 79).
        Task.detached(priority: .background) { PhotoDisk.shared.prune() }
        // Crash visibility for TestFlight. DSN-gated: empty DSN (every dev
        // build) means Sentry never starts. Crash capture only, with no
        // identifier of any kind (`CrashReporting`, `CrashScrub`), so crash
        // data stays anonymous ("not linked to you" on the label).
        if let dsn = Bundle.main.object(forInfoDictionaryKey: "STANLEY_SENTRY_DSN") as? String,
           !dsn.isEmpty {
            SentrySDK.start { CrashReporting.configure($0, dsn: dsn) }
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(state)
                .task {
                    // A token from APNs goes to the server for whoever is
                    // signed in; with notifications allowed, every launch
                    // registers again, because a token can change.
                    let state = state
                    Push.shared.onToken = { token in Task { await state.sendPushToken(token) } }
                    await Push.shared.refresh()
                }
        }
    }
}

/// Stanley's three inks, set once at the root for everything that doesn't
/// name its own color (Quiet Warmth, build 44): the words (#1A1A1A; warm
/// white in the dark), the quieter `.secondary` and the `.tertiary`, all
/// `TextTone`. The secondary was the brief's #8A8580, about 3.5:1 on the
/// page; since build 67 it's #6F6A65, 4.5:1 or more on every daylight
/// paper, as the HCI audit of build 32 had set. Colors that answer to the appearance
/// themselves, so flipping it doesn't rebuild the app.
private struct DarkRoomInk: ViewModifier {
    static let words = DarkRoom.ink
    static let quieter = DarkRoom.quiet
    static let quietest = DarkRoom.quietest

    func body(content: Content) -> some View {
        content.foregroundStyle(Self.words, Self.quieter, Self.quietest)
    }
}

extension View {
    func darkRoomInk() -> some View { modifier(DarkRoomInk()) }

    /// A destructive button's red, said outright. The ink above is set at
    /// the root, and an inherited foreground style outranks a button's role,
    /// so from build 24 Leave Circle, Reset Code, Delete Account and Block
    /// came out in ink instead of red (found in the production audit's
    /// screenshots). Alerts, menus and swipe actions are drawn by UIKit and
    /// keep their own red; this is for buttons laid in a page or a form.
    func destructiveInk() -> some View { foregroundStyle(.red) }
}

struct RootView: View {
    @Environment(AppState.self) private var state
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("stanley.appearance") private var appearance = "system"
    @AppStorage("stanley.atmosphere") private var atmosphere = "auto"
    @AppStorage("stanley.hasSeenOnboarding") private var hasSeenOnboarding = false
    /// The Privacy Policy's date this phone last acknowledged (build 70,
    /// `PolicyNotice`): empty until a sign-in or the notice's button.
    @AppStorage(PolicyNotice.key) private var acknowledgedPolicy = ""

    private var acknowledgedOrNil: String? { acknowledgedPolicy.isEmpty ? nil : acknowledgedPolicy }

    private var policyNoticeDue: Bool {
        !Self.showsWidgetGallery && state.signedIn && state.checkedCircle
            && PolicyNotice.due(acknowledged: acknowledgedOrNil)
    }

    private var colorScheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some View {
        @Bindable var state = state
        LockGate {
            Group {
                if Self.showsWidgetGallery {
                    widgetGallery
                } else if !state.signedIn && !hasSeenOnboarding {
                    // First launch, never signed in: introduce Stanley quietly,
                    // then fall through to Welcome. Shown once, ever.
                    OnboardingView {
                        withAnimation(.easeInOut(duration: 0.25)) { hasSeenOnboarding = true }
                    }
                    .transition(.opacity)
                } else if !state.signedIn {
                    WelcomeView()
                        .transition(.opacity)
                } else if !state.checkedCircle {
                    if state.offline {
                        // Nothing has said whether this person has a circle,
                        // so they aren't sent to join one. It opens by itself
                        // when Stanley answers, and this pass runs again.
                        OfflineCover()
                            .transition(.opacity)
                    } else {
                        ProgressView()
                            .task {
                                // The profile first: whether we know this
                                // person's name decides whether setup comes next.
                                // Both at once (build 79); the circle waits for
                                // the profile only to know whose choice of
                                // circle to open.
                                async let profile: Void = state.loadProfile()
                                async let circle: Void = state.loadCircle()
                                _ = await (profile, circle)
                                // A fresh thirty days, at most once a day.
                                await state.refreshSignInIfDue()
                            }
                    }
                } else if state.needsSetup {
                    // A new account, or one we have no name for: a name, a
                    // username, a few words and a face, one to a screen,
                    // before they meet the circle. If loadProfile failed on
                    // an older account, this is skipped: a network blip
                    // shouldn't strand anyone behind setup.
                    SetupView()
                        .transition(.opacity)
                } else if state.circle == nil {
                    CircleGateView()
                } else {
                    HomeView()
                }
            }
            // Fill the screen first. A background covers only its own view's
            // frame, and `ignoresSafeArea` only pushes it into the insets that
            // frame touches. Welcome is a column narrower than the screen, and
            // the launch spinner is a dot, so the floor stopped at their edges
            // and the Duo's dock strip showed the bare window as a black band.
            // Children keep their own layout, centered as before.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // The dark room's ink (build 24): every word warm white on black.
            // In light mode the foreground is left exactly as it was.
            .darkRoomInk()
            // Under every safe-area inset there is — including whatever a
            // hinge or a cover-display dock reserves on a foldable. Each screen
            // paints the floor too, but only within the region it is given; the
            // strip the system holds back would otherwise show the bare window,
            // which in dark mode is a black bar. The floor is opaque and the
            // same color at both layers, so the overlap is invisible and
            // nothing can show through.
            .background(Atmosphere.resolve(atmosphere).palette.floor.ignoresSafeArea())
            // The policy changed since this phone last acknowledged it
            // (build 70): told once, after the profile and circle have
            // loaded, never on the way in for someone signing in (signing
            // in agrees to it as it stands).
            .sheet(isPresented: Binding(
                get: { policyNoticeDue },
                set: { _ in }
            )) {
                PolicyNoticeSheet(unread: PolicyNotice.unread(acknowledged: acknowledgedOrNil)) {
                    acknowledgedPolicy = PolicyNotice.current.day
                }
            }
        }
        // Said from whatever is on top (the HCI audit, build 32). A SwiftUI
        // alert here, on the root, closed any sheet that was open to show
        // itself: a note that didn't pin vanished with its words, and a
        // photo the server refused would have taken the framed shot with it.
        .onChange(of: state.errorMessage) { _, message in
            guard let message else { return }
            Spoken.alert(message) { state.errorMessage = nil }
        }
        .overlay(alignment: .bottom) {
            if let flash = state.flash {
                Text(flash)
                    .font(.callout)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glass(in: Capsule())
                    .padding(.bottom, 28)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: flash) {
                        try? await Task.sleep(nanoseconds: 2_600_000_000)
                        withAnimation { state.flash = nil }
                    }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: state.flash)
        // Back to the front: if Stanley was out of reach, see whether it
        // answers now rather than wait for the next try.
        .onChange(of: scenePhase) { _, phase in
            // Photos kept on the phone: a day after last shown, and no
            // more than their room (build 79).
            if phase == .background {
                state.wentToBackground()
                Task.detached(priority: .background) { PhotoDisk.shared.prune() }
            }
            if phase == .active {
                Task {
                    await state.checkConnection()
                    await state.refreshSignInIfDue()
                    // Away past the links' life: everything renewed at once,
                    // the circle with it (build 79).
                    if await state.cameBack() { return }
                    // Back to the front: who's in the circle may have changed.
                    if state.signedIn, state.checkedCircle, !state.offline { await state.loadCircle() }
                }
            }
        }
        // The home screen widget's copy of Today, kept as the app goes
        // (build 40), and its taps: the medium and large sizes open Today.
        .background { WidgetFeeder() }
        // And the Journal widget's few lines (build 45).
        .background { JournalWidgetFeeder() }
        .onOpenURL { follow($0) }
        #if DEBUG
        // A widget's tap, tried on a simulator: the scheme isn't registered
        // (only the widgets use it), so `simctl openurl` can't send one.
        // A Debug build launched with STANLEY_OPEN_URL follows it once
        // signed in.
        .task(id: state.signedIn) {
            guard state.signedIn,
                  let asked = ProcessInfo.processInfo.environment["STANLEY_OPEN_URL"],
                  let url = URL(string: asked)
            else { return }
            try? await Task.sleep(for: .seconds(2))
            follow(url)
        }
        #endif
        .preferredColorScheme(colorScheme)
        // Ambient seasonal tint — accents, tab bar, card edges (Part 5).
        .tint(Atmosphere.resolve(atmosphere).palette.accent)
    }
}

extension RootView {
    /// A tap on one of Stanley's widgets.
    fileprivate func follow(_ url: URL) {
        guard url.scheme == "stanley" else { return }
        if url.host() == "today" { state.todayAsked += 1 }
        // The Journal widget (build 45): the journal, at a day's page.
        if url.host() == "journal", state.signedIn {
            state.journalDay = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "day" }?.value
            state.journalAsked += 1
        }
    }

    /// A Debug build asked to lay the widget's three sizes out on screen
    /// (`WidgetGallery`); never in a build anyone is given.
    fileprivate static var showsWidgetGallery: Bool {
        #if DEBUG
        WidgetGallery.asked
        #else
        false
        #endif
    }

    @ViewBuilder
    fileprivate var widgetGallery: some View {
        #if DEBUG
        WidgetGallery()
        #endif
    }
}

struct HomeView: View {
    /// In the tab bar's order, left to right.
    private enum Tab: Int, CaseIterable {
        case held, today, you, world, settings

        var name: String {
            switch self {
            case .held: "Journal"
            case .today: "Today"
            case .you: "You"
            case .world: "World"
            case .settings: "Settings"
            }
        }

        /// Drawn in line, never filled (build 103).
        var symbol: String {
            switch self {
            case .held: "book.closed"
            case .today: "sun.haze"
            case .you: "person"
            case .world: "globe"
            case .settings: "gearshape"
            }
        }

        var item: DockItem { DockItem(id: rawValue, name: name, symbol: symbol) }
    }

    @Environment(AppState.self) private var state
    @State private var tab = Tab.held
    @State private var capturing = false
    @State private var sideDock: CGRect?
    /// Where the system's tab bar is, once its glass is hidden and the flat
    /// dock drawn in its place (build 103); nil while it's the system's.
    @State private var dock: DockMetrics?
    @Environment(\.colorScheme) private var scheme

    /// Which tab; and a tap on the one already showing, which its page
    /// answers by scrolling to its top, or refreshing (`TabTaps`).
    private var selection: Binding<Tab> {
        Binding(
            get: { tab },
            set: { chosen in
                if chosen == tab, let page = Self.page(chosen) { state.tabTaps.tap(page) }
                if chosen != tab { Trail.note(Self.step(chosen)) }
                // The Journal tab lands on today's page each time it's
                // come to (build 46).
                if chosen == .held, tab != .held {
                    state.journalDay = nil
                    state.journalAsked += 1
                }
                tab = chosen
            }
        )
    }

    private static func step(_ tab: Tab) -> Trail.Step {
        switch tab {
        case .today: .openedToday
        case .held: .openedHeld
        case .you: .openedYou
        case .world: .openedWorld
        case .settings: .openedSettings
        }
    }

    private static func page(_ tab: Tab) -> TabTaps.Page? {
        switch tab {
        case .today: .today
        case .held: .held
        case .you: .you
        case .world: .world
        case .settings: nil
        }
    }

    var body: some View {
        // Journal first (build 88): it's the tab the app opens to (build
        // 81), so it's leftmost as well as chosen.
        TabView(selection: selection) {
            MemoriesView()
                .darkRoomInk()
                // The journal is paper to the foot of the screen: the bar
                // sits on the page, and the page doesn't fade out above it.
                .solidTabBar(sideDock, floor: BookPaper.page, fades: false)
                .tabItem { Label(Tab.held.name, systemImage: Tab.held.symbol) }
                .tag(Tab.held)
            TodayFeedView(capturing: $capturing, sideDock: $sideDock)
                .darkRoomInk()
                .solidTabBar(sideDock)
                .tabItem { Label(Tab.today.name, systemImage: Tab.today.symbol) }
                .tag(Tab.today)
            ProfileView()
                .darkRoomInk()
                .solidTabBar(sideDock)
                .tabItem { Label(Tab.you.name, systemImage: Tab.you.symbol) }
                .tag(Tab.you)
            WorldTodayView()
                .darkRoomInk()
                .solidTabBar(sideDock)
                .tabItem { Label(Tab.world.name, systemImage: Tab.world.symbol) }
                .tag(Tab.world)
            SettingsView()
                .darkRoomInk()
                .solidTabBar(sideDock)
                .tabItem { Label(Tab.settings.name, systemImage: Tab.settings.symbol) }
                .tag(Tab.settings)
        }
        // The dock, flat (build 103): the system's bar keeps its place and
        // its insets, its glass is hidden, and this is drawn where it was.
        // A tap goes through `selection`, so a tap on the tab that's
        // showing still scrolls it to its top.
        .background {
            DockProbe(dock: $dock, tabs: Tab.allCases.count, tab: tab.rawValue, dark: scheme == .dark)
                .ignoresSafeArea()
        }
        .overlay {
            if let dock {
                FlatDock(
                    metrics: dock, items: Tab.allCases.map(\.item),
                    selected: tab.rawValue, journal: tab == .held
                ) { chosen in
                    if let chosen = Tab(rawValue: chosen) { selection.wrappedValue = chosen }
                }
            }
        }
        // A tap on the widget's medium or large size: Today, whatever tab
        // the app was left on (build 40).
        .onChange(of: state.todayAsked) { tab = .today }
        // The Journal widget: the Journal tab, at the day it asked for.
        .onChange(of: state.journalAsked) { tab = .held }
        // Asked before there were tabs (the app was opened by the widget).
        .onAppear { if state.journalDay != nil { tab = .held } }
        // The journal's pages, fetched ahead, so the tab opens on today's
        // page and not on a blank one that fills in.
        .task { await state.loadBook() }
        // A single ink above the tabs, as the dark room always had: the
        // three levels set inside each tab (`darkRoomInk`) reached the tab
        // bar's symbols and drew the selected one in ink instead of the
        // accent (the HCI audit, build 32).
        .foregroundStyle(DarkRoomInk.words)
        // A journal's notice with Stanley open (build 57): a banner sliding
        // down from the top; a tap opens its page.
        .overlay(alignment: .top) {
            if let notice = state.journalBanner {
                JournalBanner(notice: notice) { state.openJournalPage(notice) } dismiss: {
                    withAnimation(.easeOut(duration: 0.25)) { state.journalBanner = nil }
                }
                .id(notice.id)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: state.journalBanner)
        .onAppear {
            let state = self.state
            Push.shared.onJournalNotice = { notice in state.journalBanner = notice }
            Push.shared.onOpenJournalPage = { notice in state.openJournalPage(notice) }
            Push.shared.onOpenQuestion = { circleId in Task { await state.openQuestion(circleId: circleId) } }
            Push.shared.onQuestionNotice = { circleId in
                Task { @MainActor in if state.circle?.id == circleId { await state.loadQuestion() } }
            }
        }
    }
}

/// The tab bar on a floor of its own (build 31): the atmosphere's floor at
/// 95%, nearly solid, under the bar instead of whatever is scrolling past.
/// Over a photo the glass took on the photo's light and the selected tab's
/// ink vanished into it: the warm charcoal over a dark photo in light mode,
/// the warm white over a light one in dark mode (the QA audit). iOS 26's
/// floating glass bar ignores `toolbarBackground`, so there the floor is a
/// band laid under the bar, the height of the page's bottom inset, with a
/// short fade into the page at its top so it reads as the page and not a
/// slab; the glass then lies on the floor's own color, whatever's beneath.
/// Before iOS 26 the bar's own background takes the same floor. Not where
/// the bar is a dock down the side (the Duo's cover), which the page
/// already clears. The bar no longer folds to the current tab as Today
/// scrolls (build 17's `tabBarMinimizeBehavior(.onScrollDown)`): folded, it
/// left a small pill alone on an empty band, giving the page nothing back.
private struct SolidTabBar: ViewModifier {
    @AppStorage("stanley.atmosphere") private var raw = "auto"
    let sideDock: CGRect?
    /// The Journal tab's own floor: its paper.
    var paper: Color?
    /// Whether the page fades into a band of the floor under the bar.
    var fades = true

    func body(content: Content) -> some View {
        let floor = paper ?? Atmosphere.resolve(raw).palette.floor
        if #available(iOS 26, *) {
            content
                // The page stops a point short of the bar instead of running
                // under it (build 39). The glass decides light or dark from
                // the scrolling page beneath it, not from what's drawn over
                // that page: a near-black photo under the bar turned it dark
                // straight through the band below, and it stayed dark. With
                // nothing scrolling under it, the bar sits on the floor.
                .padding(.bottom, sideDock == nil ? 1 : 0)
                .background(floor.ignoresSafeArea())
                .overlay {
                // (Not over the journal: its page and its edge are drawn
                // on down behind the bar, and nothing scrolls there.)
                if sideDock == nil, fades {
                    GeometryReader { geo in
                        VStack(spacing: 0) {
                            Spacer(minLength: 0)
                            // The page fades into the floor over its last
                            // 20pt, so it doesn't end on a hard line.
                            LinearGradient(
                                colors: [floor.opacity(0), floor],
                                startPoint: .top, endPoint: .bottom
                            )
                            .frame(height: 20)
                            floor
                                .frame(height: geo.safeAreaInsets.bottom)
                        }
                        .ignoresSafeArea(edges: .bottom)
                    }
                    .ignoresSafeArea(.keyboard)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
        } else {
            content
                .toolbarBackground(floor.opacity(0.95), for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
        }
    }
}

private extension View {
    func solidTabBar(_ sideDock: CGRect?, floor: Color? = nil, fades: Bool = true) -> some View {
        modifier(SolidTabBar(sideDock: sideDock, paper: floor, fades: fades))
    }
}

/// The launch, when Stanley can't be reached. Without an answer nobody knows
/// whether this person has a circle, so instead of the circle gate (which it
/// used to fall through to, as if they had none) it says so and waits. It
/// opens by itself as soon as Stanley answers; Try Again only asks sooner.
private struct OfflineCover: View {
    @Environment(AppState.self) private var state
    @State private var trying = false

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.slash")
                .font(.title2)
                .foregroundStyle(.secondary)
                .padding(.bottom, 4)
            Text("Stanley can't be reached right now.")
                .font(.sectionTitle)
                .multilineTextAlignment(.center)
            Text("It opens by itself when you're back online.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                Task {
                    trying = true
                    await state.checkConnection()
                    trying = false
                }
            } label: {
                Group {
                    if trying {
                        ProgressView()
                    } else {
                        Text("Try again")
                    }
                }
                .font(.system(.body, design: .rounded).weight(.medium))
                .frame(minWidth: 120, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tint)
            .disabled(trying)
            .padding(.top, 10)
        }
        .padding(32)
        .frame(maxWidth: 420)
    }
}

/// An error said over whatever is showing, sheet or not, without closing it:
/// presented by UIKit from the topmost view controller. Tinted with the
/// atmosphere's accent, like every other alert in Stanley.
@MainActor
enum Spoken {
    static func alert(_ message: String, done: @escaping () -> Void) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        guard var top = scene?.keyWindow?.rootViewController else { done(); return }
        while let presented = top.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        // One thing said at a time: a second error while one is up waits for
        // nothing and is let go, as the old alert did.
        if top is UIAlertController { done(); return }
        let alert = UIAlertController(title: message, message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .cancel) { _ in done() })
        let raw = UserDefaults.standard.string(forKey: "stanley.atmosphere") ?? "auto"
        alert.view.tintColor = UIColor(Atmosphere.resolve(raw).palette.accent)
        top.present(alert, animated: true)
    }
}
