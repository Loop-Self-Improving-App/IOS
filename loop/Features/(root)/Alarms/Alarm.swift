import Foundation

nonisolated struct Alarm: Equatable, Codable, Sendable {
    /// ID on the server. nil until the first successful sync; set → saves replace (PUT).
    var serverID: Int?
    /// AlarmKit ID on this device. nil until scheduled.
    var scheduledID: UUID?
    var time = Date.now
    var repeatDays: Set<AlarmWeekday> = []
    var label = ""
    var sound = AlarmSound.default
    var snoozeEnabled = true
    var isEnabled = true

    var isRepeating: Bool { !repeatDays.isEmpty }

    func nextOccurrence(after now: Date, calendar: Calendar) -> Date? {
        var components = calendar.dateComponents([.hour, .minute], from: time)
        components.second = 0
        return calendar.nextDate(after: now, matching: components, matchingPolicy: .nextTime)
    }
}

nonisolated extension Alarm {
    /// An alarm from the server, ready to edit. Its AlarmKit ID comes from the server ID.
    init(_ server: ServerAlarm, calendar: Calendar) {
        self.init(
            serverID: server.id,
            scheduledID: AlarmScheduler.id(forServerID: server.id),
            time: calendar.date(bySettingHour: server.hour, minute: server.minute, second: 0, of: .now) ?? .now,
            repeatDays: Set(server.repeatDays),
            label: server.label,
            sound: server.sound,
            snoozeEnabled: server.snoozeEnabled,
            isEnabled: server.isEnabled
        )
    }
}

nonisolated enum AlarmWeekday: String, CaseIterable, Codable, Hashable, Identifiable {
    case sunday, monday, tuesday, wednesday, thursday, friday, saturday

    var id: Self { self }
    var title: String { rawValue.capitalized }
}

nonisolated enum AlarmSound: String, CaseIterable, Codable, Hashable, Identifiable {
    case `default`, radar, birds

    var id: Self { self }
    var title: String { rawValue.capitalized }
}
