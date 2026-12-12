import SwiftUI
import UIKit

/// The dock, flat (build 103). iOS 26 draws a tab bar as a pill of glass
/// with a lit capsule behind the selected tab, and gives an app no way to
/// say otherwise; it was the one glossy thing left on a matte screen. So
/// the system's bar stays where it is, holding the page's bottom inset and
/// every position that hangs off it, and only its glass is made invisible
/// (`DockProbe`); `FlatDock` is drawn in the place it had.
///
/// If the bar can't be found (a later iOS builds it another way), nothing
/// is hidden and nothing is drawn: the system's bar is left as it was.

/// One tab of the dock.
struct DockItem: Identifiable, Equatable {
    let id: Int
    let name: String
    let symbol: String
}

/// A flat fill, one hairline on the edge that faces the page (its top
/// along the foot of a phone, its leading edge down the Duo's side), and
/// five marks drawn in line, none filled. The tab that's showing is in
/// ink and the others in a fainter ink of the same weight: no shape
/// behind it, no glass, no shadow.
struct FlatDock: View {
    let metrics: DockMetrics
    let items: [DockItem]
    let selected: Int
    /// The Journal tab is drawn in its own grays (`EInk`); the other tabs
    /// keep the app's palette.
    let journal: Bool
    let choose: (Int) -> Void

    @AppStorage("stanley.atmosphere") private var raw = "auto"

    /// The marks' size, and a line weight close to the page's rules.
    private static let mark = Font.system(size: 21, weight: .thin)
    private static let name = Font.system(size: 10, weight: .medium)
    /// A phone on its side: a smaller mark, its name beside it.
    private static let smallMark = Font.system(size: 18, weight: .thin)
    private static let besideName = Font.system(size: 12, weight: .medium)

    private var fill: Color {
        journal ? EInk.page.color : Atmosphere.resolve(raw).palette.card
    }

    private var hairline: Color {
        journal ? EInk.hairline.color : Atmosphere.resolve(raw).palette.edge
    }

    private func ink(_ on: Bool) -> Color {
        if journal { return on ? EInk.ink.color : EInk.inkFaint.color }
        return on ? DarkRoom.ink : DarkRoom.quiet
    }

    var body: some View {
        GeometryReader { geo in
            let origin = geo.frame(in: .global).origin
            let frame = metrics.frame.offsetBy(dx: -origin.x, dy: -origin.y)
            let words = DockRules.words(metrics)
            ZStack(alignment: .topLeading) {
                fill
                    .overlay(alignment: metrics.vertical ? .leading : .top) {
                        Rectangle()
                            .fill(hairline)
                            .frame(
                                width: metrics.vertical ? EInk.line : nil,
                                height: metrics.vertical ? nil : EInk.line
                            )
                    }
                    .clipShape(RoundedRectangle(cornerRadius: metrics.vertical ? EInk.pageCorner : 0))
                    .frame(width: frame.width, height: frame.height)
                    .offset(x: frame.minX, y: frame.minY)
                    .accessibilityHidden(true)
                ForEach(Array(zip(items, metrics.slots)), id: \.0.id) { item, slot in
                    tab(item, words: words)
                        .frame(width: slot.width, height: slot.height)
                        .offset(x: slot.minX - origin.x, y: slot.minY - origin.y)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }

    private func tab(_ item: DockItem, words: DockRules.Words) -> some View {
        let on = item.id == selected
        return Button {
            choose(item.id)
        } label: {
            Group {
                switch words {
                case .under:
                    VStack(spacing: 2) {
                        mark(item, Self.mark).frame(height: 28)
                        name(item, Self.name).frame(height: 12)
                    }
                case .beside:
                    HStack(spacing: 5) {
                        mark(item, Self.smallMark)
                        name(item, Self.besideName)
                    }
                case .none:
                    mark(item, Self.mark)
                }
            }
            .foregroundStyle(ink(on))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.name)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityShowsLargeContentViewer {
            Label(item.name, systemImage: item.symbol)
        }
    }

    /// Drawn in line whichever tab is showing: the system fills the
    /// selected one, and this never does.
    private func mark(_ item: DockItem, _ font: Font) -> some View {
        Image(systemName: item.symbol)
            .symbolVariant(.none)
            .font(font)
    }

    private func name(_ item: DockItem, _ font: Font) -> some View {
        Text(item.name)
            .font(font)
            .lineLimit(1)
            .fixedSize()
    }
}

/// Finds the system's tab bar, makes its glass invisible, and says where
/// it was. Laid behind the tabs, the size of the screen.
///
/// The bar is found by the names iOS gives its parts ("TabBar…Platter",
/// the pill; "Tab…Button", a tab): on an iPhone the pill is inside the
/// public `UITabBar`, which is what's hidden; on the Duo the dock is a
/// glass view of its own beside other controls (the Journal's Letters
/// button is its neighbour), so only the glass exactly round the pill is.
/// Hidden means alpha 0: the bar keeps its place in the layout and its
/// insets, takes no touches, and is out of VoiceOver's way. It's looked at
/// again once a second, because iOS rebuilds the bar when the phone
/// turns, the Duo folds or the appearance changes.
struct DockProbe: UIViewRepresentable {
    @Binding var dock: DockMetrics?
    let tabs: Int
    /// What could have rebuilt the bar: the tab showing, light or dark.
    let tab: Int
    let dark: Bool

    func makeUIView(context: Context) -> Probe {
        let probe = Probe()
        probe.isUserInteractionEnabled = false
        probe.isAccessibilityElement = false
        return probe
    }

    func updateUIView(_ probe: Probe, context: Context) {
        probe.count = tabs
        probe.report = { found in
            if dock != found { dock = found }
        }
        probe.lookSoon()
    }

    static func dismantleUIView(_ probe: Probe, coordinator: ()) {
        probe.stop()
    }

    final class Probe: UIView {
        var report: (DockMetrics?) -> Void = { _ in }
        var count = 0
        private weak var cover: UIView?
        private var told: DockMetrics?
        private var timer: Timer?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            timer?.invalidate()
            timer = nil
            guard window != nil else { return restore() }
            look()
            lookSoon()
            let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.look() }
            timer.tolerance = 0.3
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            look()
            lookSoon()
        }

        func stop() {
            timer?.invalidate()
            timer = nil
            restore()
        }

        /// Now, and again shortly: the bar can be laid out a moment after
        /// the page is.
        func lookSoon() {
            for delay in [0.0, 0.15, 0.5] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.look() }
            }
        }

