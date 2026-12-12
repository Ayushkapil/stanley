import CoreGraphics

/// Build 103: the Journal landing's page is as tall as what is on it.
///
/// It was a fixed height, the room between the day and the row of books,
/// whatever was written: an empty day was a tall blank sheet. Now an
/// empty day is a short card (the prompt's line and three more), a
/// written one grows a line at a time as the entry does, and the room it
/// used to fill is only the most it may take: past that it scrolls.
///
/// The arithmetic is here, apart from the views, so the tests can hold
/// it (`PageFitTests`). `BookLayout.fitted(to:)` makes the page from it.
enum PageFit {
    /// The fewest lines a page stands: the empty day's, the prompt's line
    /// and three under it. A written page is never shorter, so the card
    /// doesn't shrink when the first words go down.
    static let leastRows = 4

    /// The band at the card's foot, for the page's number. The whole
    /// book's page keeps 76pt there (`BookLayout.foot`: the inks and the
    /// "+" are pressed in it); the landing's holds a number and nothing
    /// that's pressed.
    static let foot: CGFloat = 32

    /// The whole lines that hold something `content` tall.
    static func rows(for content: CGFloat, pitch: CGFloat) -> Int {
        guard pitch > 0, content.isFinite, content > 0 else { return leastRows }
        // (Half a point's grace: a height that was rounded up on its way
        // here isn't another line.)
        return max(leastRows, Int(((content - 0.5) / pitch).rounded(.up)))
    }

    /// How tall the page is for that many lines, `top` being where its
    /// first line begins.
    static func height(rows: Int, top: CGFloat, pitch: CGFloat) -> CGFloat {
        top + CGFloat(max(rows, leastRows)) * pitch + foot
    }

    /// How tall the page is for something `content` tall.
    static func height(for content: CGFloat, top: CGFloat, pitch: CGFloat) -> CGFloat {
        height(rows: rows(for: content, pitch: pitch), top: top, pitch: pitch)
    }

    /// What's shown of it: all of it, up to the room there is.
    static func shown(_ fitted: CGFloat, room: CGFloat) -> CGFloat {
        min(fitted, max(room, 0))
    }

    /// Past the room, it scrolls.
    static func scrolls(_ fitted: CGFloat, room: CGFloat) -> Bool {
        fitted > room + 0.5
    }

    /// Two pages of a spread, one over the other, in `room`: each as tall
    /// as it stands if both fit; otherwise the shorter keeps its height
    /// and the longer takes what's left (and scrolls in it), or they
    /// share the room evenly when neither is short. A page with nothing
    /// on it (0) takes no room and no gap.
    static func stacked(left: CGFloat, right: CGFloat, room: CGFloat, gap: CGFloat) -> (left: CGFloat, right: CGFloat) {
        guard left > 0, right > 0 else { return (min(left, room), min(right, room)) }
        guard left + gap + right > room else { return (left, right) }
        let even = ((room - gap) / 2).rounded(.down)
        if right <= even { return (room - gap - right, right) }
        if left <= even { return (left, room - gap - left) }
        return (even, even)
    }
}

/// How tall each page of a spread stands on the landing when the two lie
/// one over the other (0: nothing is on it, and it takes no room).
struct SpreadFit: Hashable {
    let left: CGFloat
    let right: CGFloat
}
