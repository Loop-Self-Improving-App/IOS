import ComposableArchitecture
import Foundation

/// The alarms on this phone. The server only keeps a backup of them.
nonisolated struct SavedAlarms: Equatable, Codable, Sendable {
    var alarms: [Alarm] = []
    /// True after a change, until the backup has it.
    var needsSync = false
    /// True once the backup was loaded after signing in.
    var isRestored = false
    /// The user these alarms belong to.
    var userID: Int?

    mutating func save(_ alarm: Alarm) {
        if let index = alarms.firstIndex(where: { $0.id == alarm.id }) {
            alarms[index] = alarm
        } else {
            alarms.append(alarm)
        }
        needsSync = true
    }
}

nonisolated extension SharedKey where Self == FileStorageKey<SavedAlarms>.Default {
    static var savedAlarms: Self {
        Self[
            .fileStorage(URL.documentsDirectory.appending(path: "alarms.json")),
            default: SavedAlarms()
        ]
    }
}

extension Shared where Value == SavedAlarms {
    /// Shows one-time alarms that already rang as off.
    func turnOffFinishedAlarms() async throws {
        @Dependency(AlarmScheduler.self) var alarmScheduler

        let scheduledIDs = try await alarmScheduler.scheduledIDs()
        withLock { saved in
            for var alarm in saved.alarms
                where alarm.isEnabled && !alarm.isRepeating && !scheduledIDs.contains(alarm.id)
            {
                alarm.isEnabled = false
                saved.save(alarm)
            }
        }
    }

    /// Uploads the alarms if they changed. The first sync after signing in loads the
    /// backup first, so an empty phone never overwrites it.
    func sync() async throws {
        @Dependency(AlarmAPI.self) var alarmAPI
        @Dependency(AlarmScheduler.self) var alarmScheduler

        if !wrappedValue.isRestored {
            let backup = try await alarmAPI.list()
            let restored = withLock { saved in
                let localIDs = Set(saved.alarms.map(\.id))
                let missing = backup.filter { !localIDs.contains($0.id) }
                saved.alarms += missing
                saved.isRestored = true
                return missing
            }
            for alarm in restored where alarm.isEnabled {
                do {
                    try await alarmScheduler.schedule(alarm)
                } catch {
                    // Show it as off rather than pretend that it will ring.
                    withLock { saved in
                        guard let index = saved.alarms.firstIndex(where: { $0.id == alarm.id })
                        else { return }
                        saved.alarms[index].isEnabled = false
                    }
                }
            }
        }

        let current = wrappedValue
        guard current.needsSync else { return }
        try await alarmAPI.sync(current.alarms)
        // A change made during the upload still has to be sent.

        withLock { saved in
            if saved.alarms == current.alarms { saved.needsSync = false }
        }
    }
}
