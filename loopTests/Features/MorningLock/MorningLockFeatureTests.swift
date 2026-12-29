//
//  MorningLockFeatureTests.swift
//  loop
//
//  Created by Aleksander Ivanov on 29/12/2026.
//
import ComposableArchitecture
import Foundation
import Testing

@testable import loop

@MainActor
struct MorningLockFeatureTests {
    private func lockedState() -> MorningLockFeature.State {
        let state = MorningLockFeature.State()
        state.$endsAt = Shared<Date?>(value: Date(timeIntervalSince1970: 1800))
        return state
    }

    @Test func theLockLastsForTheChosenTime() async {
        let now = Date(timeIntervalSince1970: 0)
        var state = MorningLockFeature.State()
        state.$endsAt = Shared<Date?>(value: nil)
        state.$startedAt = Shared<Date?>(value: nil)
        state.$appCount = Shared(value: 0)
        let store = TestStore(initialState: state) {
            MorningLockFeature()
        } withDependencies: {
            $0.date.now = now
            $0[AppBlockingClient.self].lock = { _ in }
        }

        await store.send(.lock(AppSelection(encodedSelection: Data()), .fortyFive)) {
            $0.$startedAt.withLock { $0 = now }
            $0.$endsAt.withLock { $0 = now.addingTimeInterval(45 * 60) }
        }
    }

    @Test func tappingEmergencyUnlockTwiceUnlocksOnce() async {
        let clock = TestClock()
        let unlocks = LockIsolated(0)
        let store = TestStore(initialState: lockedState()) {
            MorningLockFeature()
        } withDependencies: {
            $0[AppBlockingClient.self].unlock = {
                try await clock.sleep(for: .seconds(1))
                unlocks.withValue { $0 += 1 }
            }
        }

        await store.send(.emergencyUnlockTapped) { $0.isUnlocking = true }
        await store.send(.emergencyUnlockTapped)
        await clock.advance(by: .seconds(1))
        await store.receive(.unlocked) {
            $0.isUnlocking = false
            $0.$endsAt.withLock { $0 = nil }
        }
        #expect(unlocks.value == 1)
    }

    @Test func aFailedUnlockStaysLockedAndCanBeRetried() async {
        let store = TestStore(initialState: lockedState()) {
            MorningLockFeature()
        } withDependencies: {
            $0[AppBlockingClient.self].unlock = { throw URLError(.unknown) }
        }

        await store.send(.emergencyUnlockTapped) { $0.isUnlocking = true }
        await store.receive(.unlockFailed) {
            $0.isUnlocking = false
            $0.errorMessage = "Could not unlock your apps. Please try again."
        }
        #expect(store.state.endsAt != nil)
    }
}
