//
//  AlarmsFeature.swift
//  loop
//
//  Created by Aleksander Ivanov on 09/12/2026.
//

import ComposableArchitecture
import Testing
@testable import loop

@MainActor
struct AlarmsFeatureTests {
    @Test func appearingLoadsTheAlarms() async {
        let alarm = ServerAlarm(id: 1, hour: 7, minute: 30, isRepeating: true, repeatDays: [.monday], label: "Gym", sound: .birds, snoozeEnabled: true)
        let store = TestStore(initialState: AlarmsFeature.State()) {
            AlarmsFeature()
        } withDependencies: {
            $0[AlarmAPI.self].list = { [alarm] }
        }

        await store.send(.task) { $0.isLoading = true }
        await store.receive(.alarmsLoaded([alarm])) {
            $0.isLoading = false
            $0.hasLoaded = true
            $0.alarms = [alarm]
        }
    }

    @Test func aFailedLoadShowsAnErrorAndRetryLoadsAgain() async {
        let attempts = LockIsolated(0)
        let store = TestStore(initialState: AlarmsFeature.State()) {
            AlarmsFeature()
        } withDependencies: {
            $0[AlarmAPI.self].list = {
                attempts.withValue { $0 += 1 }
                if attempts.value == 1 { throw APIClient.Failure.httpStatus(500) }
                return []
            }
        }

        await store.send(.task) { $0.isLoading = true }
        await store.receive(.loadFailed(AlarmsFeature.loadFailedMessage)) {
            $0.isLoading = false
            $0.errorMessage = AlarmsFeature.loadFailedMessage
        }
        await store.send(.retryTapped) {
            $0.isLoading = true
            $0.errorMessage = nil
        }
        await store.receive(.alarmsLoaded([])) {
            $0.isLoading = false
            $0.hasLoaded = true
        }
    }

    @Test func anExpiredSessionSignsOut() async {
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0[AlarmAPI.self].list = { throw APIClient.Failure.unauthorized }
        }

        await store.send(.alarms(.task)) { $0.alarms.isLoading = true }
        await store.receive(.alarms(.delegate(.unauthorized)))
        await store.receive(.delegate(.unauthorized))
    }
}
