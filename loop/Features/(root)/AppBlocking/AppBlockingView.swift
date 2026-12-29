import ComposableArchitecture
import FamilyControls
import SwiftUI

struct AppBlockingView: View {
    @Bindable var store: StoreOf<AppBlockingFeature>

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        VStack(spacing: Spacing.md) {
            if store.authorizationStatus == .authorized {
                FamilyActivityPicker(selection: $store.selection.sending(\.selectionChanged))
                    .scrollContentBackground(.hidden)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .mask {
                        if reduceTransparency {
                            Rectangle()
                        } else {
                            // Fade the top edge only; the bottom holds the picker's search field.
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0),
                                    .init(color: .black, location: 0.03),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        }
                    }
                    .background(.backgroundPrimary)
                    .padding(.horizontal, -Spacing.lg)
                    .ignoresSafeArea(.container, edges: .bottom)
            } else {
                PermissionScreen(
                    title: "Protect your focus",
                    description: store.errorMessage
                        ?? "Loop needs permission to lock your distracting apps.",
                    primaryTitle: "Enable App Blocking",
                    secondaryTitle: "Skip for Now",
                    isPrimaryEnabled: store.authorizationStatus != .requesting,
                    primaryAction: { store.send(.authorizationRequested) },
                    secondaryAction: { store.send(.permissionSkipped) }
                ) {
                    LockingAppsAnimation()
                }
            }

            if store.authorizationStatus == .authorized, let message = store.errorMessage {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.danger)
                    .multilineTextAlignment(.center)
            }
        }
        .task { store.send(.task) }
    }
}

#Preview {
    AppBlockingView(store: Store(initialState: AppBlockingFeature.State()) { AppBlockingFeature() })
}
