import ComposableArchitecture
import SwiftUI

/// Sound, snooze and repeat as round glass buttons the size of the onboarding arrow.
/// Snooze toggles in place; sound and repeat open a sheet.
struct AlarmPreferencesView: View {
    @Bindable var store: StoreOf<AlarmFeature>
    @State private var sheet: Sheet?

    private enum Sheet: String, Identifiable {
        case sound = "Sound", repeatDays = "Repeat"
        var id: Self { self }
    }

    private var alarm: Alarm { store.alarm }

    private var repeatSummary: String {
        switch alarm.repeatDays.count {
        case 0: "Never"
        case AlarmWeekday.allCases.count: "Every day"
        case let count: "\(count) days"
        }
    }

    var body: some View {
        HStack(spacing: Spacing.md) {
            IconButton(title: "Sound", image: "IconAlarmSound", value: alarm.sound.title) {
                sheet = .sound
            }
            IconButton(title: "Snooze", image: "IconAlarmSnooze", value: alarm.snoozeEnabled ? "On" : "Off", isOn: alarm.snoozeEnabled) {
                store.alarm.snoozeEnabled.toggle()
            }
            .accessibilityAddTraits(.isToggle)
            .sensoryFeedback(.selection, trigger: alarm.snoozeEnabled)
            IconButton(title: "Repeat", image: "IconAlarmRepeat", value: repeatSummary, isOn: alarm.isRepeating) {
                sheet = .repeatDays
            }
        }
        .sheet(item: $sheet) { sheet in
            SettingsSheet(title: sheet.rawValue) {
                switch sheet {
                case .sound:
                    ForEach(AlarmSound.allCases) { sound in
                        SettingsRow(title: sound.title, isSelected: alarm.sound == sound) {
                            store.alarm.sound = sound
                        }
                    }
                case .repeatDays:
                    ForEach(AlarmWeekday.allCases) { day in
                        SettingsRow(title: "Every \(day.title)", isSelected: alarm.repeatDays.contains(day)) {
                            store.alarm.repeatDays.formSymmetricDifference([day])
                        }
                    }
                }
            }
        }
    }
}

private struct SettingsRow: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Button(action: action) {
                HStack {
                    Text(title)
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark").foregroundStyle(.textSecondary)
                    }
                }
                .foregroundStyle(.textPrimary)
                .frame(minHeight: 52)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            Divider()
        }
        .padding(.horizontal, Spacing.sm)
    }
}

/// A round icon button styled like the onboarding arrow; filled when its setting is on.
private struct IconButton: View {
    let title: String
    let image: String
    let value: String
    var isOn = false
    let action: () -> Void

    var body: some View {
        Button(action: action) { Label(title, image: image) }
            .labelStyle(.iconOnly)
            .buttonStyle(isOn
                ? .app(size: .largeIcon, tint: .foregroundPrimary, foreground: .foregroundInverse)
                : .app(.secondary, size: .largeIcon))
            .animation(.easeInOut(duration: 0.2), value: isOn)
            .accessibilityValue(value)
    }
}

private struct SettingsSheet<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        BottomSheet {
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.textPrimary)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) { content }

            Button("Done") { dismiss() }
                .buttonStyle(.app)
        }
    }
}
