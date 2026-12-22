import Foundation

// MARK: - Requests

/// Body for POST /alarms and PUT /alarms/{id}. The server stores a wall-clock
/// time, so only the hour and minute of `alarm.time` are sent.
nonisolated struct AlarmRequest: Encodable, Equatable, Sendable {
    let hour: Int
    let minute: Int
    let isRepeating: Bool
    let repeatDays: [AlarmWeekday]
    let label: String
    let sound: AlarmSound
    let snoozeEnabled: Bool
    let isEnabled: Bool

    init(_ alarm: Alarm, calendar: Calendar) {
        let parts = calendar.dateComponents([.hour, .minute], from: alarm.time)
        hour = parts.hour ?? 0
        minute = parts.minute ?? 0
        isRepeating = alarm.isRepeating
        repeatDays = AlarmWeekday.allCases.filter { alarm.repeatDays.contains($0) }
        label = alarm.label
        sound = alarm.sound
        snoozeEnabled = alarm.snoozeEnabled
        isEnabled = alarm.isEnabled
    }
}

// MARK: - Responses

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
    var isEnabled = true
}

nonisolated extension ServerAlarm {
    private enum CodingKeys: String, CodingKey {
        case id, hour, minute, isRepeating, repeatDays, label, sound, snoozeEnabled, isEnabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        hour = try c.decode(Int.self, forKey: .hour)
        minute = try c.decode(Int.self, forKey: .minute)
        isRepeating = try c.decode(Bool.self, forKey: .isRepeating)
        repeatDays = try c.decode([AlarmWeekday].self, forKey: .repeatDays)
        label = try c.decode(String.self, forKey: .label)
        sound = try c.decode(AlarmSound.self, forKey: .sound)
        snoozeEnabled = try c.decode(Bool.self, forKey: .snoozeEnabled)
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
    }
}

nonisolated extension ServerAlarm: Identifiable {
    var time: Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now
    }

    var repeatSummary: String {
        let days = Set(repeatDays)
        if days.isEmpty { return "Once" }
        if days.count == 7 { return "Every day" }
        if days == [.monday, .tuesday, .wednesday, .thursday, .friday] { return "Weekdays" }
        if days == [.saturday, .sunday] { return "Weekends" }
        return AlarmWeekday.allCases
            .filter { days.contains($0) }
            .map { String($0.title.prefix(3)) }
            .joined(separator: ", ")
    }
}
