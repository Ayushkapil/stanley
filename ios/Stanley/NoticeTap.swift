import Foundation

/// Where a notice goes when it's tapped (build 92), read from the data the
/// server sets beside the alert (`notifications.py`): a page written to you
/// (`journal_page`, `circle_id`), a letter (`letter`), a nudge (`circle_id`,
/// `question_day`). Every other notice (Circle Posts, last light, the
/// evening digest, the reminders) carries nothing and opens Stanley as it
/// was.
enum NoticeRoute: Equatable, Sendable {
    case page(id: String, circleId: String)
    case letter(id: String)
    case question(circleId: String)
    case none

    init(_ info: [AnyHashable: Any]) {
        if info["question_day"] != nil, let circle = info["circle_id"] as? String {
            self = .question(circleId: circle)
        } else if let page = info["journal_page"] as? String, let circle = info["circle_id"] as? String {
            self = .page(id: page, circleId: circle)
        } else if let letter = info["letter"] as? String {
            self = .letter(id: letter)
        } else {
            self = .none
        }
    }
}

/// A notice tapped, handed on from whatever thread iOS called from.
///
/// The completion iOS hands the delegate must be called on the main thread:
/// UIKit updates the app's snapshot and state restoration in it, and asserts
/// the main thread there. Builds 57 to 91 wrote the delegate as a
/// `nonisolated async` method, so Swift called the completion wherever the
/// method finished, a background thread, and a tap on any notice crashed
/// the app (`NSInternalInconsistencyException`, most visibly from a cold
/// launch). Here the route is opened and the completion called on the main
/// thread, in that order.
enum NoticeTap {
    static func handle(
        _ info: [AnyHashable: Any],
        open: @escaping @MainActor (NoticeRoute) -> Void,
        done: @escaping () -> Void
    ) {
        let route = NoticeRoute(info)
        DispatchQueue.main.async {
            MainActor.assumeIsolated { open(route) }
            done()
        }
    }
}
