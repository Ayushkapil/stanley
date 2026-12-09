import PhotosUI
import SwiftUI
import UIKit

// The Journal tab (build 46): the pages themselves. There's no cover and
// nothing to open: the tab lands on today's page, and a swipe to the right
// turns back through everything before it. Pages turn with weight (build
// 87; until then the system's page curl): the paper runs a little behind
// the finger, carries on when thrown, and gives at the first and last page
// (`PageWeight`). Along the foot of the page, either side of its number,
// are Letters and the circle's questions, which aren't pages (build 49;
// build 48 had them at the head of the page, build 46 as paper tabs at its
// edge). Down the right of the page is the rest of the book seen edge-on,
// with a ribbon to drag back through time and the months marked along it.
// A pinch in lays the pages out small.

// MARK: - Turning pages

/// One page, hosted.
private final class PageHost: UIHostingController<AnyView> {
    let pageID: String

    init(pageID: String, root: AnyView) {
        self.pageID = pageID
        super.init(rootView: root)
        // The page lays itself out to the screen's safe edges by hand
        // (`BookLayout`); the host adds none of its own.
        safeAreaRegions = []
        view.backgroundColor = PagePaper.pageUI
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }
}

/// The pages, in a view a little wider than them: the strip down the right
/// is the book's fore-edge, drawn over it by `BookEdge`. The pages stop
/// short of it, so it stays put while they turn; the gestures are on the
/// whole of it, so a swipe begun at the very edge of the screen still turns
/// a page.
private final class TurnerHost: UIViewController {
    /// Where the pages lie, clipped at the fore-edge.
    let sheet = UIView()
    var laidOut: () -> Void = {}
    /// The fore-edge's width: none on the landing (build 88), where the page
    /// is a page alone, with no ribbon.
    let edge: CGFloat

    init(edge: CGFloat) {
        self.edge = edge
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        sheet.translatesAutoresizingMaskIntoConstraints = false
        sheet.clipsToBounds = true
        // Past the first and last page, what shows under the page pulled
        // aside: more paper, the book's own.
        sheet.backgroundColor = PagePaper.pageUI
        view.addSubview(sheet)
        NSLayoutConstraint.activate([
            sheet.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheet.topAnchor.constraint(equalTo: view.topAnchor),
            sheet.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            sheet.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -edge),
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        laidOut()
    }
}

/// The pages, turning, with weight (build 87; until then the system's page
/// curl). A page is paper with mass (`PageWeight`): it runs a little behind
/// the finger, lifting off the next page, which lies beneath it; the page
/// before comes back over it from the left. Let go, it carries on as it was
/// thrown and settles on a spring; at the first and last page it gives a
/// little and comes back. With Reduce Motion the page doesn't move under
/// the finger: a swipe changes it in place, with a fade.
private struct PageTurner: UIViewControllerRepresentable {
    let ids: [String]
    /// Changes when anything on any page does, so pages kept ready on
    /// either side are made again.
    let version: Int
    /// The page to show, by name. A position would mean a different page
    /// the moment pages arrived ahead of it (a photo kept, a letter opened,
    /// the rest of the book still loading); a name doesn't.
    @Binding var current: String?
    /// Whether pages move under the finger: not with Reduce Motion.
    let moves: Bool
    /// Whether going to a page (a tap on the tab, a letter picked) turns a
    /// page to get there. Not while the ribbon is being dragged.
    let animatesJumps: Bool
    let page: (Int) -> AnyView
    var onTurn: () -> Void = {}
    var onPinchIn: () -> Void = {}
    /// The ribbon is being dragged: how far down the page the finger is.
    var onScrub: (CGFloat) -> Void = { _ in }
    var onScrubEnd: () -> Void = {}
    /// A swipe down from anywhere on the page: the book is shut (build 52).
    var onClose: () -> Void = {}
    /// Whether a drag down shuts the book: not on the landing, where there's
    /// nothing to shut and, at the accessibility sizes, a drag down scrolls.
    var shuts = true
    /// The fore-edge beside the pages; 0 on the landing, which has none.
    var edge: CGFloat = BookLayout.edge

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> TurnerHost {
        let coordinator = context.coordinator
        let host = TurnerHost(edge: edge)
        host.loadViewIfNeeded()
        coordinator.host = host
        host.laidOut = { [weak coordinator] in coordinator?.laidOut() }

        // A drag up or down the fore-edge moves the ribbon. The page turn
        // waits to hear it isn't one, which it knows on the first movement.
        let scrub = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.scrubbed(_:)))
        scrub.delegate = coordinator
        scrub.maximumNumberOfTouches = 1
        host.view.addGestureRecognizer(scrub)
        coordinator.scrub = scrub

