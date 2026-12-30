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
    
    private func task(
        id: Int, isActive: Bool = true, kind: ServerTask.Kind = .timer, target: Int = 1
    ) -> ServerTask {
        ServerTask(
            id: id, slug: "task-\(id)", name: "Task \(id)", summary: "", description: "",
            assetKey: "", verificationType: kind.rawValue, defaultTarget: target, targetUnit: "seconds",
            isActive: isActive, sortOrder: id, createdAt: Date(timeIntervalSince1970: 0)
        )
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

        await store.send(.lock(AppSelection(encodedSelection: Data()), .fortyFive, startedAt: now)) {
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

    @Test func theTaskComesFromThePoolAndStaysTheSame() async throws {
        var state = MorningLockFeature.State()
        state.$endsAt = Shared<Date?>(value: nil)
        state.$tasks = Shared(
            value: MorningTasks(pool: [task(id: 1, isActive: false), task(id: 2), task(id: 3)])
        )
        let store = TestStore(initialState: state) {
            MorningLockFeature()
        } withDependencies: {
            $0.date.now = Date(timeIntervalSince1970: 0)
            $0[AppBlockingClient.self].lock = { _ in }
        }
        store.exhaustivity = .off
        let selection = AppSelection(encodedSelection: Data())
        let start = Date(timeIntervalSince1970: 0)

        await store.send(.lock(selection, .thirty, startedAt: start))
        let picked = try #require(store.state.tasks.today)
        #expect([2, 3].contains(picked.id))

        for _ in 1 ... 10 { await store.send(.lock(selection, .thirty, startedAt: start)) }
        #expect(store.state.tasks.today == picked)
    }

    @Test func finishingTheTimerUnlocksTheApps() async {
        let clock = TestClock()
        let stretch = task(id: 1)
        var state = lockedState()
        state.$tasks = Shared(value: MorningTasks(pool: [stretch], today: stretch))
        let now = Date(timeIntervalSince1970: 0)
        let store = TestStore(initialState: state) {
            MorningLockFeature()
        } withDependencies: {
            $0.date.now = now
            $0.continuousClock = clock
            $0[AppBlockingClient.self].unlock = {}
        }

        // The unlock changes shared values before the earlier steps are checked.
        store.exhaustivity = .off

        await store.send(.startTaskTapped)
        #expect(store.state.activeTask?.task == stretch)
        await store.send(.activeTask(.start))
        await clock.advance(by: .seconds(1))
        await store.receive(.unlocked)
        #expect(store.state.endsAt == nil)
        #expect(store.state.isPresented)
        #expect(store.state.unlockedAt == now)
        #expect(!store.state.showsSummary)

        await clock.advance(by: .seconds(2))
        await store.receive(.unlockedShown)
        #expect(store.state.showsSummary)

        await store.send(.summaryClosed)
        #expect(!store.state.isPresented)
    }

    @Test func leavingTheAppPausesTheTimer() async {
        let clock = TestClock()
        var stretch = MorningTaskFeature.State(task: task(id: 1, target: 10))
        stretch.progress = 4
        let store = TestStore(initialState: stretch) {
            MorningTaskFeature()
        } withDependencies: {
            $0.continuousClock = clock
        }

        let timer = await store.send(.start)
        await timer.cancel()
        await clock.advance(by: .seconds(60))
        #expect(store.state.progress == 4)
    }

    @Test func onlyRightAnswersCount() async throws {
        let store = TestStore(
            initialState: MorningTaskFeature.State(task: task(id: 1, kind: .puzzles, target: 2))
        ) {
            MorningTaskFeature()
        }
        store.exhaustivity = .off

        await store.send(.start)
        var puzzle = try #require(store.state.puzzle)
        await store.send(.answerTapped(puzzle.solution + 1))
        #expect(store.state.progress == 0)

        for _ in 1 ... 2 {
            puzzle = try #require(store.state.puzzle)
            await store.send(.answerTapped(puzzle.solution))
        }
        #expect(store.state.progress == 2)
        await store.receive(.finished)
    }

    @Test func aPuzzleHasFourDifferentAnswersWithTheRightOne() {
        for _ in 1 ... 100 {
            let puzzle = Puzzle.random()
            #expect(Set(puzzle.answers).count == 4)
            #expect(puzzle.answers.contains(puzzle.solution))
        }
    }

    @Test func theLockEndsByItself() async {
        let clock = TestClock()
        let store = TestStore(initialState: lockedState()) {
            MorningLockFeature()
        } withDependencies: {
            $0.date.now = Date(timeIntervalSince1970: 1790)
            $0.continuousClock = clock
            $0[AppBlockingClient.self].unlock = {}
        }
        store.exhaustivity = .off

        await store.send(.lockShown)
        await clock.advance(by: .seconds(9))
        #expect(store.state.endsAt != nil)
        await clock.advance(by: .seconds(1))
        await store.receive(.unlocked)
        #expect(!store.state.isPresented)
    }

    @Test func anAlarmStoppedLongAgoDoesNotLock() async {
        var state = MorningLockFeature.State()
        state.$endsAt = Shared<Date?>(value: nil)
        let store = TestStore(initialState: state) {
            MorningLockFeature()
        } withDependencies: {
            $0.date.now = Date(timeIntervalSince1970: 1800)
        }

        await store.send(.lock(
            AppSelection(encodedSelection: Data()), .thirty,
            startedAt: Date(timeIntervalSince1970: 0)
        ))
    }
}
