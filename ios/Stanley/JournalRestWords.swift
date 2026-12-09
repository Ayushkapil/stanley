import Foundation

// The words of the Journal at rest and its cover detail (build 99),
// Foundation only so the unit tests read them as they are.

/// What the landing at rest says, on screen or to VoiceOver. The tests read
/// every one: no number, no count.
enum RestWords {
    static let nextBook = "Next Book"
    static let previousBook = "Previous Book"
    static let openMonth = "Open Month"
    static let showNew = "Show What's New"
    static let showTabs = "Show the Tabs"
    static let closeMonth = "Back to Today's Page"
    static let closeSheet = "Close"
    static let newHere = "Something new while you were away"
    static let hintAcross = "Swipe across for your other books"
    static let hintDown = "Pull down for the month"
    static let hintUp = "Push up for what's new"

    static let words: [String] = [
        nextBook, previousBook, openMonth, showNew, showTabs, closeMonth, closeSheet, newHere,
        hintAcross, hintDown, hintUp,
    ]
}

/// The cover detail's own words.
enum CoverDetailWords {
    static let back = "Back to the Month"
    static let books = "Books"
    static let booksHint = "Chooses another book"
    static let words = [back, books, booksHint]
}
