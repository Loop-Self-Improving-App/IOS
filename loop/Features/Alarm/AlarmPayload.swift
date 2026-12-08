import Foundation

/// Body for POST /alarms and PUT /alarms/{id}. The server stores a wall-clock
/// time, so only the hour and minute of `alarm.time` are sent.
nonisolated struct AlarmPayload: Encodable, Equatable, Sendable {
    let hour: Int
    let minute: Int
    let isRepeating: Bool
    let repeatDays: [AlarmWeekday]
    let label: String
    let sound: AlarmSound
    let snoozeEnabled: Bool

    init(_ alarm: Alarm, calendar: Calendar) {
        let parts = calendar.dateComponents([.hour, .minute], from: alarm.time)
        hour = parts.hour ?? 0
        minute = parts.minute ?? 0
        isRepeating = alarm.isRepeating
        repeatDays = AlarmWeekday.allCases.filter { alarm.repeatDays.contains($0) }
        label = alarm.label
        sound = alarm.sound
        snoozeEnabled = alarm.snoozeEnabled
    }
}

/// An alarm as the server returns it inside `{"data": ...}`. Only the id is used today.
nonisolated struct ServerAlarm: Decodable, Equatable, Sendable {
    let id: Int
    let hour: Int
    let minute: Int
    let isRepeating: Bool
    let repeatDays: [AlarmWeekday]
    let label: String
    let sound: AlarmSound
    let snoozeEnabled: Bool
}
