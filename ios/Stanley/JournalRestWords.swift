import Foundation

// The words of the Journal's landing and its cover detail (build 99; the
// landing is glass since build 100), Foundation only so the unit tests read
// them as they are.

/// The day in words, as the hand writes it on the landing's day pill:
/// "Wednesday", and under it "the second of December". VoiceOver reads a
/// calendar's day the same way (build 100).
enum DayInWords {
    private static let ordinals = [
        "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth",
        "eleventh", "twelfth", "thirteenth", "fourteenth", "fifteenth", "sixteenth", "seventeenth",
        "eighteenth", "nineteenth", "twentieth", "twenty-first", "twenty-second", "twenty-third",
        "twenty-fourth", "twenty-fifth", "twenty-sixth", "twenty-seventh", "twenty-eighth",
        "twenty-ninth", "thirtieth", "thirty-first",
    ]

    static func weekday(_ date: Date, calendar: Calendar = .current) -> String {
        let symbols = calendar.weekdaySymbols
        return symbols[(calendar.component(.weekday, from: date) - 1) % symbols.count]
    }

    static func date(_ date: Date, calendar: Calendar = .current) -> String {
        let day = calendar.component(.day, from: date)
        let month = calendar.monthSymbols[calendar.component(.month, from: date) - 1]
        return "the \(ordinals[max(0, min(day - 1, ordinals.count - 1))]) of \(month)"
    }
}

/// What the landing says, on screen or to VoiceOver. The tests read every
/// one: no number, no count.
enum RestWords {
    static let nextBook = "Next Book"
    static let previousBook = "Previous Book"
    static let openMonth = "Open Month"
    static let closeMonth = "Back to Today"
    static let openBook = "Opens this book at today"
    static let write = "Write"
    static let writeHint = "Writes today's page in this book"

    static let words: [String] = [nextBook, previousBook, openMonth, closeMonth, openBook, write, writeHint]
}

/// The cover detail's own words.
enum CoverDetailWords {
    static let back = "Back to the Month"
    static let books = "Books"
    static let booksHint = "Chooses another book"
    static let words = [back, books, booksHint]
}
