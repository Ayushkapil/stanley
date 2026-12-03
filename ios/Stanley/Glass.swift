import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

// Build 100, from the brief of 2026-12-03, "Replace the Journal landing
// with the glass version" (boards G1 to G3). Two rules of Quiet Warmth
// change with it: "Chrome floats. Nothing else is a surface." and the room
// takes its colour from the circle's own photographs, far out of focus,
// which is also what gives the glass something to bend.
//
// The room is rendered once, small, from three thumbnails and kept as an
// image: never a live blur of a live or scrolling view. No photographs
// (or none loaded yet): the plain room, no substitute gradient.

// MARK: - Motion

enum GlassMotion {
    /// The spring everything on the landing moves by; Reduce Motion gets a
    /// short ease instead.
    static func spring(_ reduce: Bool) -> Animation {
        reduce ? .easeInOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.82)
    }
}

// MARK: - Loading a thumbnail

/// One photo by its signed link: from memory, from the phone's storage, or
/// fetched, in that order. A refused link asks for fresh ones.
@MainActor
enum RoomPhotos {
    static func image(_ url: URL, state: AppState) async -> UIImage? {
        if let kept = PhotoMemory.image(for: url) { return kept }
        if let data = PhotoDisk.shared.read(url.path), let image = UIImage(data: data) {
            PhotoMemory.keep(image, for: url)
            return image
        }
        guard let (data, response) = try? await URLSession.shared.data(from: url) else { return nil }
        if (response as? HTTPURLResponse)?.statusCode == 403 {
            state.linksExpired()
            return nil
        }
        guard let image = UIImage(data: data) else { return nil }
        PhotoMemory.keep(image, for: url)
        return image
    }
}

// MARK: - The room

/// The room's image, made once for a set of photos and a light or dark
/// room, and kept for the session.
@MainActor
enum RoomImage {
    private static var made: [String: UIImage] = [:]
    /// Worked in sRGB, not Core Image's linear default, so the range below
    /// means the values a screen shows (in linear light 0.15 came out
    /// near 0.4, and the dark room was grey).
    private static let context = CIContext(options: [
        .cacheIntermediates: false,
        .workingColorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
    ])

    static func key(_ ids: [String], dark: Bool) -> String {
        ids.joined(separator: ",") + (dark ? "|d" : "|l")
    }

    static func kept(_ key: String) -> UIImage? { made[key] }

    /// The three photos side by side on a small canvas, blurred far past
    /// recognition, then pressed into the room's range: by day every
    /// channel between 0.94 and 0.985 (about the plain room, #F5F5F6), at
    /// night between 0.07 and 0.15, so ink-muted keeps 4.5:1 on all of it
    /// and every darker ink more.
    static func make(_ photos: [UIImage], dark: Bool, key: String) -> UIImage? {
        if let kept = made[key] { return kept }
        guard !photos.isEmpty else { return nil }
        let size = CGSize(width: 60, height: 130)
        let canvas = UIGraphicsImageRenderer(size: size, format: {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            return format
        }()).image { _ in
            // Each a band from top to bottom, overlapping a little.
            let band = size.height / CGFloat(photos.count)
            for (index, photo) in photos.enumerated() {
                let rect = CGRect(x: 0, y: CGFloat(index) * band - 8, width: size.width, height: band + 16)
                let scale = max(rect.width / photo.size.width, rect.height / photo.size.height)
                let drawn = CGSize(width: photo.size.width * scale, height: photo.size.height * scale)
                photo.draw(in: CGRect(
                    x: rect.midX - drawn.width / 2, y: rect.midY - drawn.height / 2,
                    width: drawn.width, height: drawn.height
                ))
            }
        }
        guard let input = CIImage(image: canvas) else { return nil }
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = input.clampedToExtent()
        blur.radius = 18
        let saturate = CIFilter.colorControls()
        saturate.inputImage = blur.outputImage
        saturate.saturation = 1.5
        let press = CIFilter.colorMatrix()
        press.inputImage = saturate.outputImage
        let (low, high): (CGFloat, CGFloat) = dark ? (0.07, 0.15) : (0.94, 0.985)
        let span = high - low
        press.rVector = CIVector(x: span, y: 0, z: 0, w: 0)
        press.gVector = CIVector(x: 0, y: span, z: 0, w: 0)
        press.bVector = CIVector(x: 0, y: 0, z: span, w: 0)
        press.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        press.biasVector = CIVector(x: low, y: low, z: low, w: 0)
        guard let output = press.outputImage?.cropped(to: input.extent),
              let cg = context.createCGImage(output, from: input.extent) else { return nil }
        let image = UIImage(cgImage: cg)
        made[key] = image
        return image
    }
}