        // A drag straight down, anywhere but the fore-edge, shuts the book.
        // The page turn waits to hear it isn't one, as it does the ribbon.
        let shut = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.shutting(_:)))
        shut.delegate = coordinator
        shut.maximumNumberOfTouches = 1
        host.view.addGestureRecognizer(shut)
        coordinator.shut = shut

        // The page in hand: a drag across. Pages turn by swipe, never by a
        // tap, which is a photo's or today's page's.
        let turn = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.turned(_:)))
        turn.delegate = coordinator
        turn.maximumNumberOfTouches = 1
        turn.require(toFail: scrub)
        turn.require(toFail: shut)
        host.view.addGestureRecognizer(turn)
        coordinator.turn = turn

        let pinch = UIPinchGestureRecognizer(target: coordinator, action: #selector(Coordinator.pinched(_:)))
        host.view.addGestureRecognizer(pinch)

        coordinator.version = version
        coordinator.start(at: current.flatMap(ids.firstIndex(of:)) ?? 0)
        return host
    }

    func updateUIViewController(_ host: TurnerHost, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        coordinator.show(animated: animatesJumps)
    }

    static func dismantleUIViewController(_ host: TurnerHost, coordinator: Coordinator) {
        coordinator.stop()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        /// Which page is lifted: the one in hand, off the next (on, toward
        /// today), or the one before, back over it.
        private enum Lift { case on, back }

        var parent: PageTurner
        var version = 0
        weak var host: TurnerHost?
        weak var scrub: UIPanGestureRecognizer?
        weak var shut: UIPanGestureRecognizer?
        weak var turn: UIPanGestureRecognizer?
        private var pinchFired = false

        /// The page showing, by name, and the pages made for either side.
        private var shownID: String?
        private var hosts: [String: PageHost] = [:]
        private weak var previous: PageHost?
        private weak var shown: PageHost?
        private weak var next: PageHost?

        /// How far the lifted page is from lying flat on the page in hand,
        /// in points: below zero it's going on, above zero the page before
        /// is coming back.
        private var offset: CGFloat = 0
        private var lift = Lift.on
        /// Where the finger would have the page; the page follows it.
        private var finger: CGFloat = 0
        private var grabbed: CGFloat = 0
        private var link: CADisplayLink?
        private var lastTick: CFTimeInterval = 0
        private var settling: UIViewPropertyAnimator?
        /// The page asked for when this one was taken in hand. If the book
        /// asks for another while it's in the air (the ribbon, VoiceOver, a
        /// page written), that wins over where the hand sent it.
        private var askedAtGrab: String?

        /// A page is in hand or in the air: nothing else may be set until
        /// it lands.
        private var turning: Bool { link != nil || settling != nil }
        private var width: CGFloat { host?.sheet.bounds.width ?? 0 }

        init(_ parent: PageTurner) { self.parent = parent }

        func start(at index: Int) {
            #if DEBUG
            benchIfAsked()
            #endif
            guard parent.ids.indices.contains(index) else { return }
            shownID = parent.ids[index]
            rebuild(fresh: true)
        }

        func stop() {
            link?.invalidate()
            link = nil
            settling?.stopAnimation(true)
            settling = nil
        }

        func laidOut() {
            if !turning { place() }
        }

        /// Bring what's showing in line with what was asked for: the same
        /// page drawn afresh, or a turn to another. Asked again whenever a
        /// turn lands, in case something changed while it was in the air.
        func show(animated: Bool) {
            let ids = parent.ids
            guard host != nil, !ids.isEmpty else { return }
            // A page that's no longer in the book: the book says where to
            // go next (`BookView.follow`); until it does, stay put.
            guard let wanted = parent.current ?? shownID, let target = ids.firstIndex(of: wanted) else { return }
            guard !turning else { return }
            let fresh = version != parent.version
            version = parent.version
            if wanted == shownID {
                rebuild(fresh: fresh)
                return
            }
            let from = shownID.flatMap { ids.firstIndex(of: $0) }
            guard animated, let from, host?.view.window != nil else {
                shownID = wanted
                rebuild(fresh: true)
                return
            }
            if !parent.moves {
                fade { self.shownID = wanted; self.rebuild(fresh: true) }
                return
            }
            // A jump turns one page to get there: the page asked for is
            // laid where the next (or the one before) would be, and turned to.
            let page = hosted(target, fresh: true)
            if target > from { next = page } else { previous = page }
            lift = target > from ? .on : .back
            offset = 0
            place()
            settle(target > from ? -1 : 1, velocity: 0, byHand: false)
        }

        // MARK: the pages

        /// A page made for its place in the book, or the one already made.
        private func hosted(_ index: Int, fresh: Bool) -> PageHost? {
            guard let host, parent.ids.indices.contains(index) else { return nil }
            let id = parent.ids[index]
            if let made = hosts[id] {
                if fresh { made.rootView = parent.page(index) }
                return made
            }
            let made = PageHost(pageID: id, root: parent.page(index))
            host.addChild(made)
            host.sheet.addSubview(made.view)
            made.didMove(toParent: host)
            made.view.isHidden = true
            let layer = made.view.layer
            // Cool, as every shadow on the page (build 96).
            layer.shadowColor = PagePaper.shadowUI.resolvedColor(with: host.traitCollection).cgColor
            layer.shadowRadius = 10
            layer.shadowOffset = .zero
            hosts[id] = made
            return made
        }

        /// The page showing and the pages either side of it, made where
        /// they're new and drawn again where something's changed; any
        /// others let go.
        private func rebuild(fresh: Bool) {
            guard let id = shownID, let at = parent.ids.firstIndex(of: id) else {
                // Gone from the book while a page was in the air: lie flat
                // until the book says where to go (`show`, `BookView.follow`).
                offset = 0
                lift = .on
                place()
                return
            }
            let count = parent.ids.count
            shown = hosted(at, fresh: true)
            previous = Shelf.turn(from: at, by: -1, count: count).flatMap { hosted($0, fresh: fresh) }
            next = Shelf.turn(from: at, by: 1, count: count).flatMap { hosted($0, fresh: fresh) }
            let keep = Set([previous, shown, next].compactMap { $0?.pageID })
            for (key, made) in hosts where !keep.contains(key) {
                made.willMove(toParent: nil)
                made.view.removeFromSuperview()
                made.removeFromParent()
                hosts[key] = nil
            }
            offset = 0
            lift = .on
            place()
        }

        /// The lifted page, and the one it lies on.
        private var lifted: (top: PageHost?, under: PageHost?) {
            switch lift {
            case .on: (shown, offset <= 0 ? next : nil)
            case .back: (previous, shown)
            }
        }

        /// Where the lifted page sits for an offset.
        private func shift(_ offset: CGFloat) -> CGFloat {
            lift == .back ? offset - width : offset
        }

        /// Every page where the offset puts it: the lifted one moved, the
        /// one under it flat, any other hidden. Only the page in hand is
        /// read by VoiceOver.
        private func place() {
            guard let sheet = host?.sheet else { return }
            let bounds = sheet.bounds
            let (top, under) = lifted
            for made in [previous, shown, next].compactMap({ $0 }) {
                made.view.transform = .identity
                made.view.bounds = CGRect(origin: .zero, size: bounds.size)
                made.view.center = CGPoint(x: bounds.midX, y: bounds.midY)
                made.view.isHidden = made !== top && made !== under
                made.view.accessibilityElementsHidden = made !== shown
                made.view.layer.shadowOpacity = 0
            }
            if let under { sheet.bringSubviewToFront(under.view) }
            guard let top else { return }
            sheet.bringSubviewToFront(top.view)
            top.view.transform = CGAffineTransform(translationX: shift(offset), y: 0)
            // A lifted page casts a little shadow on the one beneath.
            let layer = top.view.layer
            let dark = host?.traitCollection.userInterfaceStyle == .dark
            if layer.shadowPath?.boundingBox.size != bounds.size {
                layer.shadowPath = UIBezierPath(rect: CGRect(origin: .zero, size: bounds.size)).cgPath
            }
            layer.shadowColor = PagePaper.shadowUI.resolvedColor(with: host?.traitCollection ?? .current).cgColor
            layer.shadowOpacity = abs(shift(offset)) < 0.5 ? 0 : (dark ? 0.5 : 0.2)
        }

        // MARK: the page in hand

        @objc func turned(_ pan: UIPanGestureRecognizer) {
            guard let view = pan.view else { return }
            let width = self.width
            switch pan.state {
            case .began:
                catchPage()
                askedAtGrab = parent.current
                grabbed = offset
                finger = offset
                if parent.moves { follow() }
            case .changed:
                guard parent.moves else { return }
                var pull = grabbed + pan.translation(in: view).x
                // Past the first and last page it resists.
                if pull < 0, next == nil { pull = PageWeight.resisted(pull, width: width) }
                if pull > 0, previous == nil { pull = PageWeight.resisted(pull, width: width) }
                finger = min(max(pull, -width), width)
            case .ended, .cancelled, .failed:
                link?.invalidate()
                link = nil
                let velocity = pan.state == .ended ? pan.velocity(in: view).x : 0
                let ended = pan.state == .ended
                if parent.moves {
                    let to = ended ? PageWeight.settle(
                        offset: offset, velocity: velocity, width: width,
                        hasNext: next != nil, hasPrevious: previous != nil
                    ) : 0
                    settle(to, velocity: velocity, byHand: true)
                } else {
                    guard ended else { return }
                    // Reduce Motion: a quarter of the page, or a flick, is a turn.
                    let to = PageWeight.settle(
                        offset: pan.translation(in: view).x, velocity: velocity, width: width / 2,
                        hasNext: next != nil, hasPrevious: previous != nil
                    )
                    guard let page = to < 0 ? next : to > 0 ? previous : nil else { return }
                    fade { self.shownID = page.pageID; self.rebuild(fresh: false) }
                    turnedByHand()
                }
            default:
                break
            }
        }

        /// A page caught in the air is held where it is.
        private func catchPage() {
            guard let settling else { return }
            let top = lifted.top
            let x = top?.view.layer.presentation()?.affineTransform().tx ?? top?.view.transform.tx ?? 0
            settling.stopAnimation(true)
            self.settling = nil
            offset = lift == .back ? x + width : x
            place()
        }

        /// Every frame, the paper closes most of the way to the finger.
        private func follow() {
            link?.invalidate()
            lastTick = CACurrentMediaTime()
            let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
            link.add(to: .main, forMode: .common)
            self.link = link
        }

        @objc private func tick(_ link: CADisplayLink) {
            let now = link.targetTimestamp
            offset = PageWeight.follow(offset, toward: finger, dt: now - lastTick)
            lastTick = now
            lift = offset > 0 && previous != nil ? .back : .on
            place()
        }

        /// Let go (or sent): the lifted page goes on, back, or down where
        /// it was, on the spring, carrying the finger's speed.
        private func settle(_ to: Int, velocity: CGFloat, byHand: Bool) {
            if to < 0 { lift = .on } else if to > 0 { lift = .back }
            place()
            guard let top = lifted.top else { return }
            let width = self.width
            let rest: CGFloat = to < 0 ? -width : to > 0 ? width : 0
            let timing = UISpringTimingParameters(
                mass: 1, stiffness: PageWeight.stiffness, damping: PageWeight.dampingCoefficient,
                initialVelocity: CGVector(dx: PageWeight.springVelocity(velocity, from: offset, to: rest), dy: 0)
            )
            let animator = UIViewPropertyAnimator(duration: PageWeight.response, timingParameters: timing)
            let x = shift(rest)
            animator.addAnimations { top.view.transform = CGAffineTransform(translationX: x, y: 0) }
            animator.addCompletion { [weak self] position in
                guard let self, position == .end else { return }
                self.settling = nil
                self.landed(to, byHand: byHand)
            }
            settling = animator
            animator.startAnimation()
        }

        private func landed(_ to: Int, byHand: Bool) {
            let page = to < 0 ? next : to > 0 ? previous : nil
            if let page { shownID = page.pageID }
            rebuild(fresh: false)
            if page != nil, byHand { turnedByHand() }
            show(animated: false)
        }

        private func turnedByHand() {
            guard let shownID, parent.ids.contains(shownID) else { return }
            // Asked for another page meanwhile: that's where the book goes.
            guard parent.current == nil || parent.current == askedAtGrab || parent.current == shownID else { return }
            parent.current = shownID
            parent.onTurn()
        }

        /// Reduce Motion's turn: the page changes in place.
        private func fade(_ change: @escaping () -> Void) {
            guard let sheet = host?.sheet else { return change() }
            UIView.transition(with: sheet, duration: 0.2, options: [.transitionCrossDissolve, .allowUserInteraction]) {
                change()
            }
        }

        // MARK: the other gestures

        @objc func pinched(_ recognizer: UIPinchGestureRecognizer) {
            switch recognizer.state {
            case .began:
                pinchFired = false
            case .changed where !pinchFired && recognizer.scale < 0.8:
                pinchFired = true
                parent.onPinchIn()
            default:
                break
            }
        }

        @objc func scrubbed(_ recognizer: UIPanGestureRecognizer) {
            switch recognizer.state {
            case .began, .changed:
                parent.onScrub(recognizer.location(in: recognizer.view).y)
            case .ended, .cancelled, .failed:
                parent.onScrubEnd()
            default:
                break
            }
        }

        @objc func shutting(_ recognizer: UIPanGestureRecognizer) {
            guard recognizer.state == .ended, let view = recognizer.view else { return }
            let moved = recognizer.translation(in: view)
            let speed = recognizer.velocity(in: view)
            if moved.y > 70 || speed.y > 700 { parent.onClose() }
        }

        /// Only a drag that begins at the fore-edge (or a thumb's width in
        /// from it) and sets off up or down is the ribbon's. A drag that
        /// begins anywhere else and sets off straight down shuts the book.
        /// One that sets off across, a swipe from the screen's edge
        /// included, is a page being turned.
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer, let view = pan.view,
                  recognizer === scrub || recognizer === shut || recognizer === turn else {
                return true
            }
            let velocity = pan.velocity(in: view)
            if recognizer === turn { return abs(velocity.x) > abs(velocity.y) }
            let moved = pan.translation(in: view)
            // Where the finger came down, not where it's got to.
            let began = pan.location(in: view).x - moved.x
            let edge = parent.edge
            let atEdge = edge > 0 && began >= view.bounds.width - edge - 16
            if recognizer === scrub { return atEdge && abs(velocity.y) > abs(velocity.x) }
            return parent.shuts && !atEdge && velocity.y > 0 && velocity.y > abs(velocity.x) * 1.5
        }

        /// A page that scrolls (a long shared page) waits to hear the drag
        /// isn't a turn, which it knows on the first movement. So does a
        /// scroll the pages are in: the landing's, at the accessibility
        /// sizes (build 93).
        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            guard recognizer === turn, let scroller = other.view as? UIScrollView, let host else {
                return false
            }
            if scroller.isDescendant(of: host.sheet) { return true }
            return host.isViewLoaded && host.view.isDescendant(of: scroller)
        }
    }
}

#if DEBUG
// A page-turn bench for measuring frame time (build 96). Launched with
// `-StanleyTurnBench`, the first turner on screen turns its pages by
// itself, as a hand would: drawn across over a third of a second, then let
// go to the spring, twenty times, back and forth. Every frame while a page
// is moving is timed, with the main thread's own CPU time, and the numbers
// are written to Documents/turnbench.txt. Debug builds only.
extension PageTurner.Coordinator {
    private static var benched = false

    func benchIfAsked() {
        guard ProcessInfo.processInfo.arguments.contains("-StanleyTurnBench"), !Self.benched else { return }
        // Every turner that starts asks; the first still on screen five
        // seconds later is the one benched (a book that loads rebuilds its
        // turner, and the first one is gone by then).
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            guard let self, !Self.benched, self.host?.viewIfLoaded?.window != nil else { return }
            Self.benched = true
            let meter = TurnMeter { self.turning }
            meter.start()
            self.benchTurn(left: 20, forward: false, meter: meter)
        }
    }

    private func benchTurn(left: Int, forward: Bool, meter: TurnMeter) {
        guard left > 0 else { meter.finish(); return }
        var forward = forward
        if forward, next == nil { forward = false }
        if !forward, previous == nil { forward = true }
        let sign: CGFloat = forward ? -1 : 1
        catchPage()
        askedAtGrab = parent.current
        grabbed = offset
        finger = offset
        follow()
        let began = CACurrentMediaTime()
        let width = self.width
        Timer.scheduledTimer(withTimeInterval: 1.0 / 240, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            let t = min(1, (CACurrentMediaTime() - began) / 0.33)
            self.finger = sign * width * 0.55 * CGFloat(t * (2 - t))
            guard t >= 1 else { return }
            timer.invalidate()
            self.link?.invalidate()
            self.link = nil
            self.settle(forward ? -1 : 1, velocity: sign * 1400, byHand: true)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
                self.benchTurn(left: left - 1, forward: forward, meter: meter)
            }
        }
    }
}

/// Frame intervals and main-thread CPU per frame while a page moves.
final class TurnMeter: NSObject {
    private let moving: () -> Bool
    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0
    private var lastCPU: UInt64 = 0
    private var intervals: [Double] = []
    private var cpu: [Double] = []

    init(moving: @escaping () -> Bool) { self.moving = moving }

