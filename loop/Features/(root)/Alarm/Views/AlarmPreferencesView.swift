import ComposableArchitecture
import SwiftUI

/// Repeat and snooze behind one round button.
struct AlarmPreferencesView: View {
    @Bindable var store: StoreOf<AlarmFeature>

    var body: some View {
        Menu {
            Menu {
                ForEach(AlarmWeekday.allCases) { day in
                    Toggle(day.title, isOn: repeats(on: day))
                }
                .menuActionDismissBehavior(.disabled) // Pick several days in one go.
            } label: {
                Text("Repeat")
                Text(store.alarm.repeatSummary)
            }

            Toggle("Snooze", isOn: $store.alarm.snoozeEnabled)
        } label: {
            Label("Alarm options", systemImage: "slider.horizontal.3")
        }
        .menuOrder(.fixed)
        .menuStyle(.button)
        .labelStyle(.iconOnly)
        .buttonStyle(.app(.secondary, size: .largeIcon))
    }

    private func repeats(on day: AlarmWeekday) -> Binding<Bool> {
        Binding(
            get: { store.alarm.repeatDays.contains(day) },
            set: { _ in store.alarm.repeatDays.formSymmetricDifference([day]) }
        )
    }
}
