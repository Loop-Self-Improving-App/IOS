import SwiftUI

/// One alarm as a compact glass card. The time dims while the alarm is off.
struct AlarmRow: View {
    let alarm: Alarm
    let onTap: () -> Void
    @Binding var isOn: Bool

    /// The name and, if it repeats, the days: "Work, weekdays".
    private var detail: String {
        let name = alarm.label.isEmpty ? "Alarm" : alarm.label
        guard alarm.isRepeating else { return name }
        let days = alarm.repeatSummary
        // Names of days keep their capital letter.
        let isPhrase = ["Every day", "Weekdays", "Weekends"].contains(days)
        return "\(name), \(isPhrase ? days.lowercased() : days)"
    }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                Text(alarm.time, format: .dateTime.hour().minute())
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(alarm.isEnabled ? Color.textPrimary : Color.textSecondary)
                    .frame(height: 40)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.textSecondary)
            }
            .lineLimit(1)
            .padding(.trailing, 76) // Room for the switch.
            .padding(Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular.tint(.surfacePrimary), in: .rect(cornerRadius: 28))
            .contentShape(.rect(cornerRadius: 28))
        }
        .buttonStyle(.plain)
        .overlay(alignment: .trailing) {
            Toggle("Enabled", isOn: $isOn)
                .labelsHidden()
                .tint(.controlSwitchOn)
                .padding(.trailing, Spacing.lg)
        }
        .animation(.smooth(duration: 0.3), value: alarm.isEnabled)
    }
}

#Preview("Alarm row") {
    @Previewable @State var alarm = Alarm(
        hour: 6, minute: 30, repeatDays: [.saturday, .sunday], label: "Work"
    )

    AlarmRow(alarm: alarm, onTap: {}, isOn: $alarm.isEnabled)
        .padding(Spacing.lg)
}
