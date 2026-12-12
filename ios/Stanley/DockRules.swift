import CoreGraphics

/// Where the flat dock lies (build 103): the place the system's tab bar
/// had, measured from it, so nothing on any screen moves.
struct DockMetrics: Equatable {
    /// The dock's own rectangle, in the window.
    var frame: CGRect
    /// A rectangle for each tab, in the tabs' order, in the window.
    var slots: [CGRect]
    /// Down the side (the Duo), not along the foot of the screen.
    var vertical: Bool
}

/// The arithmetic of the flat dock, with no views in it, so tests can
/// hold it.
enum DockRules {
    /// The system's bar holds its tabs a little inside its own edge.
    static let inset: CGFloat = 4
    /// A tab this tall has room for its name under its mark.
    static let tall: CGFloat = 48
    /// A tab this wide, in a bar too short for that, has its name beside.
    static let wide: CGFloat = 64

    /// Where a tab's name goes.
    enum Words: Equatable { case under, beside, none }

    /// A bar taller than it is wide runs down the side.
    static func vertical(_ bar: CGRect) -> Bool { bar.height > bar.width }

    /// What the dock fills. Down the side it's the bar's own rectangle;
    /// along the foot it's the full width of the screen, from the bar's
    /// top to the screen's bottom, since a flat bar has no pill to float.
    static func frame(bar: CGRect, window: CGRect) -> CGRect {
        guard !vertical(bar) else { return bar }
        return CGRect(
            x: window.minX, y: bar.minY,
            width: window.width, height: max(window.maxY - bar.minY, 0)
        )
    }

    /// One rectangle a tab, in order along the bar. The system keeps more
    /// than one set of buttons (one under its selection, one over), so the
    /// same rectangle arrives twice; and if what arrives isn't one a tab,
    /// the bar is divided evenly instead.
    static func slots(buttons: [CGRect], bar: CGRect, count: Int) -> [CGRect] {
        guard count > 0 else { return [] }
        let down = vertical(bar)
        func start(_ rect: CGRect) -> CGFloat { down ? rect.minY : rect.minX }
        var found: [CGRect] = []
        for rect in buttons.sorted(by: { start($0) < start($1) }) where !rect.isEmpty {
            if let last = found.last, abs(start(last) - start(rect)) < 1 { continue }
            found.append(rect)
        }
        if found.count == count { return found }
        let inner = bar.insetBy(dx: inset, dy: inset)
        guard inner.width > 0, inner.height > 0 else { return [] }
        return (0..<count).map { index in
            if down {
                let each = inner.height / CGFloat(count)
                return CGRect(x: inner.minX, y: inner.minY + each * CGFloat(index), width: inner.width, height: each)
            }
            let each = inner.width / CGFloat(count)
            return CGRect(x: inner.minX + each * CGFloat(index), y: inner.minY, width: each, height: inner.height)
        }
    }

    /// The whole of it, or nothing if the bar isn't somewhere a dock could
    /// be: then the system's own bar is left as it is.
    static func metrics(bar: CGRect, buttons: [CGRect], window: CGRect, count: Int) -> DockMetrics? {
        guard !bar.isEmpty, !window.isEmpty, window.intersects(bar) else { return nil }
        let slots = slots(buttons: buttons, bar: bar, count: count)
        guard slots.count == count else { return nil }
        return DockMetrics(frame: frame(bar: bar, window: window), slots: slots, vertical: vertical(bar))
    }

    /// Where a tab says its name, which is where the system's bar said
    /// it: under the mark along the foot of an upright phone, beside it in
    /// the short bar of a phone on its side, and not at all down the Duo's
    /// side, where the mark stands alone.
    static func words(_ metrics: DockMetrics) -> Words {
        guard !metrics.vertical else { return .none }
        if (metrics.slots.map(\.height).min() ?? 0) >= tall { return .under }
        return (metrics.slots.map(\.width).min() ?? 0) >= wide ? .beside : .none
    }
}
