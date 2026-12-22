import SwiftUI

extension View {
    /// The heading every screen shares: large, below the toolbar.
    func screenTitle(_ title: LocalizedStringKey) -> some View {
        navigationTitle(title)
            .toolbarTitleDisplayMode(.large)
    }
}