    func start() {
        let link = CADisplayLink(target: self, selector: #selector(frame(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func frame(_ link: CADisplayLink) {
        let now = link.timestamp
        let used = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        if moving(), last > 0 {
            intervals.append((now - last) * 1000)
            cpu.append(Double(used - lastCPU) / 1_000_000)
        }
        last = now
        lastCPU = used
    }

    @MainActor func finish() {
        link?.invalidate()
        link = nil
        func pct(_ xs: [Double], _ p: Double) -> Double {
            let s = xs.sorted()
            return s.isEmpty ? 0 : s[min(s.count - 1, Int(Double(s.count - 1) * p))]
        }
        let budget = pct(intervals, 0.5)
        let hitches = intervals.filter { $0 > budget * 1.5 }
        let total = intervals.reduce(0, +)
        let hitchMS = hitches.reduce(0) { $0 + ($1 - budget) }
        let lines = [
            "frames \(intervals.count)",
            String(format: "interval ms  p50 %.2f  p95 %.2f  p99 %.2f  max %.2f", budget, pct(intervals, 0.95), pct(intervals, 0.99), intervals.max() ?? 0),
            String(format: "hitches %d  hitch ms/s %.2f", hitches.count, total > 0 ? hitchMS / (total / 1000) : 0),
            String(format: "main CPU ms/frame  mean %.3f  p95 %.3f  max %.3f", cpu.isEmpty ? 0 : cpu.reduce(0, +) / Double(cpu.count), pct(cpu, 0.95), cpu.max() ?? 0),
            String(format: "paper rasters %d  ms each mean %.2f  max %.2f", PagePaper.drawn.count, PagePaper.drawn.isEmpty ? 0 : PagePaper.drawn.reduce(0, +) / Double(PagePaper.drawn.count), PagePaper.drawn.max() ?? 0),
            "paper drawn " + PagePaper.drawnKeys.joined(separator: " "),
        ]
        let text = lines.joined(separator: "\n") + "\n"
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("turnbench.txt")
        try? text.write(to: url, atomically: true, encoding: .utf8)
        print("TURNBENCH\n" + text)
    }
}
#endif

// MARK: - The journal

/// What's being written.
enum WritingTarget: Identifiable {
    case today
    case page(DayPage)

    var id: String {
        switch self {
        case .today: "today"
        case .page(let page): page.id
        }
    }
}

struct BookView: View {
    @Environment(AppState.self) private var state
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("stanley.atmosphere") private var raw = "auto"

    /// Where the journal was last asked to be: today's page, each time the
    /// tab is come to; a day's page, from the widget.
    @State private var start = BookStart.today
    /// The page in view, by name, so it's still the page in view when the
    /// book changes under it (a page written, one torn out, more of the
    /// book arriving).
    @State private var currentID: String?
    /// Where that page last was in the book, for when it's torn out.
    @State private var lastIndex = 0
    /// A page has been turned by hand: the book no longer follows where it
    /// was asked to be.
    @State private var touched = false
    @State private var animatesJumps = true
    /// The page as it's laid out, for the writing that lies over it.
    @State private var shown: BookLayout?
    /// A keyboard is up, or on its way.
    @State private var typing = false

    /// Which book is open: your own ("Mine"), or the shared journal of the
    /// circle on screen ("Ours", build 51).
    @State private var ours = false
    /// A book is open (build 52): the tab opens to the two covers, and a
    /// tap on one opens it; a swipe down from any page shuts it again.
    @State private var opened = false
    /// Which journal's cover is showing (build 53): "mine", or a circle's id.
    @State private var coverPage = "mine"
    /// The cover grown out of the deck (build 76), between it and the
    /// pages; a book shut comes back to it.
    @State private var coverOpen: String?
    /// A book's month as a calendar (build 90), over the tab.
    @State private var monthShown: MonthChoice?
    /// The day the calendar asked for, opened once it's gone.
    @State private var monthDay: String?
    @State private var monthOf: String?
    /// Where the page being written will land: as it was, with you alone,
    /// or in the shared journal.
    @State private var landing = PageLanding.asIs
    /// Today's page is already written, and "+" asked for it to land
    /// somewhere else: asked about before anything is opened.
    @State private var moving: PageLanding?
    @State private var reportingPage: SharedPage?

    @State private var grid = false
    @State private var scrubbing = false
    @State private var writing: WritingTarget?
    @State private var viewing = false
    @State private var openedPhoto = ""
    @State private var readingLetters = false
    /// The letter a notice was about (build 59): Letters opens at it.
    @State private var askedLetter: String?
    @State private var reflecting = false
    @State private var tearingOut: DayPage?
    @State private var forgetting: Reflection?
    @State private var discarding: Letter?
    @State private var reporting: Letter?
    @State private var reportingAnswer: Answer?
    /// A photo going on a page (build 87): the page's id while the picker's
    /// open, and what was picked.
    @State private var photoFor: String?
    @State private var picking = false
    @State private var picked: PhotosPickerItem?
    /// A photo about to come off a page, asked first: its file is deleted.
    @State private var takingOff: TakingOff?

    /// The covers, come to from the landing (build 88): the tab opens on
    /// today's page, and the covers are a tap on the book's name away.
    @State private var deck = false
    /// A book card's circle is coming on screen (build 88).
    @State private var switching = false
    /// A page begun on the landing: put down, it's the landing again.
    @State private var fromLanding = false
    /// The whole book's page as it's measured, whether or not the book is
    /// open: the landing's page is smaller, and what's written is written
    /// on the whole book's.
    @State private var fullLayout: BookLayout?
    /// Today's question, from the landing's strip.
    @State private var askingQuestion = false
    @AppStorage(LandingSeen.key) private var seenRaw = ""
    @AppStorage("stanley.coverColours") private var coloursRaw = ""

    private var palette: Atmosphere.Palette { Atmosphere.resolve(raw).palette }

    /// The page keeps its size: something is up that brings a keyboard
    /// (writing, or a sheet with a field in it), or one is showing.
    private var held: Bool {
        writing != nil || typing || readingLetters || reflecting || reporting != nil
            || reportingPage != nil || reportingAnswer != nil
    }

    /// There is a shared journal to read: a circle, and a server that
    /// keeps one.
    private var hasOurs: Bool { state.circle != nil && state.sharedAvailable }
    /// The circle's book is the one open. Never your own in its place: a
    /// shared journal that hasn't come yet is an empty one until it does
    /// (build 87; it used to open your own book under the circle's cover).
    private var readingOurs: Bool { ours && state.circle != nil }

