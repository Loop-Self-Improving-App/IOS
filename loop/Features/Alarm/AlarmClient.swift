import ActivityKit
import AlarmKit
import ComposableArchitecture
import SwiftUI

struct AlarmClient: Sendable, DependencyKey {
    var authorizationStatus: @Sendable () async -> PermissionStatus
    /// Shows the system prompt if needed; any failure counts as denied.
    var requestAuthorization: @Sendable () async -> PermissionStatus
    /// Schedules `alarm` on this device, cancelling `replacing` if it is still scheduled.
    /// Rings at the next hour:minute and repeats weekly on `repeatDays` when there are any.
    var schedule: @Sendable (_ alarm: Alarm, _ replacing: UUID?) async throws -> UUID

    static let liveValue = Self(
        authorizationStatus: { PermissionStatus(AlarmManager.shared.authorizationState) },
        requestAuthorization: {
            (try? await AlarmManager.shared.requestAuthorization()).map(PermissionStatus.init) ?? .denied
        },
        schedule: { alarm, previousID in
            let manager = AlarmManager.shared
            if let previousID, try manager.alarms.contains(where: { $0.id == previousID }) {
                try manager.cancel(id: previousID)
            }
            let id = UUID()
            _ = try await manager.schedule(id: id, configuration: configuration(for: alarm))
            return id
        }
    )
}

nonisolated struct LoopAlarmMetadata: AlarmMetadata {}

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

    // Snooze = a secondary button that starts a 9-minute countdown, then rings again.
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

    // Non-default sounds need radar.caf / birds.caf in the app bundle.
    let sound: AlertConfiguration.AlertSound = alarm.sound == .default
        ? .default
        : .named("\(alarm.sound.rawValue).caf")

    return AlarmManager.AlarmConfiguration<LoopAlarmMetadata>(
        countdownDuration: countdown,
        schedule: schedule,
        attributes: AlarmAttributes(
            presentation: AlarmPresentation(alert: alert),
            metadata: LoopAlarmMetadata(),
            tintColor: .orange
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
