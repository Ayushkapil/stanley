import SwiftUI

// The Journal's landing (build 88, from the brief of 2026-11-29, "Make the
// Journal tab open on today's page"; board L2). Since build 100 the landing
// is glass (`GlassLanding`, board G1); what's here is what's been written
// since you last looked, said in one line in the hand beneath the book, and
// absent on a quiet day. The day's standing question isn't news (build 100):
// only what someone wrote since you last opened the book is.
//
// Nothing here counts anything. Who wrote is said as faces and at most two
// names ("Ruby and Sam wrote in Third Floor"; build 89 took out "…and
// others", a worded count): the faces carry the rest. A letter is "a
// letter". The unread dot is a presence. A
// quiet circle (Quiet This Circle) has neither dot nor row.

/// One row of the strip.
struct LandingRow: Identifiable, Hashable {
    enum Kind: Hashable {
        /// Someone wrote in a circle's book: opens it at the first new page.
        case wrote(circleId: String, firstPage: String?)
        /// A letter to you whose day has come.
        case letter(String)
    }

    let kind: Kind
    var faces: [UserBrief] = []
    /// What's said: in the circle's name, bold.
    let text: AttributedString
    /// What VoiceOver says.
    let spoken: String

    var id: String {
        switch kind {
        case .wrote(let circle, _): "w-\(circle)"
        case .letter(let id): "l-\(id)"
        }
    }
}