    /// Everyone in the circle on screen but you: a page can be for one of them.
    private var people: [CircleMember] {
        guard state.onePersonAvailable else { return [] }
        return (state.circle?.members ?? []).filter { $0.id != state.myId }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // This reader keeps inside the safe edges so that it can say
            // where they are; what it holds then runs out over the top and
            // the sides. (A reader that ignored them itself said there were
            // none.) It stops at the tab bar: nothing turns under the bar.
            GeometryReader { geo in
                let insets = geo.safeAreaInsets
                let room = CGSize(
                    width: geo.size.width + insets.leading + insets.trailing,
                    height: geo.size.height + insets.top
                )
                // The page: everything but the fore-edge, and but the strip
                // a dock takes down the side of the Duo's cover.
                let fullMeasured = BookLayout(
                    size: CGSize(width: room.width - insets.trailing - BookLayout.edge, height: room.height),
                    safeTop: insets.top, safeLeading: insets.leading
                )
                // On the landing (build 88), today's page in a column of its
                // own, between the day and the row of books.
                let land = LandingFrame(
                    room: room, insets: insets, rows: landingRows.count, scrolls: typeSize.isAccessibilitySize
                )
                let measured = opened ? fullMeasured : land.page
                // A keyboard takes room from this reader whatever it's told
                // to ignore (seen on iOS 26.5: the page was measured again
                // at half its height, and every long day broke anew). So
                // while there could be one, the page is the size it was.
                let layout = (held ? shown : nil) ?? measured
                let full = CGSize(width: room.width, height: wholeHeight(or: room.height))
                let shared = readingOurs
                let book = shared ? BookBuilder.shared(state, layout: layout) : BookBuilder.book(state, layout: layout)
                let ids = book.pages.map(\.id)
                let found = currentID.flatMap(book.index(id:))
                // Where the page in view is; or, for the moment after it has
                // gone and before `follow` has chosen another, where it was.
                let index = found ?? min(lastIndex, max(book.pages.count - 1, 0))
                stage(book, layout: layout, ids: ids, index: index, insets: insets, full: full, land: land, whole: fullLayout ?? fullMeasured)
                .frame(width: full.width, height: full.height, alignment: .topLeading)
                .ignoresSafeArea(.container, edges: [.top, .horizontal])
                .onChange(of: layout, initial: true) { _, layout in
                    shown = layout
                }
                // The whole book's page, kept while a keyboard could take
                // room from it; the widget numbers pages by it.
                .onChange(of: fullMeasured, initial: true) { _, measured in measuredWhole(measured) }
                .onChange(of: ids) { _, _ in follow(book) }
                // A page written to you, come upon in a circle's journal:
                // the moment to offer to notify you of the next (build 61).
                .onChange(of: opened && shared, initial: true) { _, reading in
                    guard reading else { return }
                    let forMe = state.sharedDays.flatMap(\.singles).filter { !$0.mine && $0.to?.id == state.myId }
                    state.cameUponWrittenToYou(forMe.map(\.id))
                }
                .onChange(of: found, initial: true) { _, at in
                    if let at { lastIndex = at }
                }
                // The tab was come to (today's page), or the widget asked
                // for a day's.
                .onChange(of: state.journalAsked, initial: true) { _, _ in
                    journalAsked(book, layout: fullLayout ?? fullMeasured)
                }
                // A tap on the Journal tab while it's showing: back to
                // today's page, and everything fetched again. On the
                // covers, only fetched again.
                .onChange(of: state.tabTaps.held) { _, _ in tabTapped(book, index: index) }
            }
            // A keyboard doesn't move the pages; the writing below rides it.
            .ignoresSafeArea(.keyboard)

            if let target = writing, let shown {
                PageWriting(target: target, landing: $landing, layout: shown) { kept in
                    let landed = landing
                    let back = fromLanding
                    writing = nil
                    landing = .asIs
                    fromLanding = false
                    if kept {
                        // The page is shown where it landed: in the shared
                        // journal (for the circle, or for one person), or
                        // today's page of your own.
                        switch landed {
                        case .shared, .person: if state.circle != nil { open(ours: true, at: .own) }
                        case .privately: openToday()
                        case .asIs: break
                        }
                    }
                    // Begun on the landing, put down there.
                    if back {
                        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.82)) {
                            opened = false
                        }
                    }
                }
                .tint(palette.accent)
            }
        }
        .alert(movingTitle, isPresented: present($moving), presenting: moving) { wanted in
            Button("Share This Page") { begin(wanted) }
            Button("Cancel", role: .cancel) {
                // Asked from the landing: back to it, nothing written.
                if fromLanding {
                    fromLanding = false
                    opened = false
                }
            }
        } message: { wanted in
            Text(movingMessage(wanted))
        }
        // (Read again as the sheet goes: whoever wrote it may have been
        // blocked from there, and their pages leave the book with that.)
        .sheet(item: $reportingPage, onDismiss: { Task { await state.loadShared() } }) { page in
            ReportSheet(target: .page(page))
        }
        // Letters and the week, and in a book back and "Mine" and
        // "Ours": the system's own toolbar (the Duo brief), which puts them
        // in a bar along the top or in the rail down the side, as the
        // screen has room. Out of the way while a page is written or the
        // pages are laid out small.
        .modifier(JournalToolbar(
            opened: opened,
            coverOpen: coverOpen != nil,
            closeCover: {
                withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.82)) {
                    coverOpen = nil
                }
            },
            deck: deck,
            closeDeck: {
                withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.82)) {
                    deck = false
                    coverOpen = nil
                }
            },
            ours: readingOurs, hasOurs: hasOurs,
            sealed: !state.lettersReceived.sealed.isEmpty,
            ready: state.lettersReceived.sealed.contains { $0.deliverable == true },
            week: state.thisWeek,
            tint: palette.accent,
            back: { shut() },
            pick: { wanted in if wanted != (readingOurs) { open(ours: wanted) } },
            openLetters: { readingLetters = true },
            openWeek: { reflecting = true }
        ))
        .toolbar(writing != nil || grid ? .hidden : .automatic, for: .navigationBar)
        .fullScreenCover(isPresented: $viewing) {
            HeldViewer(current: $openedPhoto)
        }
        .sheet(item: $monthShown, onDismiss: {
            guard let day = monthDay else { return }
            let circle = monthOf
            monthDay = nil
            monthOf = nil
            deck = false
            openDay(day, inCircle: circle)
        }) { choice in
            MonthCalendarScreen(choice: choice) { day in
                monthDay = day
                monthOf = choice.circleId
                monthShown = nil
            }
        }
        .sheet(isPresented: $readingLetters, onDismiss: { askedLetter = nil }) {
            NavigationStack {
                LettersPage(asked: askedLetter) { letter in
                    readingLetters = false
                    turn(to: "l-\(letter.id)-0")
                }
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { readingLetters = false } }
                }
            }
        }
        .sheet(isPresented: $askingQuestion) {
            NavigationStack {
                ScrollView {
                    if let question = state.question {
                        QuestionSlip(question: question)
                            .padding()
                    }
                }
                .navigationTitle("Today's Question")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { askingQuestion = false } }
                }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $reflecting) {
            if let week = state.thisWeek { ReflectionSheet(week: week) }
        }
        .sheet(item: $reporting) { letter in
            ReportSheet(target: .letter(letter))
        }
        .sheet(item: $reportingAnswer) { answer in
            ReportSheet(target: .dayAnswer(answer))
        }
        .photosPicker(isPresented: $picking, selection: $picked, matching: .images, preferredItemEncoding: .current)
        .onChange(of: picked) { _, item in
            guard let item, let page = photoFor else { return }
            picked = nil
            photoFor = nil
            Task { await putOnPage(item, page: page) }
        }
        .alert("Take this photo off the page?", isPresented: present($takingOff)) {
            Button("Take Off", role: .destructive) {
                if let off = takingOff { Task { await state.removePagePhoto(off.photo, from: off.page) } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It's gone from the page for good, and from anyone it's shared with.")
        }
        .alert("Tear out this page?", isPresented: present($tearingOut)) {
            Button("Delete", role: .destructive) {
                if let page = tearingOut { Task { await state.deletePage(page) } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Pages don't fade, so this is the only way one leaves. It's gone for good.")
        }
        .alert("Delete this reflection?", isPresented: present($forgetting)) {
            Button("Delete", role: .destructive) {
                if let reflection = forgetting { Task { await state.deleteReflection(reflection) } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Reflections don't fade, so this is the only way one leaves. It's gone for good.")
        }
        .alert("Delete this letter?", isPresented: present($discarding)) {
            Button("Delete", role: .destructive) {
                if let letter = discarding { Task { await state.deleteLetter(letter.id) } }
            }
            Button("Keep It", role: .cancel) {}
        } message: {
            Text("The letter is gone for good. Only you had it.")
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            typing = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidHideNotification)) { _ in
            typing = false
        }
        // Arriving, or links renewed: only what isn't already fresh (build
        // 79). Launch has just fetched the book, and a renewal the circle,
        // the journal and Held; fetching them again was a second round trip
        // each. A tap on the tab fetches everything.
        .task { await load(unlessWithin: 20) }
        .onChange(of: state.reloads) { Task { await load(unlessWithin: 20) } }
    }

    /// All at once (build 79; they were one after another), the shared
    /// journal once the circle is known, since it's the circle on screen's.
    private func load(unlessWithin fresh: TimeInterval? = nil) async {
        // The circles again, for each journal's cover photo (build 53).
        async let circleThenShared: Void = {
            await state.loadCircle(unlessWithin: fresh)
            // The landing's row and strip (build 88): every circle's last
            // week, and today's question, beside the circle's own book.
            async let shared: Void = state.loadShared(unlessWithin: fresh)
            async let recent: Void = state.loadRecentShared(unlessWithin: fresh)
            async let question: Void = state.loadQuestion()
            _ = await (shared, recent, question)
        }()
        async let book: Void = state.loadBook(unlessWithin: fresh)
        async let week: Void = state.loadThisWeek(unlessWithin: fresh)
        _ = await (circleThenShared, book, week)
    }

    /// The strip's two questions, asked again (build 88), not the books.
    private func refreshAway() async {
        async let recent: Void = state.loadRecentShared(unlessWithin: 20)
        async let question: Void = state.loadQuestion()
        _ = await (recent, question)
    }

    /// What the landing listens for, on a view of its own (the body's
    /// chain of changes is as long as the compiler will take).
    private func landingWatch(_ book: Book) -> some View {
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            // Back on the landing: today's page, in the book chosen.
            .onChange(of: opened) { _, open in
                guard !open else { return }
                landOnToday(book)
            }
            .onChange(of: selectedBook) { _, _ in
                if !opened && !deck { place(book) }
            }
            // "Since you last looked" (build 88): coming back to the tab,
            // or to Stanley, asks again for who has written, and whether
            // the question is open. The view lives on between tabs, so
            // its first task doesn't run twice.
            .onAppear { Task { await refreshAway() } }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await refreshAway() } }
            }
            // What's new is measured from the first look: a circle's book
            // seen for the first time has nothing new in it.
            .onChange(of: state.recentShared, initial: true) { _, _ in seedSeen() }
            // A circle's book open: what's in it has been seen.
            .onChange(of: opened && readingOurs ? state.sharedDays : nil) { _, days in
                if days != nil, let circle = state.circle?.id { markSeen(circle) }
            }
    }

    /// The journals' covers (build 53), demoted in build 88: come to from
    /// the landing.
    private func coverDeck(insets: EdgeInsets, room full: CGSize, layout: BookLayout) -> some View {
        // The journals' covers, one to a page, with the bar
        // over them; glass under the tab bar.
        return ZStack(alignment: .topLeading) {
            palette.floor
                .frame(width: full.width, height: full.height + 160)
                .accessibilityHidden(true)
            // Down, stopping at the tab bar: iOS 26's bar takes
            // its light or dark from the scrolling page beneath
            // it. Across, the whole width; the content keeps
            // inside the safe area (bars, a rail, the island).
            JournalCovers(
                insets: EdgeInsets(
                    top: insets.top, leading: insets.leading, bottom: 0, trailing: insets.trailing
                ),
                open: { journal in
                    deck = false
                    openBook(journal, layout: layout)
                },
                showMonth: { showMonth(ours: false, layout: layout) },
                page: $coverPage,
                opened: $coverOpen
            )
            .frame(width: full.width, height: full.height)
            TabBarGlass(height: 160, base: palette.floor)
                .frame(width: full.width)
                .offset(y: full.height)
        }
        .transition(.opacity)
    }

    /// The tab was come to (today's page), or the widget or a notice asked
    /// for something.
    private func journalAsked(_ book: Book, layout: BookLayout) {
        let day = state.journalDay
        state.journalDay = nil
        // A page half written stays where it is.
        guard writing == nil else { return }
        touched = false
        grid = false
        if let notice = state.journalPageAsked {
            // Something written to you (builds 57 and 59): a
            // page opens that circle's shared journal at it; a
            // letter opens Letters, at it.
            state.journalPageAsked = nil
            switch notice.about {
            case let .page(id, circleId):
                deck = false
                Task { await openNoticed(page: id, circleId: circleId, layout: layout) }
            case let .letter(id):
                opened = false
                deck = false
                askedLetter = id
                readingLetters = true
            }
        } else if let day {
            // The widget asked for a day: straight into your own
            // book at its page.
            ours = false
            deck = false
            start = .day(day)
            opened = true
            place(BookBuilder.book(state, layout: layout))
        } else {
            // The tab, come to: today's page, in the book that
            // was chosen (build 88; it was the covers).
            let wasOpen = opened
            deck = false
            coverOpen = nil
            opened = false
            if !wasOpen { landOnToday(book) }
        }
    }

    /// A tap on the Journal tab while it's showing: back to today's page,
    /// and everything fetched again. On the covers, only fetched again.
    private func tabTapped(_ book: Book, index: Int) {
        guard writing == nil else { return }
        guard opened || !deck else {
            Haptics.refreshed()
            Task { await load() }
            return
        }
        grid = false
        let today = readingOurs ? (book.ownIndex ?? book.todayIndex) : book.todayIndex
        if index == today { Haptics.refreshed() } else { jump(to: today, in: book) }
        Task { await load() }
    }

    /// What's on the Journal tab: the whole book open, the covers, or the
    /// landing (build 88).
    private func stage(
        _ book: Book, layout: BookLayout, ids: [String], index: Int,
        insets: EdgeInsets, full: CGSize, land: LandingFrame, whole: BookLayout
    ) -> some View {
        return ZStack(alignment: .topLeading) {
            // What's past the book's edge, where anything is.
            palette.floor
                .accessibilityHidden(true)
            landingWatch(book)
            if opened {
                ZStack(alignment: .topLeading) {
                    pages(book, layout: layout, ids: ids, index: index)
                    // The page and the book's edge go on down behind the
                    // tab bar; nothing on them does.
                    // (Taller than any bar: the reader isn't told how much
                    // room the bar takes, only that it stops above it.)
                    BookFoot(layout: layout, height: 160, beyond: insets.trailing, floor: palette.floor)
                        .offset(y: full.height)
                    TabBarGlass(height: 160)
                        .frame(width: full.width)
                        .offset(y: full.height)
                }
                .accessibilityAction(.escape) { shut() }
                // Pushed in over the covers, as a page is pushed.
                .transition(reduceMotion ? .opacity : .move(edge: .trailing))
            } else if deck {
                coverDeck(insets: insets, room: full, layout: whole)
            } else {
                landingView(book, layout: layout, ids: ids, frame: land, room: full)
                    .transition(.opacity)
            }
        }
    }

    /// The whole book's page as measured: kept while a keyboard could take
    /// room from it. The widget numbers pages by it.
    private func measuredWhole(_ measured: BookLayout) {
        if held, fullLayout != nil { return }
        fullLayout = measured
        BookLayout.shown = measured
    }

    /// How tall the tab is: what it was while a keyboard could take room.
    private func wholeHeight(or height: CGFloat) -> CGFloat {
        guard held, let fullLayout else { return height }
        return fullLayout.height
    }

    // MARK: the landing (build 88)

    /// The books in the row: yours, then each circle's.
    private var shelf: [CoverJournal] {
        JournalShelf.books(state, coloursRaw: coloursRaw).filter { !$0.days }
    }

    /// The book whose today is on the landing: "mine", or a circle's id.
    private var selectedBook: String { readingOurs ? (state.circle?.id ?? "mine") : "mine" }

    /// A letter to you whose day has come.
    private var readyLetter: Letter? { state.lettersReceived.sealed.first { $0.deliverable == true } }

    /// A circle quieted (build 89, Quiet This Circle): no notice, no dot,
    /// no row for it on the landing.
    private func quiet(_ circle: String) -> Bool {
        state.circles.first { $0.id == circle }?.journalMuted == true
    }

    /// Each circle's pages by others not yet seen here, and whether
    /// they're any. None for a quiet circle.
    private func fresh(in circle: String) -> [SharedPage] {
        guard let me = state.myId, !quiet(circle) else { return [] }
        let seen = LandingSeen(raw: seenRaw).seen(by: me, in: circle)
        return LandingNews.fresh(in: state.recentShared[circle] ?? [], seen: seen)
    }

    /// The books with something new in them: a dot, never a number.
    private var unread: Set<String> {
        var books = Set(state.circles.map(\.id).filter { !fresh(in: $0).isEmpty })
        if readyLetter != nil { books.insert("mine") }
        return books
    }

    /// While you were away: who wrote where, a letter ready, today's
    /// question still to answer. Names and faces, never how many.
    private var landingRows: [LandingRow] {
        var rows: [LandingRow] = []
        for circle in state.circles {
            let pages = fresh(in: circle.id)
            guard !pages.isEmpty else { continue }
            let writers = LandingNews.writers(of: pages)
            let who = LandingNews.who(writers.map(\.displayName))
            var text = AttributedString("\(who) wrote in ")
            var name = AttributedString(circle.name)
            name.font = .body.weight(.semibold)
            text += name
            let first = pages.min { $0.day < $1.day }?.id
            rows.append(LandingRow(
                kind: .wrote(circleId: circle.id, firstPage: first), faces: writers,
                text: text, spoken: "\(LandingNews.everyone(writers.map(\.displayName))) wrote in \(circle.name)"
            ))
        }
        if let letter = readyLetter {
            let said = letter.sender.map { "A letter from \($0.displayName) is ready to open" } ?? "A letter is ready to open"
            rows.append(LandingRow(kind: .letter(letter.id), text: AttributedString(said), spoken: said))
        }
        if let question = state.question, question.open, question.answer == nil, let circle = state.circle, !quiet(circle.id) {
            var text = AttributedString("Today's question is open in ")
            var name = AttributedString(circle.name)
            name.font = .body.weight(.semibold)
            text += name
            rows.append(LandingRow(kind: .question, text: text, spoken: "Today's question is open in \(circle.name)"))
        }
        return rows
    }

    private func landingView(_ book: Book, layout: BookLayout, ids: [String], frame land: LandingFrame, room full: CGSize) -> some View {
        let shelf = self.shelf
        let selected = selectedBook
        let at = shelf.firstIndex { $0.id == selected } ?? 0
        let name = shelf.first { $0.id == selected }?.name ?? "Mine"
        let rows = landingRows
        return ZStack(alignment: .topLeading) {
            // The chosen journal's colour behind everything, as on the
            // covers; cross-faded as the book changes.
            CoverBackdrop(journals: shelf, progress: CGFloat(at), size: CGSize(width: full.width, height: full.height + 160))
                .animation(reduceMotion ? .easeInOut(duration: 0.2) : .easeInOut(duration: 0.45), value: at)
            let column = VStack(alignment: .leading, spacing: 0) {
                LandingHeader(bookName: name, showCovers: { showCovers(selected) }, showMonth: { showMonth(layout: layout) })
                    .frame(height: land.scrolls ? nil : land.head, alignment: .bottom)
                    #if DEBUG
                    // STANLEY_OPEN_MONTH=mine|ours: the calendar at once, for
                    // a screenshot run (build 90).
                    .task {
                        guard let asked = ProcessInfo.processInfo.environment["STANLEY_OPEN_MONTH"],
                              !Self.monthOpenedOnce else { return }
                        Self.monthOpenedOnce = true
                        try? await Task.sleep(for: .seconds(1.5))
                        showMonth(ours: asked == "ours", layout: layout)
                    }
                    #endif
                    .padding(.bottom, 6)
                landingPage(book, layout: layout, ids: ids, name: name)
                Color.clear.frame(height: land.gap)
                LandingBooks(
                    journals: shelf, selected: selected, unread: unread, width: land.width,
                    select: { select($0) }, showCovers: { showCovers($0.id) }
                )
                Color.clear.frame(height: land.gap)
                if rows.isEmpty {
                    Text("Nothing new since you last looked.")
                        .font(.footnote)
                        .foregroundStyle(TextTone.label)
                        .frame(maxWidth: .infinity, minHeight: land.quiet)
                } else {
                    LandingStrip(rows: Array(rows.prefix(land.rows)), tap: { tapRow($0) })
                }
            }
            .frame(width: land.width, alignment: .leading)
            if land.scrolls {
                // The accessibility sizes: the day, the page, the books and
                // the strip, scrolled. The page's turn waits on no scroll,
                // and the scroll on a turn (`PageTurner`).
                ScrollView(.vertical) {
                    column
                        .padding(.leading, land.x)
                        .padding(.top, land.top)
                        .padding(.bottom, land.gap * 2)
                        .frame(width: full.width, alignment: .leading)
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(width: full.width, height: full.height)
            } else {
                column
                    .offset(x: land.x, y: land.top)
            }
            TabBarGlass(height: 160, base: palette.floor)
                .frame(width: full.width)
                .offset(y: full.height)
        }
    }

    /// Today's page in the chosen book, as a page: turned sideways with
    /// the book's weight, written on with a tap.
    private func landingPage(_ book: Book, layout: BookLayout, ids: [String], name: String) -> some View {
        let actions = bookActions(onLanding: true)
        let accent = palette.accent
        let state = self.state
        let version = pageVersion(layout)
        let count = book.pages.count
        return ZStack(alignment: .topLeading) {
            PageTurner(
                ids: ids, version: version, current: $currentID, moves: !reduceMotion, animatesJumps: animatesJumps,
                page: { at in
                    AnyView(
                        BookPageView(page: book.pages[at], number: at + 1, layout: layout, actions: actions, landing: name)
                            .accessibilityScrollAction { edge in
                                switch edge {
                                case .leading: turnForVoiceOver(from: at, by: 1, in: book)
                                case .trailing: turnForVoiceOver(from: at, by: -1, in: book)
                                default: break
                                }
                            }
                            .modifier(PageTurnActions(
                                hasNext: at + 1 < count, hasPrevious: at > 0,
                                next: { turnForVoiceOver(from: at, by: 1, in: book) },
                                previous: { turnForVoiceOver(from: at, by: -1, in: book) }
                            ))
                            .environment(state)
                            .tint(accent)
                            .darkRoomInk()
                    )
                },
                onTurn: { touched = true },
                // Pinched: the whole book, its pages laid out small.
                onPinchIn: { leaveLanding(returning: false) { grid = true } },
                shuts: false,
                edge: 0
            )
            .id("landing-\(reduceMotion)-\(selectedBook)")
            if book.pages.isEmpty {
                BookSheet(layout: layout, lined: true, lifted: true)
            }
        }
        .frame(width: layout.width, height: layout.height)
        .clipShape(PagePaper.shape)
        // The page as an object (build 96): the sheets under it, the block
        // of pages down its right, its shadow on the desk, one image that
        // stays put while the page turns over it. It reaches past the page
        // by `PagePaper.reach`, which the page was made smaller by.
        .background(alignment: .topLeading) {
            PaperStack(size: CGSize(width: layout.width, height: layout.height))
        }
        .frame(width: layout.width + PagePaper.reach.width, height: layout.height + PagePaper.reach.height, alignment: .topLeading)
    }

    /// From the landing into the whole book, at once, and then something
    /// done there (writing). Put down, the landing comes back.
    private func leaveLanding(returning: Bool = true, _ act: () -> Void) {
        if let fullLayout { shown = fullLayout }
        fromLanding = returning
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { opened = true }
        act()
    }

    /// The landing at today's page of the book chosen.
    private func landOnToday(_ book: Book) {
        touched = false
        grid = false
        start = readingOurs ? .own : .today
        place(book)
    }

    /// A book card tapped: its today above. A circle's book is the circle
    /// on screen's, so that circle comes on screen first.
    private func select(_ journal: CoverJournal) {
        // One switch at a time: a card tapped while another circle is
        // still coming on screen is let go, not raced against it.
        guard journal.id != selectedBook, !switching else { return }
        guard let circleId = journal.circleId, circleId != state.circle?.id else {
            show(journal, ours: journal.circleId != nil)
            return
        }
        switching = true
        Task {
            await state.switchCircle(to: circleId)
            switching = false
            // A switch that failed leaves the book where it was.
            if state.circle?.id == circleId { show(journal, ours: true) }
        }
    }

    /// The chosen book's today above, and said aloud.
    private func show(_ journal: CoverJournal, ours: Bool) {
        coverPage = journal.id
        if ours { open(ours: true, at: .own) } else { open(ours: false) }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            UIAccessibility.post(notification: .announcement, argument: "Showing \(journal.name)")
        }
    }

    /// The covers, over the landing, at this journal's.
    private func showCovers(_ id: String) {
        coverPage = id
        coverOpen = nil
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.82)) {
            deck = true
        }
    }

    /// A row of the strip: straight to what it's about.
    private func tapRow(_ row: LandingRow) {
        switch row.kind {
        case let .wrote(circleId, first):
            guard let layout = fullLayout ?? shown else { return }
            Task { await openNoticed(page: first ?? "", circleId: circleId, layout: layout) }
        case let .letter(id):
            askedLetter = id
            readingLetters = true
        case .question:
            askingQuestion = true
        }
    }

    /// A circle's book seen for the first time: what's there already is
    /// nothing new.
    private func seedSeen() {
        guard let me = state.myId else { return }
        var seen = LandingSeen(raw: seenRaw)
        var changed = false
        for (circle, days) in state.recentShared where seen.seen(by: me, in: circle) == nil {
            seen.mark(LandingNews.others(in: days).map(\.id), by: me, in: circle)
            changed = true
        }
        if changed { seenRaw = seen.raw }
    }

    /// A circle's book read: its last week, seen.
    private func markSeen(_ circle: String) {
        // Not before its last week is in hand: marking then would put
        // fewer pages down as seen than were, and old ones would be new.
        guard let me = state.myId, let recent = state.recentShared[circle] else { return }
        var seen = LandingSeen(raw: seenRaw)
        var ids = Set(LandingNews.others(in: recent).map(\.id))
        if circle == state.circle?.id {
            let since = LandingNews.since
            ids.formUnion(LandingNews.others(in: state.sharedDays.filter { $0.day >= since }).map(\.id))
        }
        guard seen.seen(by: me, in: circle) != ids else { return }
        seen.mark(Array(ids), by: me, in: circle)
        seenRaw = seen.raw
    }

    // MARK: two books

    /// A cover tapped: that book, open at its newest page (your own at
    /// today's), growing from where it lay.
    private func openBook(ours wanted: Bool, layout: BookLayout) {
        ours = wanted && state.circle != nil
        grid = false
        touched = false
        start = .today
        let book = ours ? BookBuilder.shared(state, layout: layout) : BookBuilder.book(state, layout: layout)
        go(to: ours ? max(book.pages.count - 1, 0) : book.todayIndex, in: book)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.86)) {
            opened = true
        }
    }

    /// The calendar of the book chosen (build 90): your own, or the circle
    /// on screen's. Which days lead anywhere is worked out once, here: a
    /// day gone by opens only where the book has a page that day.
    #if DEBUG
    private static var monthOpenedOnce = false
    #endif

    private func showMonth(ours wanted: Bool? = nil, layout: BookLayout) {
        let layout = fullLayout ?? shown ?? layout
        let inCircle = (wanted ?? readingOurs) && state.circle != nil
        if inCircle, let circle = state.circle {
            let book = BookBuilder.shared(state, layout: layout)
            monthShown = MonthChoice(circleId: circle.id, pages: book.days, first: nil)
        } else {
            let book = BookBuilder.book(state, layout: layout)
            let made = state.profile?.createdAt.map { LocalDay.text(of: $0) }
            let marked = state.moods.keys.min()
            let first = [made, marked].compactMap { $0 }.min()
            monthShown = MonthChoice(circleId: nil, pages: book.days, first: first)
        }
    }

    /// A book at a day's page: from the calendar (build 90; the answer
    /// sheet's rows from build 73). Your own book, or, with a circle, its
    /// shared one (the circle on screen's), at your own page there today.
    private func openDay(_ day: String, inCircle circleId: String? = nil) {
        // The page as it's laid out now.
        guard let layout = fullLayout ?? shown else { return }
        let wanted = circleId != nil && circleId == state.circle?.id
        ours = wanted
        grid = false
        touched = false
        let today = LocalDay.text(of: .now)
        start = wanted && day == today ? .own : .day(day)
        coverPage = wanted ? (circleId ?? "mine") : "mine"
        let book = wanted ? BookBuilder.shared(state, layout: layout) : BookBuilder.book(state, layout: layout)
        let at: Int
        if wanted && day == today {
            at = book.ownIndex ?? book.todayIndex
        } else {
            at = book.index(day: day) ?? book.index(onDay: day) ?? book.todayIndex
        }
        go(to: at, in: book)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.86)) {
            opened = true
        }
    }

    /// A cover opened (build 53): your own book, or a circle's shared one.
    /// A circle other than the one on screen becomes the one on screen
    /// first, since the shared journal is the circle on screen's.
    private func openBook(_ journal: CoverJournal, layout: BookLayout) {
        guard let circleId = journal.circleId else {
            openBook(ours: false, layout: layout)
            return
        }
        if circleId == state.circle?.id {
            openBook(ours: true, layout: layout)
            return
        }
        Task {
            await state.switchCircle(to: circleId)
            openBook(ours: true, layout: layout)
        }
    }

    /// The page a notice is about: its circle on screen, its shared journal
    /// fetched again (the page is new), open at that page.
    private func openNoticed(page pageId: String, circleId: String, layout: BookLayout) async {
        if circleId != state.circle?.id { await state.switchCircle(to: circleId) }
        await state.loadShared()
        coverPage = circleId
        ours = state.circle != nil
        let book = BookBuilder.shared(state, layout: layout)
        touched = true
        go(to: book.index(sharedPage: pageId) ?? max(book.pages.count - 1, 0), in: book)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.86)) {
            opened = true
        }
    }

    /// The book shut, back to the landing (build 88; it was the covers).
    private func shut() {
        guard writing == nil else { return }
        grid = false
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.38, dampingFraction: 0.9)) {
            opened = false
        }
    }

    /// Open one book or the other, at its newest page (or, a page just
    /// shared, at the spread it landed on). Instant but for a
    /// quick fade.
    private func open(ours wanted: Bool, at page: BookStart = .today) {
        withAnimation(.easeInOut(duration: 0.15)) { ours = wanted }
        grid = false
        touched = false
        start = page
        // The page in view was the other book's; `follow` finds this
        // one's newest as soon as its pages are in hand.
        currentID = nil
    }

    /// A page shared from your own book, or taken back from the circle's:
    /// it's in the other book now, so that's the one that opens, at it.
    private func moved(_ page: DayPage, shared: Bool, to person: String? = nil) async {
        guard await state.sharePage(page, shared: shared, to: person) else { return }
        if shared {
            await state.loadShared()
            open(ours: true, at: .shared(page.id))
        } else {
            open(ours: false, at: .day(page.day))
        }
    }

    /// Your own book, at today's page.
    private func openToday() {
        ours = false
        grid = false
        touched = false
        start = .today
        guard let shown else { return }
        let book = BookBuilder.book(state, layout: shown)
        go(to: book.todayIndex, in: book)
    }

    /// "+": write today's page, in your own book or in the shared journal
    /// of the circle on screen. A day has a page in each book (build 87),
    /// so writing in one never touches the other; only a page already in
    /// the circle's book today, for the whole circle or one person, would
    /// be moved between them, and that's asked about first.
    private func wants(_ wanted: PageLanding) {
        let ours = Shelf.page(on: WidgetSnapshot.day(.now), in: state.circle?.id, of: state.journalPages)
        let elsewhere: Bool
        switch wanted {
        case .asIs, .privately: elsewhere = false
        case .shared: elsewhere = ours?.recipient != nil
        case .person(let person): elsewhere = ours.map { $0.recipient?.id != person.id } ?? false
        }
        if elsewhere { moving = wanted } else { begin(wanted) }
    }

    private var movingTitle: String {
        switch moving {
        case .person(let person): "Share today's page with \(person.displayName ?? "them")?"
        default: "Share today's page?"
        }
    }

    private func movingMessage(_ wanted: PageLanding) -> String {
        let circle = state.circle?.name ?? "your circle"
        let ours = Shelf.page(on: WidgetSnapshot.day(.now), in: state.circle?.id, of: state.journalPages)
        let now = (ours?.recipient?.displayName).map { "is for \($0)" } ?? "is shared with all of \(circle)"
        switch wanted {
        case .person(let person):
            let name = person.displayName ?? "them"
            return "Today's page in \(circle)'s book \(now), and a day has one page there. Going on puts all of it in \(name)'s book, where only \(name) reads it."
        default:
            return "Today's page in \(circle)'s book \(now), and a day has one page there. Going on shares all of it with \(circle)."
        }
    }

    private func begin(_ wanted: PageLanding) {
        landing = wanted
        // Under the writing, the book it will be in.
        switch wanted {
        case .asIs, .privately: openToday()
        case .shared, .person:
            if state.circle != nil { open(ours: true, at: .own) } else { openToday() }
        }
        write(.today)
    }

    private func present<Item>(_ item: Binding<Item?>) -> Binding<Bool> {
        Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
    }

    /// Begin writing where the page lies: no sheet comes up, the cursor is
    /// simply in the page.
    private func write(_ target: WritingTarget) {
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { writing = target }
    }

    /// A photo from the library onto a page (build 87): read upright and
    /// small, re-encoded on the phone, so nothing of where it was taken
    /// leaves it (the server keeps no EXIF either).
    private func putOnPage(_ item: PhotosPickerItem, page: String) async {
        guard let photo = await LibraryPhoto.load(item, longestSide: 2048),
              let jpeg = photo.image.jpegData(compressionQuality: 0.88) else { return }
        _ = await state.addPagePhoto(to: page, jpeg: jpeg)
    }

    // MARK: the pages and what lies beside them

    /// What a page can do. On the landing, writing opens the whole book
    /// first, under the writing, and the landing comes back when it's put
    /// down.
    private func bookActions(onLanding: Bool = false) -> BookActions {
        let lift: (() -> Void) -> Void = { act in
            if onLanding { leaveLanding(act) } else { act() }
        }
        return BookActions(
            // Today's blank page in a circle's book is written for the
            // circle (build 88): it's the circle's page.
            write: { lift { if readingOurs { wants(.shared) } else { write(.today) } } },
            edit: { page in lift { write(.page(page)) } },
            changeInk: { page, ink in Task { _ = await state.editPage(page, ink: ink) } },
            delete: { tearingOut = $0 },
            openPhoto: { held in
                openedPhoto = held.id
                viewing = true
            },
            deleteReflection: { forgetting = $0 },
            deleteLetter: { discarding = $0 },
            reportLetter: { reporting = $0 },
            shareWith: hasOurs ? state.circle?.name : nil,
            // A page shared leaves your book for the circle's (build 87):
            // the circle's book opens at it.
            share: { page in Task { await moved(page, shared: true) } },
            makePrivate: { page in Task { _ = await state.sharePage(page, shared: false) } },
            heart: { page in
                if !page.hearted { Haptics.liked() }
                Task { await state.heartPage(page) }
            },
            reportPage: { reportingPage = $0 },
            editShared: { shared in
                if let page = state.journalPages.first(where: { $0.id == shared.id }) { lift { write(.page(page)) } }
            },
            privateShared: { shared in
                // Taken back, it leaves the circle's book for your own,
                // which opens at it.
                if let page = state.journalPages.first(where: { $0.id == shared.id }) {
                    Task { await moved(page, shared: false) }
                }
            },
            people: hasOurs ? people : [],
            shareWithPerson: { page, person in Task { await moved(page, shared: true, to: person.id) } },
            myId: state.myId,
            reportAnswer: { reportingAnswer = $0 },
            addPhoto: { id in
                photoFor = id
                picking = true
            },
            removePhoto: { id, photo in takingOff = TakingOff(page: id, photo: photo) }
        )
    }

    /// Changes when anything on any page does, so the pages kept ready on
    /// either side are made again.
    private func pageVersion(_ layout: BookLayout) -> Int {
        var hasher = Hasher()
        hasher.combine(state.journalPages)
        hasher.combine(state.threads)
        hasher.combine(state.lettersReceived.opened)
        hasher.combine(state.reflections)
        hasher.combine(state.journalTitle)
        hasher.combine(state.sharedDays)
        hasher.combine(state.questionDays)
        hasher.combine(state.circle?.name)
        hasher.combine(ours)
        hasher.combine(layout)
        return hasher.finalize()
    }

    private func pages(_ book: Book, layout: BookLayout, ids: [String], index: Int) -> some View {
        let actions = bookActions()
        let accent = palette.accent
        let state = self.state
        let version = pageVersion(layout)
        let shared = readingOurs
        let whole = CGSize(width: layout.width + BookLayout.edge, height: layout.height)
        let count = book.pages.count

        return ZStack(alignment: .topLeading) {
            PageTurner(
                ids: ids, version: version, current: $currentID, moves: !reduceMotion, animatesJumps: animatesJumps,
                page: { at in
                    AnyView(
                        BookPageView(page: book.pages[at], number: at + 1, layout: layout, actions: actions)
                            // Turning without the swipe (build 67): VoiceOver's
                            // three-finger swipe, as in any paged view, and two
                            // actions for the rotor. Until now the only way was
                            // the ribbon, an 18pt strip at the screen's edge.
                            // Pages are oldest first: on is toward today.
                            .accessibilityScrollAction { edge in
                                switch edge {
                                case .leading: turnForVoiceOver(from: at, by: 1, in: book)
                                case .trailing: turnForVoiceOver(from: at, by: -1, in: book)
                                default: break
                                }
                            }
                            .modifier(PageTurnActions(
                                hasNext: at + 1 < count, hasPrevious: at > 0,
                                next: { turnForVoiceOver(from: at, by: 1, in: book) },
                                previous: { turnForVoiceOver(from: at, by: -1, in: book) }
                            ))
                            .environment(state)
                            .tint(accent)
                            .darkRoomInk()
                    )
                },
                onTurn: { touched = true },
                onPinchIn: { withAnimation(.easeOut(duration: 0.25)) { grid = true } },
                onScrub: { y in
                    guard count > 1 else { return }
                    let along = (y - layout.trackTop) / max(layout.trackBottom - layout.trackTop, 1)
                    // The top of the ribbon is today; the foot, the first page.
                    let at = Int(((1 - min(max(along, 0), 1)) * CGFloat(count - 1)).rounded())
                    scrubbing = true
                    animatesJumps = false
                    touched = true
                    if book.pages[at].id != currentID { currentID = book.pages[at].id }
                },
                onScrubEnd: {
                    scrubbing = false
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(150))
                        if !scrubbing { animatesJumps = true }
                    }
                },
                onClose: { shut() }
            )
            // Made again if Reduce Motion changes, and for the other book.
            .id("\(reduceMotion)-\(shared)")
            .transition(.opacity)
            .frame(width: whole.width, height: whole.height)

            if book.pages.isEmpty {
                // Nothing fetched yet (or nothing can be): a page all the same.
                BookSheet(layout: layout, lined: true)
                if state.offline {
                    PageHeading(text: "Not here yet.", layout: layout)
                }
            }

            BookEdge(
                book: book, layout: layout, index: index, accent: accent, scrubbing: scrubbing,
                step: { by in jump(to: index + by, in: book) }
            )
            .opacity(grid ? 0 : 1)

            // The "+", at the foot of the page on the right.
            PlusMenu(
                layout: layout, accent: accent, showsOurs: hasOurs,
                canWrite: state.journalWritable,
                people: people,
                writePrivately: { wants(.privately) },
                writeShared: { wants(.shared) },
                writeTo: { wants(.person($0)) }
            )
            .opacity(grid ? 0 : 1)
            // The page is read first, then the "+", then the ribbon (build
            // 67; they came before the page). The ribbon's own priority is
            // on it, in `BookEdge`: put on the edge's whole stack, it made
            // the ribbon's element as big as the screen.
            .accessibilitySortPriority(-1)

            if grid {
                BookGrid(book: book, layout: layout, current: index, floor: palette.floor, accent: accent) { picked in
                    if let picked, book.pages.indices.contains(picked) {
                        animatesJumps = false
                        currentID = book.pages[picked].id
                        touched = true
                    }
                    withAnimation(.easeOut(duration: 0.25)) { grid = false }
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(300))
                        animatesJumps = true
                    }
                }
                // VoiceOver keeps to the grid while it's open. (The page,
                // the edge and the "+" behind it used to say
                // `accessibilityHidden(grid)`, but a `false` there isn't
                // nothing: it overrode the bead's own hiding, so the bead
                // was read, and made the page turner a page-sized element
                // with no label. Seen in build 66's VoiceOver walk.)
                .accessibilityAddTraits(.isModal)
                .transition(.opacity.combined(with: .scale(scale: 1.06)))
            }
        }
        .frame(width: whole.width, height: whole.height, alignment: .topLeading)
    }

    // MARK: where the journal is open

    /// Put the journal at the page it was asked to be at.
    private func place(_ book: Book) {
        let at: Int
        switch start {
        case .today: at = book.todayIndex
        case .day(let day): at = book.index(day: day) ?? book.index(onDay: day) ?? book.todayIndex
        case .own: at = book.ownIndex ?? book.todayIndex
        case .shared(let id): at = book.index(sharedPage: id) ?? max(book.pages.count - 1, 0)
        }
        go(to: at, in: book)
    }

    /// Go to a page without turning the pages between.
    private func go(to at: Int, in book: Book) {
        animatesJumps = false
        currentID = book.pages.indices.contains(at) ? book.pages[at].id : nil
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(120))
            animatesJumps = true
        }
    }

    /// The book changed under the page in view. Before anyone has turned a
    /// page, go where the journal was asked to be (its pages may only now
    /// have arrived). After that the page in view stays the page in view;
    /// if it's the one that went, find the nearest thing to it.
    private func follow(_ book: Book) {
        let stillHere = currentID.flatMap(book.index(id:)) != nil
        // (A page that has gone was taken out by hand, which is as good as
        // a page turned: that's not the book still arriving.)
        if !touched, stillHere || currentID == nil {
            place(book)
            return
        }
        touched = true
        guard let currentID, !stillHere else { return }
        // Today's blank page goes when it's written, and what was written
        // is where to be; a long day's later part goes when the day is cut
        // shorter, and its first part is still there. Otherwise, as near
        // as there is.
        if currentID == "today" {
            go(to: book.todayIndex, in: book)
        } else if let cut = currentID.lastIndex(of: "-"),
                  let first = book.index(id: String(currentID[..<cut]) + "-0") {
            go(to: first, in: book)
        } else {
            go(to: min(lastIndex, max(book.pages.count - 1, 0)), in: book)
        }
    }

    /// Turn to a page: a tap on the tab, a step from VoiceOver.
    private func jump(to target: Int, in book: Book) {
        guard book.pages.indices.contains(target), book.pages[target].id != currentID else { return }
        touched = true
        currentID = book.pages[target].id
    }

    /// A page turned by VoiceOver: turned, and said where it landed, as a
    /// paged view says it ("Saturday, 14 November 2026. Page 64 of 65").
    private func turnForVoiceOver(from at: Int, by: Int, in book: Book) {
        guard let target = Shelf.turn(from: at, by: by, count: book.pages.count) else { return }
        jump(to: target, in: book)
        let said = "\(book.pages[target].name). Page \(target + 1) of \(book.pages.count)"
        UIAccessibility.post(notification: .pageScrolled, argument: said)
    }

    /// Turn to a page by its name, from somewhere the book isn't in hand
    /// (the Letters sheet).
    private func turn(to id: String) {
        guard let shown else { return }
        let book = BookBuilder.book(state, layout: shown)
        if let at = book.index(id: id) { jump(to: at, in: book) }
    }
}

