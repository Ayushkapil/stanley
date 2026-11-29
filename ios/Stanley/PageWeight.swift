import CoreGraphics
import Foundation

/// How a page of the journal moves under a finger (build 87): with mass.
/// The design system's motion: the paper lags slightly behind the finger,
/// carries momentum when let go, and resists at the first and last page
/// rather than stopping dead. No curl. Pure arithmetic, so it's tested;
/// `PageTurner` in BookView.swift moves the pages by it.
enum PageWeight {
    /// The spring a page settles on: the design system's (response near
    /// 0.45 s, damping near 0.82), as a mass of 1 on a spring.
    static let response: Double = 0.45
    static let damping: Double = 0.82
    static var stiffness: Double { pow(2 * .pi / response, 2) }
    static var dampingCoefficient: Double { 4 * .pi * damping / response }

    /// How far behind the finger the paper runs: the time it takes to
    /// close most of the gap. Small, so it's felt and not seen as lag.
    static let lag: Double = 0.045

    /// Where the paper is a frame later, chasing the finger.
    static func follow(_ shown: CGFloat, toward finger: CGFloat, dt: Double) -> CGFloat {
        guard dt > 0 else { return shown }
        let closed = 1 - exp(-dt / lag)
        return shown + (finger - shown) * CGFloat(closed)
    }

    /// Past the first or last page the page gives a little and no more:
    /// the further it's pulled, the less it moves.
    static func resisted(_ pull: CGFloat, width: CGFloat) -> CGFloat {
        guard width > 0 else { return 0 }
        let give: CGFloat = 0.55
        let moved = (1 - 1 / (abs(pull) * give / width + 1)) * width * 0.5
        return pull < 0 ? -moved : moved
    }

    /// Where a page let go comes to rest: -1 turns on (toward today, the
    /// next page, which lies beneath), +1 turns back, 0 settles where it
    /// was. A throw carries: the page goes where its momentum would take
    /// it, so a flick turns a page a short drag wouldn't.
    static func settle(offset: CGFloat, velocity: CGFloat, width: CGFloat, hasNext: Bool, hasPrevious: Bool) -> Int {
        guard width > 0 else { return 0 }
        let carried = offset + velocity * 0.2
        let flick: CGFloat = 450
        if hasNext, offset <= 0, carried < -width / 2 || velocity < -flick { return -1 }
        if hasPrevious, offset >= 0, carried > width / 2 || velocity > flick { return 1 }
        return 0
    }

    /// The finger's speed, as the spring wants it: a fraction of the
    /// distance left per second. Held within reason, so a wild throw
    /// doesn't send a page through the floor.
    static func springVelocity(_ velocity: CGFloat, from offset: CGFloat, to rest: CGFloat) -> CGFloat {
        let left = rest - offset
        guard abs(left) > 1 else { return 0 }
        return min(max(velocity / left, -40), 40)
    }
}
