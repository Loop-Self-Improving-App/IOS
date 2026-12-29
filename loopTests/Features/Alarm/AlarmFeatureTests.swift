import ComposableArchitecture
import Foundation
@testable import loop
import Testing

@MainActor
struct AlarmFeatureTests {
    private let initialTime = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func appearingStartsTheClockAtTheCurrentTimeOnce() async {
        let store = TestStore(initialState: AlarmFeature.State()) {
            AlarmFeature()
        } withDependencies: {
            $0.date.now = initialTime
        }

        await store.send(.appeared) {
            $0.alarm.time = initialTime
            $0.hasInitializedTime = true
        }
        await store.send(.appeared)
    }

    @Test func savingSchedulesOnTheDeviceAndKeepsTheAlarmOnThePhone() async {
        var state = AlarmFeature.State(hasInitializedTime: true, authorizationStatus: .authorized)
        state.alarm.time = initialTime
        state.alarm.repeatDays = [.monday, .friday]
        let alarm = state.alarm
        let scheduled = LockIsolated<[Alarm]>([])
        let store = TestStore(initialState: state) {
            AlarmFeature()
        } withDependencies: {
            $0[AlarmScheduler.self].schedule = { alarm in scheduled.withValue { $0.append(alarm) } }
        }

        #expect(store.state.isNew)
        await store.send(.saveTapped) { $0.isSaving = true }
        await store.receive(.saveSucceeded) {
            $0.isSaving = false
            $0.$saved.withLock { $0.save(alarm) }
        }
        await store.receive(.delegate(.saved))
        #expect(scheduled.value == [alarm])
        #expect(store.state.saved.needsSync)
        #expect(!store.state.isNew)
    }

    @Test func savingAgainReplacesTheAlarmInsteadOfAddingASecondOne() async {
        var state = AlarmFeature.State(hasInitializedTime: true, authorizationStatus: .authorized)
        state.$saved = Shared(value: SavedAlarms(alarms: [state.alarm]))
        state.alarm.label = "Changed"
        let alarm = state.alarm
        let store = TestStore(initialState: state) {
            AlarmFeature()
        } withDependencies: {
            $0[AlarmScheduler.self].schedule = { _ in }
        }
        store.exhaustivity = .off

        await store.send(.saveTapped)
        await store.receive(.delegate(.saved))
        #expect(store.state.saved.alarms == [alarm])
    }

    @Test func aSchedulingErrorKeepsTheAlarmUnsaved() async {
        let clock = TestClock()
        let store = TestStore(
            initialState: AlarmFeature.State(
                hasInitializedTime: true,
                authorizationStatus: .authorized
            )
        ) {
            AlarmFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0[AlarmScheduler.self].schedule = { _ in throw URLError(.unknown) }
        }

        await store.send(.saveTapped) { $0.isSaving = true }
        await store.receive(\.saveFailed) {
            $0.isSaving = false
            $0.errorMessage = URLError(.unknown).localizedDescription
        }
        #expect(store.state.saved.alarms.isEmpty)
        await clock.advance(by: .seconds(3))
        await store.receive(.errorDismissed) { $0.errorMessage = nil }
    }

    @Test func aFailedEditPutsTheOldAlarmBack() async {
        let old = Alarm(label: "Old")
        var state = AlarmFeature.State(
            alarm: old, hasInitializedTime: true, authorizationStatus: .authorized
        )
        state.$saved = Shared(value: SavedAlarms(alarms: [old]))
        state.alarm.label = "New"
        let scheduled = LockIsolated<Alarm?>(nil)
        let store = TestStore(initialState: state) {
            AlarmFeature()
        } withDependencies: {
            $0.continuousClock = ImmediateClock()
            $0[AlarmScheduler.self].schedule = { alarm in
                if alarm.label == "New" { throw URLError(.unknown) }
                scheduled.setValue(alarm)
            }
        }
        store.exhaustivity = .off

        await store.send(.saveTapped)
        await store.receive(\.saveFailed)
        await store.finish()
        #expect(scheduled.value == old)
        #expect(store.state.saved.alarms == [old])
    }

    @Test func savingWithoutPermissionAsksFirstThenSchedules() async {
        let clock = TestClock()
        let state = AlarmFeature.State(hasInitializedTime: true)
        let alarm = state.alarm
        let store = TestStore(initialState: state) {
            AlarmFeature()
        } withDependencies: {
            $0[AlarmScheduler.self].requestAuthorization = {
                try? await clock.sleep(for: .seconds(1))
                return .authorized
            }
            $0[AlarmScheduler.self].schedule = { _ in }
        }
        // The shared alarms can already change before an earlier step is checked.
        store.exhaustivity = .off

        await store.send(.saveTapped) { $0.authorizationStatus = .requesting }
        // A scene refresh while the system prompt is up must not clobber the request.
        await store.send(.authorizationChecked(.unknown))
        await clock.advance(by: .seconds(1))
        await store.receive(.authorizationResponse(.authorized)) {
            $0.authorizationStatus = .authorized
            $0.isSaving = true
        }
        await store.receive(.saveSucceeded) {
            $0.isSaving = false
            $0.$saved.withLock { $0.save(alarm) }
        }
        await store.receive(.delegate(.saved))
    }

    @Test func savingASwitchedOffAlarmKeepsItButCancelsItOnTheDevice() async {
        var state = AlarmFeature.State(hasInitializedTime: true, authorizationStatus: .authorized)
        state.alarm.isEnabled = false
        let alarm = state.alarm
        let cancelled = LockIsolated<UUID?>(nil)
        let store = TestStore(initialState: state) {
            AlarmFeature()
        } withDependencies: {
            $0[AlarmScheduler.self].cancel = { cancelled.setValue($0) }
        }

        await store.send(.saveTapped) { $0.isSaving = true }
        await store.receive(.saveSucceeded) {
            $0.isSaving = false
            $0.$saved.withLock { $0.save(alarm) }
        }
        await store.receive(.delegate(.saved))
        #expect(cancelled.value == alarm.id)
    }

    @Test func skippingWhileAccessIsOffMovesOnWithoutSaving() async {
        let store = TestStore(initialState: AlarmFeature.State(authorizationStatus: .denied)) {
            AlarmFeature()
        }

        await store.send(.permissionSkipped)
        await store.receive(.delegate(.skipped))
        #expect(store.state.saved.alarms.isEmpty)
    }

    @Test(arguments: [false, true])
    func deniedPermissionExplainsHowToFixIt(alreadyDenied: Bool) async {
        let clock = TestClock()
        let store = TestStore(
            initialState: AlarmFeature
                .State(authorizationStatus: alreadyDenied ? .denied : .unknown)
        ) {
            AlarmFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0[AlarmScheduler.self].requestAuthorization = { .denied }
        }

        if alreadyDenied {
            await store.send(.saveTapped) { $0.errorMessage = AlarmFeature.deniedMessage }
        } else {
            await store.send(.saveTapped) { $0.authorizationStatus = .requesting }
            await store.receive(.authorizationResponse(.denied)) {
                $0.authorizationStatus = .denied
                $0.errorMessage = AlarmFeature.deniedMessage
            }
        }
        await clock.advance(by: .seconds(3))
        await store.receive(.errorDismissed) { $0.errorMessage = nil }
    }
}