/// The room behind the Journal: the circle's three newest photographs,
/// rendered once and laid as a still image; the plain room until they're
/// in hand, and for good when there are none.
struct RoomBackdrop: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var colorScheme
    @State private var image: UIImage?

    /// The three newest photos in the circle on screen, by id and thumb.
    private var sources: [(id: String, url: URL)] {
        var out: [(id: String, url: URL)] = []
        for item in state.feedItems {
            for photo in item.photo.map({ [$0] }) ?? item.photos ?? [] {
                guard let thumb = photo.urls?.thumb, let url = state.api.absoluteURL(thumb) else { continue }
                out.append((photo.id, url))
                if out.count == 3 { return out }
            }
        }
        return out
    }

    var body: some View {
        let dark = colorScheme == .dark
        let sources = sources
        let key = RoomImage.key(sources.map(\.id), dark: dark)
        ZStack {
            Tokens.room.color(dark: dark)
            if let image = image ?? RoomImage.kept(key), !sources.isEmpty {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .transition(.opacity)
            }
        }
        .ignoresSafeArea()
        // Past the tab's own foot, which stops a little short of the
        // screen's (a white band showed there); nothing clips it.
        .padding(.bottom, -200)
        .accessibilityHidden(true)
        // The app opens to the Journal: Today's photos are asked for here
        // too, once, so the room doesn't wait for Today to be visited.
        .task {
            if !state.todayLoaded, state.circle != nil { await state.refreshToday() }
        }
        .task(id: key) {
            if let kept = RoomImage.kept(key) { image = kept; return }
            guard !sources.isEmpty else { image = nil; return }
            var photos: [UIImage] = []
            for source in sources {
                if let photo = await RoomPhotos.image(source.url, state: state) { photos.append(photo) }
            }
            guard !Task.isCancelled else { return }
            let made = RoomImage.make(photos, dark: dark, key: key)
            withAnimation(.easeOut(duration: 0.35)) { image = made }
        }
    }
}

// MARK: - A book's tint

/// The average colour of a book's cover photograph, for the glass of its
/// slab. Worked out once for each cover and kept.
@MainActor
enum CoverTint {
    private static var made: [String: UIColor] = [:]
    private static let context = CIContext(options: [.cacheIntermediates: false])

    static func kept(_ url: URL?) -> UIColor? { url.flatMap { made[$0.path] } }

    static func tint(_ url: URL, state: AppState) async -> UIColor? {
        if let kept = made[url.path] { return kept }
        guard let image = await RoomPhotos.image(url, state: state), let input = CIImage(image: image) else { return nil }
        let average = CIFilter.areaAverage()
        average.inputImage = input
        average.extent = input.extent
        guard let output = average.outputImage else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        context.render(
            output, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB()
        )
        let color = UIColor(
            red: CGFloat(pixel[0]) / 255, green: CGFloat(pixel[1]) / 255,
            blue: CGFloat(pixel[2]) / 255, alpha: 1
        )
        made[url.path] = color
        return color
    }
}

// MARK: - The dock

/// The dock's measures, for it and for the room the tabs keep clear.
enum Dock {
    /// Its thickness, and the room it keeps clear on its edge.
    static let thickness: CGFloat = 62
    /// From the screen's edge to the dock.
    static let inset: CGFloat = 14
}

/// One place in the dock.
struct DockItem<ID: Hashable>: Identifiable {
    let id: ID
    let title: String
    let symbol: String
}

/// The dock (build 100): permanent and floating, inset from the edges and
/// never full width. Along the bottom on an iPhone; standing on the right
/// edge on the Duo's inner display. The same tabs as before, in the same
/// order, by the same names. Each is a real button, at least 44pt,
/// labelled; from AX3 up the labels drop and the Large Content Viewer
/// carries the names.
struct FloatingDock<ID: Hashable>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorSchemeContrast) private var contrast
    let items: [DockItem<ID>]
    @Binding var selection: ID
    var upright = false

    var body: some View {
        let layout = upright ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ForEach(items) { item in button(item) }
        }
        .padding(upright ? .vertical : .horizontal, upright ? 7 : 5)
        .frame(width: upright ? Dock.thickness : nil, height: upright ? nil : Dock.thickness)
        .frame(maxWidth: upright ? nil : .infinity)
        .glass(in: RoundedRectangle(cornerRadius: 31, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tabs")
    }

    private func button(_ item: DockItem<ID>) -> some View {
        let dark = colorScheme == .dark
        let chosen = item.id == selection
        let muted = contrast == .increased ? Tokens.inkMutedContrast : Tokens.inkMuted
        let bare = typeSize >= .accessibility3
        return Button {
            selection = item.id
        } label: {
            VStack(spacing: 3) {
                Image(systemName: item.symbol)
                    .font(.system(size: 21, weight: chosen ? .semibold : .regular))
                    .frame(height: 24)
                if !bare {
                    Text(item.title)
                        .font(.system(size: 9, weight: chosen ? .semibold : .medium))
                        .tracking(0.3)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .foregroundStyle((chosen ? Tokens.ink : muted).color(dark: dark))
            .frame(minWidth: 52, minHeight: 48)
            .frame(maxWidth: upright ? nil : .infinity)
            .background {
                if chosen {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Tokens.ink.color(dark: dark).opacity(dark ? 0.12 : 0.07))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.title)
        .accessibilityAddTraits(chosen ? [.isSelected] : [])
        .accessibilityShowsLargeContentViewer {
            Image(systemName: item.symbol)
            Text(item.title)
        }
    }
}

/// Whether the dock stands on the right: the Duo's inner display, wide
/// and short, where a bar along the bottom would take the little height
/// there is.
enum DockPlacement {
    static func upright(_ size: CGSize) -> Bool {
        size.width > size.height && size.width > 700
    }
}

/// Hidden while a page is being written: the keyboard and the page take
/// the screen.
struct DockHidden: PreferenceKey {
    static var defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}
