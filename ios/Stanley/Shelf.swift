import Foundation

// The two kinds of book, kept apart (build 87). Your own book ("Mine")
// holds the pages you've kept to yourself; a page you've shared, with a
// circle or with one person in it, is in that circle's shared journal
// ("Ours") and only there. Until build 87 a shared page stayed in your own
// book as well, so turning back through Mine came upon the pages of Ours
// among your private ones. They're separate books; there's no way to put
// them together, by design.

enum Shelf {
    /// The written pages of your own book: the ones nobody else reads.
    static func mine(_ pages: [DayPage]) -> [DayPage] {
        pages.filter { !$0.isShared }
    }

    /// The days of your own book with a page written in it.
    static func writtenDays(_ pages: [DayPage]) -> Set<String> {
        Set(mine(pages).map(\.day))
    }

    /// A day's page in one book (build 87: a day has a page in each). Nil
    /// `circle`: your own book's; a circle's id: the page you shared there
    /// that day, with the whole circle or one person in it.
    static func page(on day: String, in circle: String?, of pages: [DayPage]) -> DayPage? {
        pages.first { page in
            guard page.day == day else { return false }
            guard let circle else { return !page.isShared }
            return page.isShared && page.circleId == circle
        }
    }

    /// The question days in a circle's book (build 87; they were in your
    /// own): that circle's only, revealed or waiting with your answer.
    /// Your own book has none.
    static func questions(_ days: [QuestionDay], in circle: String?) -> [QuestionDay] {
        guard let circle else { return [] }
        return days.filter { $0.circle.id == circle && !$0.answers.isEmpty }
    }

    /// The days of `/me/questions` as the books take them: those waiting
    /// on the reveal (your answer alone) first, then the revealed.
    static func questionDays(_ page: QuestionDaysPage) -> [QuestionDay] {
        let revealed = Set(page.days.map(\.id))
        let waiting = (page.pending ?? []).map {
            QuestionDay(circle: $0.circle, question: $0.question, answers: [$0.answer], pending: true)
        }
        return waiting.filter { !revealed.contains($0.id) } + page.days
    }

    /// The ids of the written pages in a circle's shared journal, in the
    /// order it's read: each day's spreads, left then right, then its
    /// pages for one person.
    static func ours(_ days: [SharedDay]) -> [String] {
        days.flatMap { day in
            day.spreads.flatMap { [$0.left.id] + [$0.right?.id].compactMap { $0 } } + day.singles.map(\.id)
        }
    }

    /// Where a turn from a page lands: the page before or after it in the
    /// same book, or nowhere past its first or last page. A book never
    /// turns into another.
    static func turn(from at: Int, by step: Int, count: Int) -> Int? {
        let target = at + step
        return (0..<count).contains(target) ? target : nil
    }
}
