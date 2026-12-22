import ActivityKit
import AlarmKit
import ComposableArchitecture
import SwiftUI

struct AlarmScheduler: Sendable, DependencyKey {
    var authorizationStatus: @Sendable () async -> PermissionStatus
    var requestAuthorization: @Sendable () async -> PermissionStatus
    var schedule: @Sendable (_ alarm: Alarm, _ replacing: UUID?) async throws -> UUID
    var cancel: @Sendable (_ id: UUID) async throws -> Void
    /// Cancels all AlarmKit alarms on this device.
    var cancelAll: @Sendable () async throws -> Void

    nonisolated static func id(forServerID id: Int) -> UUID {
        let hex = String(id, radix: 16)
        return UUID(uuidString: "00000000-0000-4000-8000-" + String(repeating: "0", count: max(0, 12 - hex.count)) + hex)!
    }

    static let liveValue = Self(
        authorizationStatus: {
            PermissionStatus(AlarmManager.shared.authorizationState)
        },
        requestAuthorization: {
            (try? await AlarmManager.shared.requestAuthorization()).map(PermissionStatus.init) ?? .denied
        },
        schedule: { alarm, previousID in
            let manager = AlarmManager.shared
            if let previousID, try manager.alarms.contains(where: { $0.id == previousID }) {
                try manager.cancel(id: previousID)
            }
            let id = alarm.serverID.map(AlarmScheduler.id(forServerID:)) ?? UUID()
            _ = try await manager.schedule(id: id, configuration: configuration(for: alarm))
            return id
        },
        cancel: { id in
            let manager = AlarmManager.shared
            if try manager.alarms.contains(where: { $0.id == id }) {
                try manager.cancel(id: id)
            }
        },
        cancelAll: {
            let manager = AlarmManager.shared
            let alarms = try manager.alarms
            var cancellationError: (any Error)?
            for alarm in alarms {
                do {
                    try manager.cancel(id: alarm.id)
                } catch {
                    if cancellationError == nil { cancellationError = error }
                }
            }
            if let cancellationError { throw cancellationError }
        }
    )

    static let testValue = Self(
        authorizationStatus: unimplemented("AlarmScheduler.authorizationStatus", placeholder: .unknown),
        requestAuthorization: unimplemented("AlarmScheduler.requestAuthorization", placeholder: .denied),
        schedule: unimplemented("AlarmScheduler.schedule"),
        cancel: unimplemented("AlarmScheduler.cancel"),
        cancelAll: unimplemented("AlarmScheduler.cancelAll")
    )
}

private nonisolated func configuration(for alarm: Alarm) -> AlarmManager.AlarmConfiguration<LoopAlarmMetadata> {
    let parts = Calendar.current.dateComponents([.hour, .minute], from: alarm.time)
    let weekdays: [Locale.Weekday] = AlarmWeekday.allCases
        .filter { alarm.repeatDays.contains($0) }
        .map(localeWeekday)

    let schedule = AlarmKit.Alarm.Schedule.relative(
        AlarmKit.Alarm.Schedule.Relative(
            time: AlarmKit.Alarm.Schedule.Relative.Time(hour: parts.hour ?? 0, minute: parts.minute ?? 0),
            repeats: weekdays.isEmpty ? .never : .weekly(weekdays)
        )
    )

    let title = LocalizedStringResource(stringLiteral: alarm.label.isEmpty ? "Alarm" : alarm.label)
    let alert: AlarmPresentation.Alert
    let countdown: AlarmKit.Alarm.CountdownDuration?
    if alarm.snoozeEnabled {
        alert = AlarmPresentation.Alert(
            title: title,
            secondaryButton: AlarmButton(text: "Snooze", textColor: .white, systemImageName: "zzz"),
            secondaryButtonBehavior: .countdown
        )
        countdown = AlarmKit.Alarm.CountdownDuration(preAlert: nil, postAlert: 9 * 60)
    } else {
        alert = AlarmPresentation.Alert(title: title)
        countdown = nil
    }
    

    let sound: AlertConfiguration.AlertSound = alarm.sound == .default
        ? .default
        : .named("\(alarm.sound.rawValue).caf")

    return AlarmManager.AlarmConfiguration<LoopAlarmMetadata>(
        countdownDuration: countdown,
        schedule: schedule,
        attributes: AlarmAttributes(
            presentation: AlarmPresentation(alert: alert),
            metadata: LoopAlarmMetadata(),
            tintColor: Color("LoopSemantic-Accent-Default")
        ),
        sound: sound
    )
}

private nonisolated func localeWeekday(_ day: AlarmWeekday) -> Locale.Weekday {
    switch day {
    case .sunday: .sunday
    case .monday: .monday
    case .tuesday: .tuesday
    case .wednesday: .wednesday
    case .thursday: .thursday
    case .friday: .friday
    case .saturday: .saturday
    }
}

private nonisolated extension PermissionStatus {
    init(_ state: AlarmManager.AuthorizationState) {
        switch state {
        case .notDetermined: self = .unknown
        case .authorized: self = .authorized
        default: self = .denied
        }
    }
}
