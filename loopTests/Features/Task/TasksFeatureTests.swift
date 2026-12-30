import ComposableArchitecture
import Foundation
@testable import loop
import Testing

@MainActor
struct TasksFeatureTests {
    @Test func appearingLoadsCatalogueAndPoolTogetherAndReusesThem() async {
        let first = task(id: 1, order: 1)
        let second = task(id: 2, order: 2)
        let hidden = task(id: 3, order: 0, isActive: false)
        let response = [second, hidden, first]
        let calls = LockIsolated(0)
        let store = TestStore(initialState: TasksFeature.State()) {
            TasksFeature()
        } withDependencies: {
            $0[TasksAPI.self].list = {
                calls.withValue { $0 += 1 }
                return response
            }
            $0[TasksAPI.self].getPool = { [second] }
        }
        await store.send(.task) { $0.isLoading = true }
        await store.receive(.tasksLoaded(response, pool: [second])) {
            $0.isLoading = false
            $0.hasLoaded = true
            $0.tasks = [first, second]
            $0.pool = [second]
        }
        #expect(store.state.selectedTaskIDs == [second.id])
        await store.send(.task)
        #expect(calls.value == 1)
    }

    @Test func failedPoolLoadingDoesNotInventDeselections() async {
        let original = task(id: 1, order: 1)
        let added = task(id: 2, order: 2)
        let calls = LockIsolated(0)
        let store = TestStore(
            initialState: TasksFeature.State(tasks: [original], pool: [original], hasLoaded: true)
        ) {
            TasksFeature()
        } withDependencies: {
            $0[TasksAPI.self].list = { [original, added] }
            $0[TasksAPI.self].getPool = {
                let attempt = calls.withValue {
                    $0 += 1
                    return $0
                }
                if attempt == 1 { throw URLError(.notConnectedToInternet) }
                return [original]
            }
        }
        await store.send(.refreshPulled) { $0.isLoading = true }
        await store.receive(.loadFailed(TasksFeature.loadFailedMessage)) {
            $0.isLoading = false
            $0.errorMessage = TasksFeature.loadFailedMessage
        }
        #expect(store.state.pool == [original])
        #expect(store.state.tasks == [original])
        await store.send(.retryTapped) {
            $0.isLoading = true
            $0.errorMessage = nil
        }
        await store.receive(.tasksLoaded([original, added], pool: [original])) {
            $0.isLoading = false
            $0.tasks = [original, added]
        }
    }

    @Test func removingFromTheSheetSendsRemainingIDsAndDismissesAfterSuccess() async {
        let first = task(id: 1, order: 1)
        let second = task(id: 2, order: 2)
        let requests = LockIsolated<[UpdateTaskPoolRequest]>([])
        let clock = TestClock()
        let store = TestStore(
            initialState: TasksFeature.State(
                tasks: [first, second], pool: [first, second], hasLoaded: true
            )
        ) {
            TasksFeature()
        } withDependencies: {
            $0[TasksAPI.self].updatePool = { request in
                requests.withValue { $0.append(request) }
                try await clock.sleep(for: .seconds(1))
                return [second]
            }
        }
        await store.send(.taskPresented(first)) { $0.presentedTask = first }
        await store.send(.togglePoolMembership(first.id)) { $0.isSavingPool = true }
        await store
            .send(.togglePoolMembership(second.id)) // A second mutation waits for the current one.
        #expect(store.state.selectedTaskIDs == [1, 2])
        await clock.advance(by: .seconds(1))
        await store.receive(.poolUpdated([second])) {
            $0.pool = [second]
            $0.isSavingPool = false
            $0.presentedTask = nil
        }
        #expect(requests.value == [UpdateTaskPoolRequest(taskIds: [2])])
    }

