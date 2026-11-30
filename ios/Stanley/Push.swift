import UIKit
import UserNotifications

/// The three notices Stanley can send (the last-light notice, the evening
/// note and, since build 37, "{name} shared a moment"), and the phone's side
/// of reaching them: permission, and the APNs token
/// the server pushes to.
///
/// Permission is asked when someone turns a notice on, in Settings, not at
/// first launch: both are off by default, and a prompt for something nobody
/// has asked for is the opposite of quiet. Once allowed, the phone registers
/// with APNs at every launch (a token can change) and hands the token to
/// `onToken`, which sends it to the server.
@MainActor
final class Push: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Push()

    /// Set by the app: where a fresh token goes.
    var onToken: ((String) -> Void)?
    /// The last token APNs gave this phone, for removing it on sign-out.
    private(set) var token: String?

    func authorization() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Asks iOS, once; after that iOS answers from what the person chose.
    /// Words only: Stanley's notices make no sound and set no badge.
    func requestPermission() async -> Bool {
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])) ?? false
        if granted { UIApplication.shared.registerForRemoteNotifications() }
        return granted
    }

    /// At launch: register again if notifications are allowed, so the server
    /// has this phone's current token. Asks nothing.
    func refresh() async {
        let status = await authorization()
        if status == .authorized || status == .provisional {
            UIApplication.shared.registerForRemoteNotifications()
        }
    }

    func received(_ deviceToken: Data) {
        let hex = deviceToken.map { String(format: "%02x", $0) }.joined()
        token = hex
        onToken?(hex)
    }

    /// Which APNs the token is for: a build run from Xcode gets sandbox
    /// tokens, TestFlight and the App Store get production ones.
    nonisolated static var environment: String {
        #if DEBUG
        "sandbox"
        #else
        "production"
        #endif
    }

    /// Something written to you (build 59): a page for you ("Ruby wrote
    /// you a page", with the page's and its circle's ids) or a letter
    /// ("Ruby sent you a letter", with the letter's).
    struct JournalNotice: Equatable, Identifiable {
        enum About: Equatable {
            case page(id: String, circleId: String)
            case letter(id: String)
        }

        let id = UUID()
        let text: String
        let about: About

        var isLetter: Bool { if case .letter = about { true } else { false } }

        init(text: String, about: About) {
            self.text = text
            self.about = about
        }

        init?(_ route: NoticeRoute, text: String) {
            switch route {
            case let .page(id, circleId): about = .page(id: id, circleId: circleId)
            case let .letter(id): about = .letter(id: id)
            case .question, .none: return nil
            }
            self.text = text
        }

        init?(_ content: UNNotificationContent) {
            self.init(NoticeRoute(content.userInfo), text: Self.words(content))
        }

        static func words(_ content: UNNotificationContent) -> String {
            content.body.isEmpty ? content.title : content.body
        }
    }

    /// Set by the app: a journal's notice arrived with Stanley open (shown
    /// as Stanley's own banner), or was tapped (its page opened).
    var onJournalNotice: ((JournalNotice) -> Void)? {
        didSet { if let waiting = waitingBanner { waitingBanner = nil; onJournalNotice?(waiting) } }
    }
    var onOpenJournalPage: ((JournalNotice) -> Void)? {
        didSet { if let waiting = waitingOpen { waitingOpen = nil; onOpenJournalPage?(waiting) } }
    }
    /// A tap that arrived before the app was ready for it (a cold launch).
    private var waitingOpen: JournalNotice?
    private var waitingBanner: JournalNotice?

    fileprivate func banner(_ notice: JournalNotice) {
        if let onJournalNotice { onJournalNotice(notice) } else { waitingBanner = notice }
    }

    fileprivate func open(_ notice: JournalNotice) {
        if let onOpenJournalPage { onOpenJournalPage(notice) } else { waitingOpen = notice }
    }

    // A notice that arrives while Stanley is open still shows, quietly. A
    // journal's is Stanley's own banner, sliding down from the top, which
    // opens its page (build 57). The completion is called on the main
    // thread, as the tap's must be (build 92; `NoticeTap`).
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let content = notification.request.content
        let route = NoticeRoute(content.userInfo)
        let notice = JournalNotice(route, text: JournalNotice.words(content))
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                if let notice {
                    Push.shared.banner(notice)
                    completionHandler([])
                    return
                }
                // A nudge (build 86): its banner shows, and the question it's
                // about is fetched again, so Today isn't left as it was.
                if case let .question(circle) = route { Push.shared.onQuestionNotice?(circle) }
                completionHandler([.banner, .list])
            }
        }
    }

    /// A tap on "{name} is still waiting on you" (build 85): Today, in that
    /// circle. Set by the app; a tap before it's ready waits.
    var onOpenQuestion: ((String) -> Void)? {
        didSet { if let waiting = waitingQuestion { waitingQuestion = nil; onOpenQuestion?(waiting) } }
    }
    private var waitingQuestion: String?

    /// Set by the app: a nudge arrived with Stanley open (build 86). Nothing
    /// waits for this one; a cold launch loads the question anyway.
    var onQuestionNotice: ((String) -> Void)?

    fileprivate func open(question circleId: String) {
        if let onOpenQuestion { onOpenQuestion(circleId) } else { waitingQuestion = circleId }
    }

    // A notice tapped: a journal's opens its page, a nudge opens Today.
    // Not `async`: Swift would call iOS's completion off the main thread,
    // which crashed every tap in builds 57 to 91 (`NoticeTap`).
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let content = response.notification.request.content
        let text = JournalNotice.words(content)
        NoticeTap.handle(content.userInfo, open: { route in Push.shared.open(route, text: text) }, done: completionHandler)
    }

    func open(_ route: NoticeRoute, text: String) {
        if case let .question(circle) = route {
            open(question: circle)
        } else if let notice = JournalNotice(route, text: text) {
            open(notice)
        }
    }
}

/// UIKit's half of push: the token arrives through the app delegate.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = Push.shared
        return true
    }

    /// Upright, but for the journals' covers (`Turning`, build 58).
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        MainActor.assumeIsolated { Turning.allowed }
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task { @MainActor in Push.shared.received(deviceToken) }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        // No token, no push: the notices are still logged on the server, and
        // the next launch tries again. Nothing to tell anyone.
    }
}
