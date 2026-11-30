import Foundation

// What the Journal's landing calls new (build 88): its own file, apart
// from the views in `JournalLanding.swift`, so the tests can read it.
// Nothing here counts anything.

// MARK: - What's new

/// The pages of each circle's book this phone has seen on the landing, by
/// person and circle: what "since you last looked" is measured from. Kept
/// on the phone; the server is never told what anyone has read.
struct LandingSeen: Equatable {
    static let key = "stanley.landingSeen"

    private(set) var all: [String: [String: [String]]]

    init(raw: String) {
        all = (try? JSONDecoder().decode([String: [String: [String]]].self, from: Data(raw.utf8))) ?? [:]
    }

    var raw: String {
        (try? JSONEncoder().encode(all)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }

    /// What's been seen of a circle's book; nil before it was ever looked at.
    func seen(by person: String, in circle: String) -> Set<String>? {
        all[person]?[circle].map(Set.init)
    }

    /// The pages in hand, all seen. Only the last week is ever in hand, so
    /// what's kept stays small.
    mutating func mark(_ ids: [String], by person: String, in circle: String) {
        all[person, default: [:]][circle] = ids.sorted()
    }
}

enum LandingNews {
    /// How far back "since you last looked" reaches: the last week, as the
    /// circles' books are fetched for the landing.
    static var since: String {
        LocalDay.text(of: Calendar.current.date(byAdding: .day, value: -8, to: .now) ?? .now)
    }

    /// Every page in a stretch of a circle's book written by someone else.
    static func others(in days: [SharedDay]) -> [SharedPage] {
        days.flatMap { day in
            day.spreads.flatMap { [$0.left, $0.right].compactMap { $0 } } + day.singles
        }
        .filter { !$0.mine }
    }

    /// The ones not yet seen. Before a book was ever looked at, nothing in
    /// it is new: the first look sees everything already there.
    static func fresh(in days: [SharedDay], seen: Set<String>?) -> [SharedPage] {
        guard let seen else { return [] }
        return others(in: days).filter { !seen.contains($0.id) }
    }

    /// Who wrote them, newest first, each once.
    static func writers(of pages: [SharedPage]) -> [UserBrief] {
        var met = Set<String>()
        var writers: [UserBrief] = []
        for page in pages.sorted(by: { $0.day > $1.day }) {
            let key = page.writer.id ?? page.writer.displayName
            if met.insert(key).inserted { writers.append(page.writer) }
        }
        return writers
    }

    /// "Ruby wrote", "Ruby and Sam wrote": two names at most, however many
    /// wrote, and no word that stands for the rest ("and others" was one,
    /// until build 89). The faces beside them carry the rest.
    static func who(_ names: [String]) -> String {
        switch names.count {
        case 0: ""
        case 1: names[0]
        default: "\(names[0]) and \(names[1])"
        }
    }

    /// What VoiceOver says for the faces it can't see: every name, joined
    /// as a sentence joins them, and still no number.
    static func everyone(_ names: [String]) -> String {
        switch names.count {
        case 0: ""
        case 1: names[0]
        default: names.dropLast().joined(separator: ", ") + " and " + names[names.count - 1]
        }
    }
}
