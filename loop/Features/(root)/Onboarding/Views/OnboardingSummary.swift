import ComposableArchitecture
import FamilyControls
import SwiftUI

/// The last onboarding step's page: what was chosen, one row each. A row jumps back to its step.
struct OnboardingSummary: View {
    let store: StoreOf<OnboardingFeature>

    private var lockedCount: Int {
        let selection = store.appBlocking.selection
        return selection.categoryTokens.count + selection.applicationTokens.count
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.sm) {
                row(
                    "Alarm",
                    icon: "IconAppAlarms",
                    value: store.alarm.alarm.time.formatted(date: .omitted, time: .shortened),
                    step: .alarm
                )
                row("Locked apps", icon: "IconAppLockedApps", value: "\(lockedCount)", step: .apps)
                row(
                    "Locked for",
                    icon: "IconInfoTime",
                    value: "\((store.morningWindowMin ?? .thirty).rawValue) min",
                    step: .morningWindow
                )
                row(
                    "Wake-up tasks",
                    icon: "IconAppTasks",
                    value: "\(store.selectedTaskIDs.count)",
                    step: .tasks
                )
            }
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func row(_ title: String, icon: String, value: String,
                     step: OnboardingStep) -> some View
    {
        Button { store.send(.editTapped(step), animation: .smooth(duration: 0.4)) } label: {
            HStack(spacing: Spacing.md) {
                Image(icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 24, height: 24)
                    .accessibilityHidden(true)
                Text(title)
                Spacer(minLength: Spacing.sm)
                Text(value)
                    .fontWeight(.semibold)
                    .monospacedDigit()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.textTertiary)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.textPrimary)
            .padding(Spacing.lg)
            .background(.surfacePrimary, in: .rect(cornerRadius: Spacing.xl))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Change")
    }
}
