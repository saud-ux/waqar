import SwiftUI

/// Builds its page only when it is shown. A `NavigationLink { Page() }` makes `Page` again every time the
/// list it sits in is redrawn; wrapped in this, nothing of the page is made until the row is tapped
/// (owner, 2026-12-26: «بطاقات المشاركة» should load only when you go into it).
struct WaqarLazyView<Content: View>: View {
    private let build: () -> Content
    init(_ build: @escaping () -> Content) { self.build = build }
    var body: some View { build() }
}
