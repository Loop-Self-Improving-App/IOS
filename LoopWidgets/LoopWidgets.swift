import ActivityKit
import AlarmKit
import SwiftUI
import WidgetKit

@main
struct LoopWidgetsBundle: WidgetBundle {
    var body: some Widget { SnoozeActivity() }
}

/// The countdown shown while an alarm is snoozed. AlarmKit needs it for snooze to work reliably.
struct SnoozeActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<LoopAlarmMetadata>.self) { context in
            HStack {
                Image(systemName: "zzz")
                Spacer()
                SnoozeCountdown(state: context.state)
            }
            .font(.title)
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Image(systemName: "zzz") }
                DynamicIslandExpandedRegion(.trailing) { SnoozeCountdown(state: context.state) }
            } compactLeading: {
                Image(systemName: "zzz")
            } compactTrailing: {
                SnoozeCountdown(state: context.state).frame(maxWidth: 44)
            } minimal: {
                Image(systemName: "zzz")
            }
        }
    }
}

struct SnoozeCountdown: View {
    let state: AlarmPresentationState

    var body: some View {
        if case let .countdown(countdown) = state.mode {
            Text(timerInterval: countdown.startDate...countdown.fireDate, countsDown: true)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
    }
}
