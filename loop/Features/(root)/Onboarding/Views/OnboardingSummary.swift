import ComposableArchitecture
import FamilyControls
import SwiftUI

/// The last onboarding step's page: the alarm on the same dials as the alarm step, read-only.
struct OnboardingSummary: View {
    let store: StoreOf<OnboardingFeature>

    @Environment(\.calendar) private var calendar

    private var alarmTime: String {
        let time = calendar.dateComponents([.hour, .minute], from: store.alarm.alarm.time)
        return String(format: "%02d:%02d", time.hour ?? 0, time.minute ?? 0)
    }

    var body: some View {
        ClockTimePicker(selection: .constant(store.alarm.alarm.time), isReadOnly: true)
            .padding(.horizontal, -Spacing.lg)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Alarm at \(alarmTime)")
    }
}
