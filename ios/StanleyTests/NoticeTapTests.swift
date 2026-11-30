import XCTest

/// Build 92: a tap on each kind of notice, from a background thread as iOS
/// can call a notification delegate from, opens where it should and then
/// calls iOS's completion, both on the main thread. Builds 57 to 91 called
/// that completion off the main thread, which crashes the app.
/// The payloads are the server's (`notifications.py`). Compiled with
/// `NoticeTap.swift`.
final class NoticeTapTests: XCTestCase {
    /// A tap, handled as the delegate hands it on: what was opened, and
    /// whether opening and the completion came on the main thread, in order.
    private func tap(_ info: [AnyHashable: Any], file: StaticString = #filePath, line: UInt = #line) -> NoticeRoute? {
        let opened = expectation(description: "opened")
        let finished = expectation(description: "completion called")
        var route: NoticeRoute?
        DispatchQueue.global(qos: .userInitiated).async {
            XCTAssertFalse(Thread.isMainThread)
            NoticeTap.handle(info, open: { r in
                XCTAssertTrue(Thread.isMainThread, "opened on the main thread", file: file, line: line)
                route = r
                opened.fulfill()
            }, done: {
                XCTAssertTrue(Thread.isMainThread, "UIKit asserts the main thread in the completion", file: file, line: line)
                finished.fulfill()
            })
        }
        wait(for: [opened, finished], timeout: 2, enforceOrder: true)
        return route
    }

    func testAPageWrittenToYouOpensThatPage() {
        let route = tap(["aps": ["alert": ["body": "Ruby wrote you a page"]], "journal_page": "p1", "circle_id": "c1"])
        XCTAssertEqual(route, .page(id: "p1", circleId: "c1"))
    }

    func testALetterOpensThatLetter() {
        let route = tap(["aps": ["alert": ["body": "Ruby sent you a letter"]], "letter": "l1"])
        XCTAssertEqual(route, .letter(id: "l1"))
    }

    func testANudgeOpensTheQuestionsCircle() {
        let route = tap(["aps": ["alert": ["body": "Ruby is still waiting on you"]], "circle_id": "c1", "question_day": "2026-11-30"])
        XCTAssertEqual(route, .question(circleId: "c1"))
    }

    /// Circle Posts, and likewise last light, the evening digest and the
    /// two reminders: no data, Stanley opens as it was, and the completion
    /// is still called on the main thread (these crashed too).
    func testCirclePostsOpensStanleyAsItWas() {
        XCTAssertEqual(tap(["aps": ["alert": ["body": "Ruby shared a moment"]]]), NoticeRoute.none)
        XCTAssertEqual(tap([:]), NoticeRoute.none)
    }

    /// Half a page's data is no page, and a letter's id isn't a page's.
    func testDataThatIsntWholeOpensNothingInParticular() {
        XCTAssertEqual(NoticeRoute(["journal_page": "p1"]), NoticeRoute.none)
        XCTAssertEqual(NoticeRoute(["question_day": "2026-11-30"]), NoticeRoute.none)
        XCTAssertEqual(NoticeRoute(["journal_page": 7, "circle_id": "c1"]), NoticeRoute.none)
        XCTAssertEqual(NoticeRoute(["letter": "l1", "circle_id": "c1"]), .letter(id: "l1"))
    }
}