/// "Next Page" and "Previous Page" in VoiceOver's actions, where there's a
/// page to turn to.
private struct PageTurnActions: ViewModifier {
    let hasNext: Bool
    let hasPrevious: Bool
    let next: () -> Void
    let previous: () -> Void

    func body(content: Content) -> some View {
        content
            .accessibilityActions {
                if hasNext { Button("Next Page", action: next) }
                if hasPrevious { Button("Previous Page", action: previous) }
            }
    }
}

/// The foot of the page and of the book's edge, under the tab bar: paper
/// and nothing on it, so the bar sits on the page.
private struct BookFoot: View {
    @Environment(\.colorScheme) private var colorScheme
    let layout: BookLayout
    let height: CGFloat
    /// What's past the book's edge (the Duo's dock strip), and its color.
    let beyond: CGFloat
    let floor: Color

    var body: some View {
        HStack(spacing: 0) {
            // The page's own paper, run on under the bar (build 96).
            PaperSheet(size: CGSize(width: layout.width, height: height), lifted: false)
            ZStack(alignment: .leading) {
                EdgeStripes()
                PagePaper.next.frame(width: 2)
            }
            .frame(width: BookLayout.edge)
            floor.frame(width: beyond)
        }
        .frame(height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The block of pages in cross-section: a stripe a sheet (build 96).
private struct EdgeStripes: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(PagePaper.blockDarkUI)))
            var stripes = Path()
            var x: CGFloat = 1
            while x < size.width {
                stripes.addRect(CGRect(x: x, y: 0, width: 1, height: size.height))
                x += 2
            }
            context.fill(stripes, with: .color(Color(PagePaper.blockLightUI)))
        }
    }
}

