import SwiftUI

// `Scrapbook` and `Placement`, the layout of a day of several photos, are
// in `Shared/ScrapbookLayout.swift` since build 84, so the widget draws a
// day the same way the app does.

extension View {
    /// A single photo sits in its print; a scrapbook's prints are each their
    /// own, so the page as a whole has no frame.
    @ViewBuilder
    func printed(_ photo: Photo) -> some View {
        if photo.pictures.count > 1 { self } else { asPrint() }
    }
}