        private func look() {
            guard let window else { return }
            guard let found = find(in: window) else {
                restore()
                return tell(nil)
            }
            if cover !== found.cover { restore() }
            cover = found.cover
            if found.cover.alpha != 0 { found.cover.alpha = 0 }
            if !found.cover.accessibilityElementsHidden { found.cover.accessibilityElementsHidden = true }
            tell(found.metrics)
        }

        /// The glass to hide and where the dock goes, or nothing.
        private func find(in window: UIWindow) -> (cover: UIView, metrics: DockMetrics)? {
            // Before iOS 26 the bar is flat already and built differently.
            guard #available(iOS 26, *), count > 0,
                  let tabs = Self.tabs(window.rootViewController), !tabs.tabBar.isHidden,
                  let bar = Self.platter(in: tabs), Self.shown(bar, under: tabs.view),
                  let cover = Self.cover(of: bar, in: tabs) else { return nil }
            let buttons = Self.buttons(in: bar).map { $0.convert($0.bounds, to: nil) }
            guard let metrics = DockRules.metrics(
                bar: bar.convert(bar.bounds, to: nil), buttons: buttons,
                window: window.bounds, count: count
            ) else { return nil }
            return (cover, metrics)
        }

        /// The system's bar, as it was.
        private func restore() {
            cover?.alpha = 1
            cover?.accessibilityElementsHidden = false
            cover = nil
        }

        /// Told after this pass, not during it: this can run inside a
        /// layout, where SwiftUI's state mustn't be written.
        private func tell(_ metrics: DockMetrics?) {
            guard told != metrics else { return }
            told = metrics
            DispatchQueue.main.async { [weak self] in
                guard let self, self.told == metrics else { return }
                self.report(metrics)
            }
        }

        private static func name(_ view: UIView) -> String { String(describing: type(of: view)) }

        private static func tabs(_ from: UIViewController?) -> UITabBarController? {
            guard let from else { return nil }
            if let found = from as? UITabBarController { return found }
            for child in from.children {
                if let found = tabs(child) { return found }
            }
            return nil
        }

        /// The pill the tabs are on: the innermost view named for it,
        /// looked for beside the tabs' pages, never inside them.
        private static func platter(in tabs: UITabBarController) -> UIView? {
            let page = tabs.selectedViewController?.viewIfLoaded
            for chrome in tabs.view.subviews.reversed() {
                if let page, page.isDescendant(of: chrome) { continue }
                if let found = platter(under: chrome) { return found }
            }
            return nil
        }

        private static func platter(under view: UIView) -> UIView? {
            for sub in view.subviews where !(sub is UIScrollView) {
                let name = name(sub)
                if name.contains("TabBar"), name.contains("Platter") {
                    return platter(under: sub) ?? sub
                }
                if let found = platter(under: sub) { return found }
            }
            return nil
        }

        private static func buttons(in bar: UIView) -> [UIView] {
            var found: [UIView] = []
            var stack = bar.subviews
            while let view = stack.popLast() {
                guard !view.isHidden else { continue }
                let name = name(view)
                if name.contains("Tab"), name.contains("Button") {
                    found.append(view)
                } else {
                    stack.append(contentsOf: view.subviews)
                }
            }
            return found
        }

        /// Not hidden, nor inside anything hidden. (Alpha isn't asked:
        /// alpha 0 is how this hides the bar itself.)
        private static func shown(_ view: UIView, under root: UIView) -> Bool {
            var up: UIView? = view
            while let here = up, here !== root {
                if here.isHidden { return false }
                up = here.superview
            }
            return up === root
        }

        /// What to hide so the pill's glass goes and nothing else does.
        private static func cover(of bar: UIView, in tabs: UITabBarController) -> UIView? {
            if bar.isDescendant(of: tabs.tabBar) { return tabs.tabBar }
            let frame = bar.convert(bar.bounds, to: nil)
            var up = bar.superview
            while let view = up, view !== tabs.view {
                if name(view).contains("Glass") {
                    let around = view.convert(view.bounds, to: nil)
                    let same = abs(around.minX - frame.minX) < 2 && abs(around.minY - frame.minY) < 2
                        && abs(around.maxX - frame.maxX) < 2 && abs(around.maxY - frame.maxY) < 2
                    return same ? view : nil
                }
                up = view.superview
            }
            return nil
        }
    }
}