// MARK: - The fore-edge

/// What stays put down the right while the pages turn: the edge of the next
/// page, the rest of the book stacked behind it, the ribbon that says how
/// far back you are (dragged, it goes there), and the months marked along
/// it.
private struct BookEdge: View {
    @Environment(\.colorScheme) private var colorScheme
    let book: Book
    let layout: BookLayout
    let index: Int
    let accent: Color
    let scrubbing: Bool
    /// A page newer (+1) or older (-1), for VoiceOver.
    let step: (Int) -> Void

    /// A month's mark on the ribbon: where it begins, and where its name
    /// goes when there's room for one.
    private struct Mark {
        let y: CGFloat
        let name: String
        let nameTop: CGFloat?
    }

    /// How far down the ribbon a page is: today's at the top, the first
    /// page at the foot.
    private func y(_ at: Int) -> CGFloat {
        let count = book.pages.count
        guard count > 1 else { return layout.trackTop }
        return layout.trackTop + (1 - CGFloat(at) / CGFloat(count - 1)) * (layout.trackBottom - layout.trackTop)
    }

    private var marks: [Mark] {
        var made: [Mark] = []
        // Newest first, so each month's name can sit at the top of its
        // stretch, under the mark before it.
        // (The newest starts a little down, clear of the ribbon's bead
        // when it's at the top, on today's page.)
        var above = layout.trackTop + 5
        let calendar = Calendar.current
        for (at, page) in book.pages.enumerated().reversed() {
            // A month begins at its first page (its opening page, in your
            // own book; the shared one has none).
            guard at == 0 || !calendar.isDate(page.date, equalTo: book.pages[at - 1].date, toGranularity: .month)
            else { continue }
            let here = y(at)
            made.append(Mark(
                y: here,
                name: page.date.formatted(.dateTime.month(.abbreviated)).uppercased(),
                nameTop: here - above >= 24 ? above + 4 : nil
            ))
            above = here
        }
        return made
    }

