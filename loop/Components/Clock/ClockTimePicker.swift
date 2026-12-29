import SwiftUI

/// A controlled, 24-hour time picker. Each half is an independently rotating dial.
struct ClockTimePicker: View {
    @Binding var selection: Date
    /// Shows the same dials without responding to touch, e.g. to recap a time set elsewhere.
    var isReadOnly = false

    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var textScale: CGFloat = 1

    private var hours: Binding<Int> {
        Binding(
            get: { calendar.component(.hour, from: selection) },
            set: { setTime(hour: $0, minute: calendar.component(.minute, from: selection)) }
        )
    }

    private var minutes: Binding<Int> {
        Binding(
            get: { calendar.component(.minute, from: selection) },
            set: { setTime(hour: calendar.component(.hour, from: selection), minute: $0) }
        )
    }

    var body: some View {
        GeometryReader { geometry in
            if isReadOnly {
                wheels
                    .allowsHitTesting(false)
            } else if dynamicTypeSize.isAccessibilitySize {
                DatePicker("Time", selection: $selection, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if geometry.size.height < 240 {
                DatePicker("Time", selection: $selection, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.compact)
                    .labelsHidden()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                wheels
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("clock-time-picker")
    }

    private var wheels: some View {
        GeometryReader { geometry in
            let wheelWidth = max((geometry.size.width - Spacing.lg) / 2, 1)
            let fontSize = ClockWheel.fontSize(
                width: wheelWidth, height: max(geometry.size.height, 1), textScale: textScale
            )

            HStack(spacing: Spacing.lg) {
                ClockWheel(value: hours, values: Array(0 ..< 24), label: "Hours, 24-hour clock")
                ClockWheel(
                    value: minutes,
                    values: Array(0 ..< 60),
                    label: "Minutes",
                    isMirrored: true
                )
            }
            .overlay {
                // Sits in the gap, level with the selected numbers and matching them.
                Text(":")
                    .font(.system(size: fontSize, weight: .semibold))
                    .foregroundStyle(.textPrimary)
                    .offset(y: -fontSize * 0.06)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    private func setTime(hour: Int, minute: Int) {
        guard let date = calendar.date(
            bySettingHour: hour,
            minute: minute,
            second: 0,
            of: selection
        )
        else {
            return
        }
        selection = date
    }
}

#Preview("Two-circle clock") {
    @Previewable @State var time =
        Calendar.current.date(
            bySettingHour: 10, minute: 50, second: 0, of: .now
        ) ?? .now

    ClockTimePicker(selection: $time)
        .frame(height: 560)
}
