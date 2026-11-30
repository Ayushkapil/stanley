import UIKit

/// The app's `PhotoMemory` lives beside `SignedImage`, which needs the
/// whole app. `PageMarks.swift` asks it for photos it never gets here: the
/// format tests set a page's words and photos, they don't draw them.
enum PhotoMemory {
    static func image(for url: URL) -> UIImage? { nil }
    static func keep(_ image: UIImage, for url: URL) {}
}
