import SwiftUI

/// One alarm as a glass tile. The text dims while the alarm is off.
struct AlarmRow: View {
    let alarm: Alarm
    let onTap: () -> Void
    @Binding var isOn: Bool

    /// Shared by the time and the switch, so they line up.
    private let timeHeight: CGFloat = 56

    private var textColor: Color { alarm.isEnabled ? .textPrimary : .textSecondary }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(alarm.time, format: .dateTime.hour().minute())
                    .font(.system(size: 52, weight: .semibold))
                    .tracking(-1)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(height: timeHeight)
                    .padding(.trailing, 72) // Room for the switch.

                HStack {
                    Text(alarm.label.isEmpty ? "Alarm" : alarm.label)
                        .font(.subheadline)
                        .lineLimit(1)
                    Spacer(minLength: Spacing.md)
                    if alarm.isRepeating { days }
                }
            }
            .foregroundStyle(textColor)
            .padding(Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular.tint(.surfacePrimary), in: .rect(cornerRadius: 28))
            .contentShape(.rect(cornerRadius: 28))
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            Toggle("Enabled", isOn: $isOn)
                .labelsHidden()
                .tint(.controlSwitchOn)
                .frame(height: timeHeight)
                .padding(Spacing.lg)
        }
        .animation(.smooth(duration: 0.3), value: alarm.isEnabled)
    }

    /// The week from Monday, with the repeating days in bold.
    private var days: some View {
        HStack(spacing: Spacing.sm) {
            ForEach(AlarmWeekday.allCases.dropFirst() + [AlarmWeekday.sunday]) { day in
                let repeats = alarm.repeatDays.contains(day)
                Text(day.title.prefix(1))
                    .font(.system(size: 13, weight: repeats ? .semibold : .regular))
                    .foregroundStyle(repeats ? textColor : .textTertiary)
                    .frame(width: 14)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(alarm.repeatSummary)
    }
}

#Preview("Alarm row") {
    @Previewable @State var alarm = Alarm(
        hour: 6, minute: 30, repeatDays: [.saturday, .sunday], label: "Work"
    )

    AlarmRow(alarm: alarm, onTap: {}, isOn: $alarm.isEnabled)
        .padding(Spacing.lg)
}
