import SwiftUI

struct NotificationsView: View {
    // Saved on this phone only; nothing schedules these notifications yet.
    @AppStorage("notifications.bedtime") private var bedtime = true
    @AppStorage("notifications.taskNudge") private var taskNudge = true
    @AppStorage("notifications.morningSummary") private var morningSummary = false
    @AppStorage("notifications.weeklySummary") private var weeklySummary = true

    var body: some View {
        List {
            Section {
                row("Bedtime reminder", icon: "IconInfoBedtime", value: "22:30", isOn: $bedtime)
                row("Task nudge", icon: "IconAppTasks", value: "After 5 min", isOn: $taskNudge)
                row("Morning summary", icon: "IconAppToday", isOn: $morningSummary)
                row("Weekly summary", icon: "IconAppWeek", value: "Sun 19:00", isOn: $weeklySummary)
            }
            .listRowBackground(Color.surfacePrimary)

            Section {
                NotificationPreferencesRow()
            }
            .listRowBackground(Color.surfacePrimary)
        }
        .profileList("Notifications")
    }

    private func row(
        _ title: LocalizedStringKey,
        icon: String,
        value: LocalizedStringKey = "",
        isOn: Binding<Bool>
    ) -> some View {
        Toggle(isOn: isOn) {
            ProfileRow(title, icon: icon, value: Text(value))
        }
        .tint(.controlSwitchOn)
    }
}
