import ComposableArchitecture
import SwiftUI
import UIKit

/// The alarm clock. Saving and the preference buttons belong to the screen that hosts it.
/// While alarm access is off it shows the alarm permission screen instead.
struct AlarmView: View {
    @Bindable var store: StoreOf<AlarmFeature>

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: Spacing.lg) {
            if store.authorizationStatus == .denied {
                Spacer()
                AlarmPermissionView(
                    title: "Never sleep through an alarm with Loop",
                    description: "Alarm access is off. Turn it on in Settings so Loop can wake you at the time you choose.",
                    primaryActionTitle: "Open Settings",
                    secondaryActionTitle: "Skip for Now",
                    primaryAction: {
                        // Coming back to the app refreshes access (scenePhase below).
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            openURL(url)
                        }
                    },
                    secondaryAction: { store.send(.permissionSkipped) }
                )
            } else {
                ClockTimePicker(selection: $store.alarm.time)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, -Spacing.lg)
                    .accessibilityLabel("Alarm time")
                    .onAppear { store.send(.appeared) }

                if let message = store.errorMessage {
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(.danger)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .disabled(store.isSaving)
        .task { store.send(.authorizationRefreshed) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.send(.authorizationRefreshed) }
        }
    }
}

#Preview("Authorized") {
    AlarmView(
        store: Store(initialState: AlarmFeature.State(authorizationStatus: .authorized)) {
            AlarmFeature()
        }
    )
    .safeAreaPadding(.horizontal, Spacing.lg)
}

#Preview("Access off") {
    AlarmView(
        store: Store(initialState: AlarmFeature.State(authorizationStatus: .denied)) {
            AlarmFeature()
        }
    )
    .safeAreaPadding(.horizontal, Spacing.lg)
}