    var body: some View {
        let dark = colorScheme == .dark
        let x0 = layout.width
        let wide = BookLayout.edge
        let at = y(index)
        ZStack(alignment: .topLeading) {
            Canvas { context, size in
                // Every page behind this one, edge-on: the block in
                // cross-section, a stripe a sheet (build 96).
                context.fill(
                    Path(CGRect(x: x0, y: 0, width: wide, height: size.height)), with: .color(Color(PagePaper.blockDarkUI))
                )
                var stripes = Path()
                var x = x0 + 2
                while x < x0 + wide {
                    stripes.addRect(CGRect(x: x, y: 0, width: 1, height: size.height))
                    x += 2
                }
                context.fill(stripes, with: .color(Color(PagePaper.blockLightUI)))
                // The very next page: a sliver of it shows past this one.
                context.fill(Path(CGRect(x: x0, y: 0, width: 2, height: size.height)), with: .color(PagePaper.next))
                let line = Color(PagePaper.shadowUI).opacity(dark ? 0.5 : 0.12)
                context.fill(Path(CGRect(x: x0, y: 0, width: 0.5, height: size.height)), with: .color(line))
                context.fill(Path(CGRect(x: x0 + 2, y: 0, width: 0.5, height: size.height)), with: .color(line))
                // This page's shadow on what's under it.
                context.fill(
                    Path(CGRect(x: x0 + 2.5, y: 0, width: 6, height: size.height)),
                    with: .linearGradient(
                        Gradient(colors: [Color(PagePaper.shadowUI).opacity(dark ? 0.35 : 0.10), .clear]),
                        startPoint: CGPoint(x: x0 + 2.5, y: 0), endPoint: CGPoint(x: x0 + 8.5, y: 0)
                    )
                )
                // The months, marked as a thumb index marks its letters.
                let quiet = PagePaper.secondary
                for mark in marks {
                    context.fill(
                        Path(CGRect(x: x0 + 4, y: mark.y.rounded(), width: wide - 10, height: 0.5)),
                        with: .color(quiet.opacity(0.7))
                    )
                    guard let top = mark.nameTop else { continue }
                    var turned = context
                    turned.translateBy(x: x0 + 7, y: top)
                    turned.rotate(by: .degrees(90))
                    turned.draw(
                        Text(mark.name)
                            .font(.system(size: 6.5, weight: .semibold))
                            .tracking(0.7)
                            .foregroundStyle(quiet.opacity(0.9)),
                        at: .zero, anchor: .leading
                    )
                }
                // The ribbon.
                context.fill(
                    Path(roundedRect: CGRect(
                        x: x0 + wide - 6, y: layout.trackTop - 8,
                        width: 3, height: layout.trackBottom - layout.trackTop + 16
                    ), cornerRadius: 1.5),
                    with: .color(accent.opacity(dark ? 0.4 : 0.38))
                )
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            // The same, for VoiceOver: a thing to adjust.
            Color.clear
                .frame(width: wide, height: layout.trackBottom - layout.trackTop)
                .offset(x: x0, y: layout.trackTop)
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel("Place in the journal")
                .accessibilitySortPriority(-2)
                .accessibilityValue(book.pages.indices.contains(index) ? "Page \(index + 1). \(book.pages[index].name)" : "")
                .accessibilityHint("Swipe up for a newer page, down for an older one")
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: step(1)
                    case .decrement: step(-1)
                    @unknown default: break
                    }
                }

            // Where you are on the ribbon.
            Circle()
                .fill(accent)
                .overlay(Circle().strokeBorder(PagePaper.next, lineWidth: 1.5))
                .frame(width: scrubbing ? 13 : 9, height: scrubbing ? 13 : 9)
                .shadow(color: .black.opacity(0.2), radius: 1, y: 0.5)
                .position(x: x0 + wide - 4.5, y: at)
                .animation(scrubbing ? nil : .spring(response: 0.3, dampingFraction: 0.85), value: at)
                .animation(.easeOut(duration: 0.15), value: scrubbing)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            if scrubbing, book.pages.indices.contains(index) {
                let page = book.pages[index]
                Text(page.heading ?? page.name)
                    .font(.system(.footnote, design: .rounded).weight(.medium))
                    .foregroundStyle(Ink.black.pageColor)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background {
                        Capsule()
                            .fill(PagePaper.page)
                            .overlay(Capsule().strokeBorder(PagePaper.secondary.opacity(0.35), lineWidth: 0.5))
                            .shadow(color: .black.opacity(dark ? 0.5 : 0.14), radius: 6, y: 2)
                    }
                    .frame(width: x0 - 14, alignment: .trailing)
                    .position(x: (x0 - 14) / 2, y: min(max(at, layout.safeTop + 18), layout.height - 20))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }
        }
        .frame(width: x0 + wide, height: layout.height, alignment: .topLeading)
        .animation(.easeOut(duration: 0.15), value: scrubbing)
    }
}

