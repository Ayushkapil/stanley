import UIKit

/// A suggestion for the page being written (build 63): one line of faint
/// handwriting over a new page, a tap putting it at the top of the page as
/// its first line, another suggestion a tap on the arrow beside it.
/// Ignored, it goes as the first word is written. Never stored, never
/// tracked, never counted. Until build 63 the prompts were a sheet behind
/// a toolbar item ("Prompts", the circle journal).
///
/// The words began as the circle's forty questions of the week
/// (`server/stanley/journal.py`, `QUESTIONS`), word for word. Since build
/// 95 they are the app's own, each shortened to one line: at the default
/// text size 22 of the forty were too long for the line on an iPhone 17
/// Pro and were never offered. The meaning of each is kept, in the same
/// order; the server's forty are as they were, since the weeks circles
/// answered them in are still read. `WritingPromptTests` fails if one is
/// written that doesn't fit.
enum WritingPrompt {
    static let all: [String] = [
        "What are you less sure of now?",
        "What moment would you live again?",
        "What did you want to say but didn't?",
        "What's this week's title, and why?",
        "What did you notice nobody else did?",
        "What felt heavy, and did it get lighter?",
        "How would others see your week?",
        "What conversation stayed with you?",
        "What would you rather leave behind?",
        "What small thing might matter more?",
        "Where did your mind wander this week?",
        "What's a first you had, however small?",
        "What's worth remembering in five years?",
        "What are you figuring out right now?",
        "Who were you closest to, and why?",
        "What made you feel most like yourself?",
        "What could you write but not yet say?",
        "What surprised you about yourself?",
        "What color would this week be?",
        "What are you slowly becoming?",
        "What should you be asking yourself?",
        "What did you let go of this week?",
        "How have you changed since Monday?",
        "What was your week in quiet moments?",
        "What do you hope is true next week?",
        "What are you pretending is fine?",
        "What got your time, and what took it?",
        "What's on your postcard to future you?",
        "What feeling did you have no word for?",
        "What are you building that no one sees?",
        "What mattered more than you expected?",
        "What do you keep coming back to?",
        "What would be this week's one photo?",
        "What are you unexpectedly grateful for?",
        "Honestly, where are you right now?",
        "What did you learn about your circle?",
        "What do you want but haven't admitted?",
        "What does rest look like for you now?",
        "What would you ask your circle?",
        "What would you tell last year's you?",
    ]

    /// The day's first suggestion: the same all day, the next one tomorrow
    /// (as the capture's `DailyPrompt` turns), skipping any that won't fit
    /// on one line. Nil when none does.
    static func first(
        on date: Date = .now, calendar: Calendar = .current, fits: (String) -> Bool = { _ in true }
    ) -> Int? {
        let day = LocalDay.number(of: date, calendar: calendar)
        let start = ((day % all.count) + all.count) % all.count
        return from(start, fits: fits)
    }

    /// Another suggestion: the next that fits, round again to the start.
    /// Nil when none does; the same one only when it's the only one.
    static func after(_ index: Int, fits: (String) -> Bool = { _ in true }) -> Int? {
        from((index + 1) % all.count, fits: fits)
    }

    // MARK: Its line

    /// The hand a suggestion is written in: the page's, a little smaller.
    static func font(hand: CGFloat) -> UIFont { BookHand.font(hand - 3) }

    /// The arrow beside it, its target square, and the gap between them.
    static let arrow: CGFloat = 44
    static let gap: CGFloat = 6

    /// How wide a suggestion is, at its full size, in the hand of a page
    /// whose writing is `hand` points.
    static func width(_ words: String, hand: CGFloat) -> CGFloat {
        (words as NSString).size(withAttributes: [.font: font(hand: hand)]).width
    }

    /// How much of a page's line of `line` points a suggestion may take:
    /// all but the arrow and the gap.
    static func across(_ line: CGFloat) -> CGFloat { line - arrow - gap }

    /// The narrowest line a suggestion is written on: the narrowest iPhone
    /// Stanley runs on (375 wide: an SE, a 13 mini), less the fore-edge
    /// (`BookLayout.edge`) and the page's two margins (`BookLayout.margin`
    /// at its least). What fits here at the default size fits every
    /// iPhone at its full size, with nothing shrunk.
    static let narrowestLine: CGFloat = 375 - 18 - 28 * 2

    private static func from(_ start: Int, fits: (String) -> Bool) -> Int? {
        (0..<all.count).lazy.map { (start + $0) % all.count }.first { fits(all[$0]) }
    }
}
