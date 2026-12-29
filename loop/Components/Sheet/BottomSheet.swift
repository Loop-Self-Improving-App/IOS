import SwiftUI

/// The one bottom sheet: it is as tall as its content, and scrolls only if that can't fit.
/// Change padding, spacing, corner radius or background here and every sheet follows.
///
///     .sheet(isPresented: $isPresented) {
///         BottomSheet { … }
///     }
struct BottomSheet<Content: View>: View {
    @ViewBuilder let content: Content

    @State private var height: CGFloat = 300
    @State private var bottomInset: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.lg) {
                content
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Spacing.lg)
            .padding(.top, Spacing.xxl)
            // Measured from the sheet edge, as in Figma, not from the home indicator.
            .padding(.bottom, Spacing.lg)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) {
                if $0 > 0 { height = ceil($0) }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .ignoresSafeArea(edges: .bottom)
        .onGeometryChange(for: CGFloat.self, of: \.safeAreaInsets.bottom) { bottomInset = $0 }
        // The system adds the home indicator's height to a detent, so take it back out.
        .presentationDetents(
            [.height(height - bottomInset)],
            selection: .constant(.height(height - bottomInset))
        )
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(36)
        .presentationBackground(Color.surfaceSheet)
    }
}