// MARK: - Which book, and the "+"

/// The "+" (build 53: a 61pt glass circle at the foot of the page, on
/// the right; it was a small mark at the head beside "Mine" and "Ours").
/// The same three destinations as build 52: privately, the shared journal,
/// one person.
private struct PlusMenu: View {
    let layout: BookLayout
    let accent: Color
    /// Whether there's a shared journal to write to.
    let showsOurs: Bool
    let canWrite: Bool
    /// The circle's other members, for a page shared with one of them.
    var people: [CircleMember] = []
    let writePrivately: () -> Void
    let writeShared: () -> Void
    var writeTo: (CircleMember) -> Void = { _ in }

    var body: some View {
        Group {
            if canWrite {
                if showsOurs {
                    Menu {
                        Button(action: writePrivately) { Label("Write privately", systemImage: "lock") }
                        Button(action: writeShared) {
                            Label("Write to the shared journal", systemImage: "person.2")
                        }
                        if !people.isEmpty {
                            Menu {
                                ForEach(people) { person in
                                    Button(person.displayName ?? "Someone") { writeTo(person) }
                                }
                            } label: {
                                Label("Write to one person", systemImage: "person")
                            }
                        }
                    } label: {
                        // The menu's own button is what's read; its label
                        // drawn inside it was a second, unnamed button in
                        // the tree (build 67).
                        PlusGlass(tint: accent)
                            .accessibilityHidden(true)
                    }
                    .accessibilityLabel("Write today's page")
                } else {
                    // Nowhere to share to: the "+" simply writes.
                    Button(action: writePrivately) { PlusGlass(tint: accent) }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Write today's page")
                }
            }
        }
        // Its right edge a little past the writing's margin, its middle on
        // the line of the page's number.
        .position(x: layout.right - 26, y: layout.numberY)
    }
}

// MARK: - The pages, small

/// Every page laid out small, six to a screen, after a pinch in. A tap on
/// one goes to it; a pinch out goes back to the page that was open.
private struct BookGrid: View {
    let book: Book
    let layout: BookLayout
    let current: Int
    let floor: Color
    let accent: Color
    /// The page picked, or nil to go back where it was.
    let done: (Int?) -> Void

    var body: some View {
        let gap: CGFloat = 16
        let side: CGFloat = 20
        let top = layout.safeTop + 44
        // Over the page and the fore-edge both.
        let whole = layout.width + BookLayout.edge
        let width = ((whole - layout.safeLeading - side * 2 - gap) / 2).rounded(.down)
        // Three rows to a screen, so six pages show at once.
        let height = ((layout.height - top - gap * 3) / 3).rounded(.down)
        ZStack(alignment: .top) {
            floor
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVGrid(columns: [GridItem(.fixed(width), spacing: gap), GridItem(.fixed(width))], spacing: gap) {
                        ForEach(Array(book.pages.enumerated()), id: \.element.id) { at, page in
                            Button { done(at) } label: {
                                BookThumb(page: page, number: at + 1, layout: layout, width: width, height: height)
                                    .overlay {
                                        if at == current {
                                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                                .strokeBorder(accent, lineWidth: 1.5)
                                        }
                                    }
                                    .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
                            }
                            .buttonStyle(PressedPrint())
                            .id(page.id)
                            .accessibilityLabel("Page \(at + 1). \(page.name)")
                        }
                    }
                    .padding(.leading, layout.safeLeading + side)
                    .padding(.trailing, side)
                    .padding(.top, top)
                    .padding(.bottom, gap)
                }
                .onAppear {
                    if book.pages.indices.contains(current) {
                        proxy.scrollTo(book.pages[current].id, anchor: .center)
                    }
                }
            }
            // Its own strip under the status bar, with the way back.
            HStack {
                Text("Pages")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Done") { done(nil) }
                    .wordButton()
            }
            .padding(.leading, layout.safeLeading + side)
            .padding(.trailing, side)
            .frame(height: 44)
            .padding(.top, layout.safeTop)
            .background(floor)
        }
        .frame(width: whole, height: layout.height)
        .simultaneousGesture(
            MagnifyGesture().onEnded { pinch in
                if pinch.magnification > 1.15 { done(nil) }
            }
        )
    }
}

/// A photo about to come off a page (build 87).
struct TakingOff: Identifiable {
    let page: String
    let photo: PagePhoto
    var id: String { photo.id }
}

/// Where the landing's parts lie (build 88): the day, today's page, the row
/// of books, and as many rows of the strip as leave the page room.
///
/// At the accessibility sizes (build 93) it doesn't fit one screen, and
/// doesn't try: it `scrolls`. The day takes the height it needs, the page
/// is at least four lines of writing, every row of the strip is there, and
/// a drag up the page scrolls while a drag across still turns it.
private struct LandingFrame {
    let width: CGFloat
    let x: CGFloat
    let top: CGFloat
    /// The day's height, short of the accessibility sizes (it was 56).
    let head: CGFloat
    let gap: CGFloat = 14
    /// "Nothing new since you last looked.", in Footnote.
    let quiet: CGFloat
    let rows: Int
    let page: BookLayout
    let scrolls: Bool

    init(room: CGSize, insets: EdgeInsets, rows wanted: Int, scrolls: Bool) {
        let safe = room.width - insets.leading - insets.trailing
        width = max(min(safe - 32, 560), 160)
        x = insets.leading + (safe - width) / 2
        top = insets.top + 4
        head = LandingHeader.height()
        quiet = UIFontMetrics(forTextStyle: .footnote).scaledValue(for: 22).rounded()
        self.scrolls = scrolls
        if scrolls {
            rows = wanted
            // As much of the room as is under the day (its weekday, and the
            // book's name under it), and never less than four lines.
            let probe = BookLayout(size: CGSize(width: width, height: 1000), safeTop: 0)
            let least = probe.contentTop + 4 * probe.pitch + BookLayout.foot
            let under = room.height - top - head - 44 - 6 - 12
            // The page as an object reaches past itself (the sheets under
            // it, its block of pages): it's that much smaller (build 96).
            page = BookLayout(
                size: CGSize(width: width - PagePaper.reach.width, height: max(least, under) - PagePaper.reach.height),
                safeTop: 0, headless: true
            )
            return
        }
        let books = LandingBooks.height()
        let row = LandingStrip.rowHeight()
        let pageTop = top + head + 6
        let available = room.height - pageTop - gap - books - gap - 12
        let least = min(300, available * 0.55)
        rows = min(wanted, max(1, Int((available - least) / row)))
        let strip = wanted == 0 ? quiet : CGFloat(rows) * row
        page = BookLayout(
            size: CGSize(width: width - PagePaper.reach.width, height: max(200, available - strip) - PagePaper.reach.height),
            safeTop: 0, headless: true
        )
    }
}
