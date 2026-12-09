import ComposableArchitecture
import Foundation
import Testing
@testable import loop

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

    private static func serverAlarm(id: Int) -> ServerAlarm {
        ServerAlarm(
            id: id, hour: 7, minute: 30, isRepeating: false, repeatDays: [],
            label: "", sound: .default, snoozeEnabled: true
        )
    }

    @Test func firstSaveCreatesOnTheServerThenSchedulesOnTheDevice() async {
        let previousID = UUID()
        let newID = UUID()
        var state = AlarmFeature.State(hasInitializedTime: true, authorizationStatus: .authorized)
        state.alarm.time = initialTime
        state.alarm.repeatDays = [.monday, .friday]
        state.alarm.scheduledID = previousID
        let created = LockIsolated<AlarmPayload?>(nil)
        let scheduled = LockIsolated<(Alarm, UUID?)?>(nil)
        let store = TestStore(initialState: state) {
            AlarmFeature()
        } withDependencies: {
            $0.calendar = Calendar(identifier: .gregorian)
            $0[AlarmAPI.self].create = { payload in
                created.setValue(payload)
                return await Self.serverAlarm(id: 7)
            }
            $0[AlarmScheduler.self].schedule = { alarm, replacing in
                scheduled.setValue((alarm, replacing))
                return newID
            }
        }

        await store.send(.saveTapped) { $0.isSaving = true }
        await store.receive(.synced(serverID: 7)) { $0.alarm.serverID = 7 }
        await store.receive(.saveSucceeded(newID)) {
            $0.isSaving = false
            $0.alarm.scheduledID = newID
        }
        await store.receive(.delegate(.saved))
        #expect(created.value?.repeatDays == [.monday, .friday])
        #expect(created.value?.isRepeating == true)
        #expect(scheduled.value?.0.repeatDays == [.monday, .friday])
        #expect(scheduled.value?.1 == previousID)
    }

    @Test func savingAgainReplacesTheServerAlarmInsteadOfCreatingASecondOne() async {
        let newID = UUID()
        var state = AlarmFeature.State(hasInitializedTime: true, authorizationStatus: .authorized)
        state.alarm.serverID = 7
        state.alarm.scheduledID = UUID()
        let updatedID = LockIsolated<Int?>(nil)
        let store = TestStore(initialState: state) {
            AlarmFeature()
        } withDependencies: {
            $0.calendar = Calendar(identifier: .gregorian)
            $0[AlarmAPI.self].update = { id, _ in
                updatedID.setValue(id)
                return await Self.serverAlarm(id: id)
            }
            $0[AlarmAPI.self].create = { _ in
                Issue.record("A saved alarm must be replaced, not created again")
                return await Self.serverAlarm(id: 99)
            }
            $0[AlarmScheduler.self].schedule = { _, _ in newID }
        }

        await store.send(.saveTapped) { $0.isSaving = true }
        await store.receive(.synced(serverID: 7))
        await store.receive(.saveSucceeded(newID)) {
            $0.isSaving = false
            $0.alarm.scheduledID = newID
        }
        await store.receive(.delegate(.saved))
        #expect(updatedID.value == 7)
    }

    @Test func anAlarmDeletedOnTheServerIsCreatedAgain() async {
        let newID = UUID()
        var state = AlarmFeature.State(hasInitializedTime: true, authorizationStatus: .authorized)
        state.alarm.serverID = 7
        let store = TestStore(initialState: state) {
            AlarmFeature()
        } withDependencies: {
            $0.calendar = Calendar(identifier: .gregorian)
            $0[AlarmAPI.self].update = { _, _ in throw APIClient.Failure.httpStatus(404) }
            $0[AlarmAPI.self].create = { _ in await Self.serverAlarm(id: 8) }
            $0[AlarmScheduler.self].schedule = { _, _ in newID }
        }

        await store.send(.saveTapped) { $0.isSaving = true }
        await store.receive(.synced(serverID: 8)) { $0.alarm.serverID = 8 }
        await store.receive(.saveSucceeded(newID)) {
            $0.isSaving = false
            $0.alarm.scheduledID = newID
        }
        await store.receive(.delegate(.saved))
    }

    @Test func aServerErrorDoesNotScheduleOnTheDevice() async {
        let clock = TestClock()
        let store = TestStore(initialState: AlarmFeature.State(hasInitializedTime: true, authorizationStatus: .authorized)) {
            AlarmFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.calendar = Calendar(identifier: .gregorian)
            $0[AlarmAPI.self].create = { _ in throw APIClient.Failure.httpStatus(422) }
            $0[AlarmScheduler.self].schedule = { _, _ in
                Issue.record("Nothing may be scheduled when the server rejects the alarm")
                return UUID()
            }
        }

        await store.send(.saveTapped) { $0.isSaving = true }
        await store.receive(\.saveFailed) {
            $0.isSaving = false
            $0.errorMessage = APIClient.Failure.httpStatus(422).localizedDescription
        }
        await clock.advance(by: .seconds(3))
        await store.receive(.errorDismissed) { $0.errorMessage = nil }
    }

    @Test func savingWithoutPermissionAsksFirstThenSchedules() async {
        let id = UUID()
        let clock = TestClock()
        var state = AlarmFeature.State(hasInitializedTime: true)
        state.alarm.time = initialTime.addingTimeInterval(60)
        let store = TestStore(initialState: state) {
            AlarmFeature()
        } withDependencies: {
            $0.calendar = Calendar(identifier: .gregorian)
            $0[AlarmScheduler.self].requestAuthorization = {
                try? await clock.sleep(for: .seconds(1))
                return .authorized
            }
            $0[AlarmAPI.self].create = { _ in await Self.serverAlarm(id: 3) }
            $0[AlarmScheduler.self].schedule = { _, _ in id }
        }

        await store.send(.saveTapped) { $0.authorizationStatus = .requesting }
        // A scene refresh while the system prompt is up must not clobber the request.
        await store.send(.authorizationChecked(.unknown))
        await clock.advance(by: .seconds(1))
        await store.receive(.authorizationResponse(.authorized)) {
            $0.authorizationStatus = .authorized
            $0.isSaving = true
        }
        await store.receive(.synced(serverID: 3)) { $0.alarm.serverID = 3 }
        await store.receive(.saveSucceeded(id)) {
            $0.isSaving = false
            $0.alarm.scheduledID = id
        }
        await store.receive(.delegate(.saved))
    }

    @Test func savingASwitchedOffAlarmKeepsItOnTheServerButCancelsItOnTheDevice() async {
        let scheduledID = UUID()
        var state = AlarmFeature.State(hasInitializedTime: true, authorizationStatus: .authorized)
        state.alarm.serverID = 7
        state.alarm.scheduledID = scheduledID
        state.alarm.isEnabled = false
        let sent = LockIsolated<AlarmPayload?>(nil)
        let cancelled = LockIsolated<UUID?>(nil)
        let store = TestStore(initialState: state) {
            AlarmFeature()
        } withDependencies: {
            $0.calendar = Calendar(identifier: .gregorian)
            $0[AlarmAPI.self].update = { id, payload in
                sent.setValue(payload)
                return await Self.serverAlarm(id: id)
            }
            $0[AlarmScheduler.self].cancel = { cancelled.setValue($0) }
        }

        await store.send(.saveTapped) { $0.isSaving = true }
        await store.receive(.synced(serverID: 7))
        await store.receive(.saveSucceeded(nil)) {
            $0.isSaving = false
            $0.alarm.scheduledID = nil
        }
        await store.receive(.delegate(.saved))
        #expect(sent.value?.isEnabled == false)
        #expect(cancelled.value == scheduledID)
    }

    @Test func skippingWhileAccessIsOffMovesOnWithoutSaving() async {
        let store = TestStore(initialState: AlarmFeature.State(authorizationStatus: .denied)) {
            AlarmFeature()
        }

        await store.send(.permissionSkipped)
        await store.receive(.delegate(.skipped))
        #expect(store.state.alarm.serverID == nil)
        #expect(store.state.alarm.scheduledID == nil)
    }

    @Test(arguments: [false, true])
    func deniedPermissionExplainsHowToFixIt(alreadyDenied: Bool) async {
        let clock = TestClock()
        let store = TestStore(initialState: AlarmFeature.State(authorizationStatus: alreadyDenied ? .denied : .unknown)) {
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
