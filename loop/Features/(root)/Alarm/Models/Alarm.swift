import Foundation

/// One alarm. It is saved on the phone, scheduled in AlarmKit under the same ID,
/// and sent to the server unchanged as the backup.
nonisolated struct Alarm: Equatable, Codable, Identifiable, Sendable {
    var id = UUID()
    /// Wall-clock time, not an instant: 07:30 stays 07:30 in any timezone.
    var hour = 7
    var minute = 0
    var repeatDays: Set<AlarmWeekday> = []
    var label = ""
    var sound = AlarmSound.default
    var snoozeEnabled = true
    var isEnabled = true

    var isRepeating: Bool { !repeatDays.isEmpty }

    /// The hour and minute as a date, for the clock picker and formatting.
    var time: Date {
        get {
            Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now
        }
        set {
            hour = Calendar.current.component(.hour, from: newValue)
            minute = Calendar.current.component(.minute, from: newValue)
        }
    }

    var repeatSummary: String {
        if repeatDays.isEmpty { return "Once" }
        if repeatDays.count == 7 { return "Every day" }
        if repeatDays == [.monday, .tuesday, .wednesday, .thursday, .friday] { return "Weekdays" }
        if repeatDays == [.saturday, .sunday] { return "Weekends" }
        return AlarmWeekday.allCases
            .filter { repeatDays.contains($0) }
            .map { String($0.title.prefix(3)) }
            .joined(separator: ", ")
    }
}