    @Test func addingAnUnselectedTaskPreservesExistingSelections() async {
        let first = task(id: 1, order: 1)
        let second = task(id: 2, order: 2)
        let store = TestStore(
            initialState: TasksFeature.State(tasks: [first, second], pool: [first], hasLoaded: true)
        ) {
            TasksFeature()
        } withDependencies: {
            $0[TasksAPI.self].updatePool = { request in
                #expect(request.taskIds == [1, 2])
                return [first, second]
            }
        }
        await store.send(.togglePoolMembership(2)) { $0.isSavingPool = true }
        await store.receive(.poolUpdated([first, second])) {
            $0.pool = [first, second]
            $0.isSavingPool = false
        }
    }

    @Test func failedSavesKeepThePoolAndSheetForRetry() async {
        let first = task(id: 1, order: 1)
        let second = task(id: 2, order: 2)
        let store = TestStore(
            initialState: TasksFeature.State(
                tasks: [first, second], pool: [first, second], presentedTask: first,
                hasLoaded: true
            )
        ) {
            TasksFeature()
        } withDependencies: {
            $0[TasksAPI.self].updatePool = { _ in throw URLError(.notConnectedToInternet) }
        }
        await store.send(.togglePoolMembership(1)) { $0.isSavingPool = true }
        await store.receive(.poolUpdateFailed) {
            $0.isSavingPool = false
            $0.poolErrorMessage = TasksFeature.poolUpdateFailedMessage
        }
        #expect(store.state.pool == [first, second])
        #expect(store.state.presentedTask == first)
    }

    @Test func theLastTaskCannotBeRemovedAndInactiveSelectionsRemainVisible() async {
        let inactive = task(id: 1, order: 1, isActive: false)
        let store = TestStore(initialState: TasksFeature.State()) {
            TasksFeature()
        } withDependencies: {
            $0[TasksAPI.self].list = { [inactive] }
            $0[TasksAPI.self].getPool = { [inactive] }
        }
        await store.send(.task) { $0.isLoading = true }
        await store.receive(.tasksLoaded([inactive], pool: [inactive])) {
            $0.isLoading = false
            $0.hasLoaded = true
            $0.tasks = [inactive]
            $0.pool = [inactive]
        }
        await store.send(.togglePoolMembership(1)) {
            $0.poolErrorMessage = "Keep at least one task selected."
        }
    }

    @Test func expiredSessionIsForwardedToTheApp() async {
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0[TasksAPI.self].list = { throw APIClient.Failure.unauthorized }
            $0[TasksAPI.self].getPool = { [] }
        }
        await store.send(.tasks(.task)) { $0.tasks.isLoading = true }
        await store.receive(.tasks(.delegate(.unauthorized))) { $0.tasks.isLoading = false }
        await store.receive(.delegate(.unauthorized))
    }

    @Test func expiredSessionDuringSavingIsForwardedToTheApp() async {
        let first = task(id: 1, order: 1)
        let second = task(id: 2, order: 2)
        var state = RootFeature.State()
        state.tasks = TasksFeature.State(
            tasks: [first, second], pool: [first, second], hasLoaded: true
        )
        let store = TestStore(initialState: state) {
            RootFeature()
        } withDependencies: {
            $0[TasksAPI.self].updatePool = { _ in throw APIClient.Failure.unauthorized }
        }
        await store.send(.tasks(.togglePoolMembership(1))) { $0.tasks.isSavingPool = true }
        await store.receive(.tasks(.delegate(.unauthorized))) { $0.tasks.isSavingPool = false }
        await store.receive(.delegate(.unauthorized))
        #expect(store.state.tasks.pool == [first, second])
    }

    private func task(id: Int, order: Int, isActive: Bool = true) -> ServerTask {
        ServerTask(
            id: id, slug: "task-\(id)", name: "Task \(id)", summary: "Walk 20 steps",
            description: "Walk 20 steps with your phone. Reach the step goal to unlock your apps.",
            assetKey: "TaskGetUp.png", verificationType: "step_count", defaultTarget: 20,
            targetUnit: "steps", isActive: isActive, sortOrder: order,
            createdAt: Date(timeIntervalSince1970: 0)
        )
    }
}
