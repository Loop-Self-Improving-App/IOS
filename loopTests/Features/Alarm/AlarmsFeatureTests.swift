//
//  AlarmsFeatureTests.swift
//  loop
//
//  Created by Aleksander Ivanov on 09/12/2026.
//

import ComposableArchitecture
import Foundation
@testable import loop
import Testing

@MainActor
struct AlarmsFeatureTests {
    private func state(_ saved: SavedAlarms) -> AlarmsFeature.State {
        var state = AlarmsFeature.State()
        state.$saved = Shared(value: saved)
        return state
    }

    @Test func aFailedRestoreShowsAnErrorAndCanBeRetried() async {
        let attempts = LockIsolated(0)
        let store = TestStore(initialState: state(SavedAlarms())) {
            AlarmsFeature()
        } withDependencies: {
            $0[AlarmScheduler.self].scheduledIDs = { [] }
            $0[AlarmAPI.self].list = {
                let attempt = attempts.withValue {
                    $0 += 1
                    return $0
                }
                if attempt == 1 { throw APIClient.Failure.httpStatus(500) }
                return []
            }
        }
        store.exhaustivity = .off

        await store.send(.sync)
        await store.receive(.syncFinished(succeeded: false))
        #expect(store.state.errorMessage == AlarmsFeature.loadFailedMessage)

        await store.send(.sync)
        await store.receive(.syncFinished(succeeded: true))
        #expect(store.state.errorMessage == nil)
        #expect(store.state.saved.isRestored)
    }

    @Test func aFailedBackupStaysQuietAndIsKeptForLater() async {
        let alarm = Alarm()
        let store = TestStore(
            initialState: state(SavedAlarms(alarms: [alarm], needsSync: true, isRestored: true))
        ) {
            AlarmsFeature()
        } withDependencies: {
            $0[AlarmScheduler.self].scheduledIDs = { [alarm.id] }
            $0[AlarmAPI.self].sync = { _ in throw URLError(.notConnectedToInternet) }
        }

        await store.send(.sync) { $0.isSyncing = true }
        await store.receive(.syncFinished(succeeded: false)) { $0.isSyncing = false }
        #expect(store.state.saved.needsSync)
    }

    @Test func aOneTimeAlarmThatRangIsShownAsOff() async {
        let rang = Alarm(label: "Rang")
        let waiting = Alarm(label: "Waiting")
        let repeating = Alarm(repeatDays: [.monday], label: "Repeating")
        let store = TestStore(
            initialState: state(SavedAlarms(alarms: [rang, waiting, repeating], isRestored: true))
        ) {
            AlarmsFeature()
        } withDependencies: {
            $0[AlarmScheduler.self].scheduledIDs = { [waiting.id] }
            $0[AlarmAPI.self].sync = { _ in }
        }
        store.exhaustivity = .off

        await store.send(.sync)
        await store.receive(.syncFinished(succeeded: true))
        #expect(store.state.saved.alarms.map(\.isEnabled) == [false, true, true])
    }

    @Test func anExpiredSessionSignsOut() async {
        var root = RootFeature.State()
        root.alarms = state(SavedAlarms())
        let store = TestStore(initialState: root) {
            RootFeature()
        } withDependencies: {
            $0[AlarmScheduler.self].scheduledIDs = { [] }
            $0[AlarmAPI.self].list = { throw APIClient.Failure.unauthorized }
        }
        store.exhaustivity = .off

        await store.send(.alarms(.sync))
        await store.receive(.alarms(.delegate(.unauthorized)))
        await store.receive(.delegate(.unauthorized))
    }

    @Test func switchingAnAlarmOffCancelsItWithoutTheServer() async {
        let alarm = Alarm()
        let cancelled = LockIsolated<UUID?>(nil)
        let store = TestStore(initialState: state(SavedAlarms(alarms: [alarm], isRestored: true))) {
            AlarmsFeature()
        } withDependencies: {
            $0[AlarmScheduler.self].cancel = { cancelled.setValue($0) }
        }
        store.exhaustivity = .off

        await store.send(.enabledToggled(id: alarm.id, isOn: false))
        await store.finish()
        #expect(store.state.saved.alarms.first?.isEnabled == false)
        #expect(store.state.saved.needsSync)
        #expect(cancelled.value == alarm.id)
    }

    @Test func aFailedDeletionBringsTheAlarmBack() async {
        let clock = TestClock()
        let alarm = Alarm()
        let store = TestStore(initialState: state(SavedAlarms(alarms: [alarm], isRestored: true))) {
            AlarmsFeature()
        } withDependencies: {
            $0[AlarmScheduler.self].cancel = { _ in
                try await clock.sleep(for: .seconds(1))
                throw URLError(.unknown)
            }
        }
        store.exhaustivity = .off

        await store.send(.deleteSwiped(id: alarm.id))
        #expect(store.state.saved.alarms.isEmpty)
        await clock.advance(by: .seconds(1))
        await store.receive(.changeFailed(alarm))
        #expect(store.state.saved.alarms == [alarm])
        #expect(store.state.errorMessage != nil)
    }
}
