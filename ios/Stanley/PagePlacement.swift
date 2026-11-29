import CoreGraphics
import Foundation

/// Where a journal page's photos lie (build 87). A writer may put up to two
/// on a page, as illustrations, and they're placed, not gridded (the design
/// system's page photograph): two are different sizes, the smaller one
/// lower and over the larger one's edge; one sits a little off the middle.
/// Every phone places a page's photos the same way: from their shapes and
/// the page's id, nothing else. Pure arithmetic, so it's tested.
enum PagePlacement {
    /// How much of a page's column the photos take, in whole ruled lines
    /// so the words under them stay on the rules: about `share` of the
    /// column's height, never taller than wide, and leaving at least
    /// `leave` lines for the words. Zero when there isn't room for a
    /// photo worth the name.
    static func band(width: CGFloat, area: CGFloat, pitch: CGFloat, share: CGFloat = 0.42, leave: Int = 3) -> CGFloat {
        guard pitch > 0, width > 0, area > 0 else { return 0 }
        let lines = Int(area / pitch)
        let wanted = Int((min(area * share, width * 0.78) / pitch).rounded())
        let rows = min(wanted, lines - leave)
        return rows >= 3 ? CGFloat(rows) * pitch : 0
    }

    /// The frames of photos of these shapes (width over height) in a band
    /// of `size`, before each is turned by its own lean. The first is the
    /// larger; with `flip` it's on the right instead of the left.
    static func frames(aspects: [CGFloat], in size: CGSize, flip: Bool) -> [CGRect] {
        let shapes = aspects.prefix(2).map { min(max($0, 0.4), 2.5) }
        guard !shapes.isEmpty, size.width > 0, size.height > 0 else { return [] }
        // Room for each photo's lean and its shadow, so neither is cut.
        let w = size.width, h = size.height
        var frames: [CGRect]
        if shapes.count == 1 {
            var height = h * 0.94
            var width = height * shapes[0]
            if width > w * 0.84 {
                width = w * 0.84
                height = width / shapes[0]
            }
            let x = (w - width) / 2 + (w - width) * 0.18
            frames = [CGRect(x: x, y: (h - height) / 2, width: width, height: height)]
        } else {
            var big = CGSize(width: h * 0.92 * shapes[0], height: h * 0.92)
            var small = CGSize(width: h * 0.64 * shapes[1], height: h * 0.64)
            // The smaller lies over the larger's edge by a little.
            var overlap = min(big.width, small.width) * 0.14
            let span = big.width + small.width - overlap
            let room = w * 0.96
            if span > room {
                let scale = room / span
                big = CGSize(width: big.width * scale, height: big.height * scale)
                small = CGSize(width: small.width * scale, height: small.height * scale)
                overlap *= scale
            }
            let x = (w - (big.width + small.width - overlap)) / 2
            let top = (h - big.height) / 2
            let first = CGRect(origin: CGPoint(x: x, y: top), size: big)
            // Lower than the larger one, its foot a little below the other's.
            let drop = min(h - small.height, top + big.height - small.height + h * 0.04)
            let second = CGRect(x: x + big.width - overlap, y: max(0, drop), width: small.width, height: small.height)
            frames = [first, second]
        }
        guard flip else { return frames }
        return frames.map { CGRect(x: w - $0.maxX, y: $0.minY, width: $0.width, height: $0.height) }
    }

    /// Which way round a page's photos lie: the same for everyone who
    /// reads the page, and not the same on every page.
    static func flips(_ pageId: String) -> Bool {
        pageId.unicodeScalars.reduce(0) { $0 &+ Int($1.value) } % 2 == 1
    }
}
