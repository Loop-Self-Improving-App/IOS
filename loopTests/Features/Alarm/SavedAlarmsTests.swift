import ComposableArchitecture
import Foundation
@testable import loop
import Testing

@MainActor
struct SavedAlarmsTests {
    @Test func theFirstSyncRestoresTheBackupBeforeUploading() async throws {
        let backedUp = Alarm(hour: 6, label: "Backup")
        let off = Alarm(hour: 8, isEnabled: false)
        let local = Alarm(hour: 9, label: "New")
        let saved = Shared(value: SavedAlarms(alarms: [local], needsSync: true))
        let scheduled = LockIsolated<[Alarm]>([])
        let uploaded = LockIsolated<[Alarm]>([])

        try await withDependencies {
            $0[AlarmAPI.self].list = { [backedUp, off] }
            $0[AlarmAPI.self].sync = { uploaded.setValue($0) }
            $0[AlarmScheduler.self].schedule = { alarm in scheduled.withValue { $0.append(alarm) } }
        } operation: {
            try await saved.sync()
        }

        #expect(uploaded.value == [local, backedUp, off])
        #expect(scheduled.value == [backedUp], "alarms that are off stay silent")
        #expect(saved.wrappedValue == SavedAlarms(alarms: [local, backedUp, off], isRestored: true))
    }

    @Test func aFailedRestoreNeverOverwritesTheBackup() async {
        let saved = Shared(value: SavedAlarms(alarms: [Alarm()], needsSync: true))

        await #expect(throws: APIClient.Failure.httpStatus(500)) {
            try await withDependencies {
                $0[AlarmAPI.self].list = { throw APIClient.Failure.httpStatus(500) }
                $0[AlarmAPI.self]
                    .sync = { _ in
                        Issue.record("Nothing may be uploaded before the backup is loaded")
                    }
            } operation: {
                try await saved.sync()
            }
        }
        #expect(saved.wrappedValue.needsSync)
        #expect(!saved.wrappedValue.isRestored)
    }

    @Test func unchangedAlarmsAreNotSent() async throws {
        let saved = Shared(value: SavedAlarms(alarms: [Alarm()], isRestored: true))
        // The unimplemented API records an issue when it is called.
        try await saved.sync()
    }

    @Test func aChangeDuringTheUploadIsSentNextTime() async throws {
        let saved = Shared(value: SavedAlarms(alarms: [Alarm()], needsSync: true, isRestored: true))

        try await withDependencies {
            $0[AlarmAPI.self].sync = { _ in saved.withLock { $0.save(Alarm()) } }
        } operation: {
            try await saved.sync()
        }
        #expect(saved.wrappedValue.needsSync)
    }

    @Test func anAlarmThePhoneCannotScheduleIsShownAsOff() async throws {
        let saved = Shared(value: SavedAlarms())

        try await withDependencies {
            $0[AlarmAPI.self].list = { [Alarm()] }
            $0[AlarmScheduler.self].schedule = { _ in throw URLError(.unknown) }
        } operation: {
            try await saved.sync()
        }
        #expect(saved.wrappedValue.alarms.first?.isEnabled == false)
    }
}
