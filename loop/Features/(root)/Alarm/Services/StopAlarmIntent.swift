import AppIntents
import ComposableArchitecture
import Foundation

/// Runs when the user stops a ringing alarm, also while Loop is closed. It notes the time and opens
/// Loop, which then starts the morning lock.
nonisolated struct StopAlarmIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop Alarm"
    static let openAppWhenRun = true
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        @Shared(.alarmStoppedAt) var alarmStoppedAt
        $alarmStoppedAt.withLock { $0 = .now }
        return .result()
    }
}

nonisolated extension SharedKey where Self == AppStorageKey<Date?> {
    /// When an alarm was stopped, until its lock has started.
    static var alarmStoppedAt: Self { .appStorage("alarm-stopped-at") }
}
