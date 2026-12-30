import ComposableArchitecture
import Foundation
@testable import loop
import Testing

/// Uploading the draft to `PATCH /onboarding/{update|complete}` through a stubbed URL session.
@MainActor
struct OnboardingSyncTests {
    private let defaults: UserDefaults

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "loop.onboarding.sync-tests.\(UUID())"))
    }

    private func makeStore(
        _ state: OnboardingFeature.State,
        server: (session: URLSession, baseURL: URL),
        dependencies: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<OnboardingFeature> {
        TestStore(initialState: state) {
            OnboardingFeature()
        } withDependencies: {
            $0.defaultAppStorage = defaults
            $0.continuousClock = TestClock() // Auto-advance never fires on its own here.
            $0[APIClient.self] = .live(session: server.session, baseURL: server.baseURL)
            $0[OnboardingAPI.self] = .liveValue
            $0[UserAPI.self] = .liveValue
            $0[TasksAPI.self] = .liveValue
            $0[AuthTokenStore.self].load = { "test-token" }
            dependencies(&$0)
        }
    }

    @Test func reconnectUploadsTheLatestDraftWithTheKeychainToken() async throws {
        let requests = LockIsolated<[URLRequest]>([])
        let server = try OnboardingURLProtocol.fixture(onRequest: { request in
            requests.withValue { $0.append(request) }
        })
        let store = makeStore(OnboardingFeature.State(isConnected: false), server: server) {
            $0[AuthTokenStore.self].load = { "keychain-test-token" }
        }

        await store.send(.singleAnswerSelected("get-up-on-time")) {
            $0.answers["morning-goal"] = .single("get-up-on-time")
        }
        await store.send(.singleAnswerSelected("build-routine")) {
            $0.answers["morning-goal"] = .single("build-routine")
        }
        await store.send(.nextTapped) {
            $0.questionIndex = 1
            $0.pendingSync = .update
        }
        await store.send(.timeAnswerSelected(hour: 6, minute: 30)) {
            $0.answers["workday-wake-time"] = .time(hour: 6, minute: 30)
        }
        #expect(requests.value.isEmpty)

        await store.send(.connectivityChanged(true)) { $0.isConnected = true }
        await store.receive(.syncSucceeded(.update)) { $0.pendingSync = nil }

        let request = try #require(requests.value.first)
        #expect(requests.value.count == 1)
        #expect(request.httpMethod == "PATCH")
        #expect(request.url?.path == "/api/v1/onboarding/update")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer keychain-test-token")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")

        let body = try JSONDecoder().decode(
            OnboardingRequest.self, from: #require(request.httpBody)
        )

        #expect(
            body
                == OnboardingRequest(
                    answers: [
                        "morning-goal": .single("build-routine"),
                        "workday-wake-time": .time(hour: 6, minute: 30),
                    ],
                    currentStep: 1
                )
        )
        let json = try String(decoding: #require(request.httpBody), as: UTF8.self)
        #expect(json.contains(#""hour":6"#) && json.contains(#""minute":30"#))
        #expect(defaults.string(forKey: OnboardingFeature.pendingSyncKey) == nil)
    }

    @Test func serverFailureRetriesAutomaticallyWithoutBlockingNavigation() async throws {
        let clock = TestClock()
        let statuses = LockIsolated([500, 204])
        let server = try OnboardingURLProtocol.fixture(statusForRequest: { _ in
            statuses.withValue { $0.removeFirst() }
        })
        let store = makeStore(OnboardingFeature.State(), server: server) {
            $0.continuousClock = clock
        }

        await store.send(.nextTapped) {
            $0.questionIndex = 1
            $0.pendingSync = .update
        }
        await store.receive(.syncFailed)
        #expect(OnboardingFeature.State.restored(from: defaults).pendingSync == .update)

        await clock.advance(by: .seconds(30))
        await store.receive(.syncPending)
        await store.receive(.syncSucceeded(.update)) { $0.pendingSync = nil }
    }

    @Test func answersAndClockChangesWithinAStepAreNotUploaded() async throws {
        let requests = LockIsolated(0)
        let server = try OnboardingURLProtocol
            .fixture(onRequest: { _ in requests.withValue { $0 += 1 }
            })
        let store = makeStore(OnboardingFeature.State(questionIndex: 1), server: server)

        await store.send(.timeAnswerSelected(hour: 6, minute: 30)) {
            $0.answers["workday-wake-time"] = .time(hour: 6, minute: 30)
        }
        await store.send(.timeAnswerSelected(hour: 6, minute: 45)) {
            $0.answers["workday-wake-time"] = .time(hour: 6, minute: 45)
        }
        await store.send(.backTapped) {
            $0.questionIndex = 0
            $0.isNavigatingBack = true
        }
        #expect(requests.value == 0)
        #expect(defaults.data(forKey: OnboardingFeature.draftKey) != nil)
    }

    @Test func aNewerStepReplacesAnUploadInFlight() async throws {
        let clock = TestClock()
        let requests = LockIsolated<[URLRequest]>([])
        let server = try OnboardingURLProtocol.fixture(onRequest: { request in
            requests.withValue { $0.append(request) }
        })
        let store = makeStore(OnboardingFeature.State(), server: server) {
            $0[AuthTokenStore.self].load = {
                try await clock.sleep(for: .seconds(1))
                return "test-token"
            }
        }

        await store.send(.singleAnswerSelected("build-routine")) {
            $0.answers["morning-goal"] = .single("build-routine")
        }
        await store.send(.nextTapped) {
            $0.questionIndex = 1
            $0.pendingSync = .update
        }
        await store.send(.timeAnswerSelected(hour: 6, minute: 30)) {
            $0.answers["workday-wake-time"] = .time(hour: 6, minute: 30)
        }
        await store.send(.nextTapped) { $0.questionIndex = 2 }

        await clock.advance(by: .seconds(1))
        await store.receive(.syncSucceeded(.update)) { $0.pendingSync = nil }

        #expect(requests.value.count == 1)
        let body = try JSONDecoder().decode(
            OnboardingRequest.self, from: #require(requests.value.last?.httpBody)
        )
        #expect(
            body
                == OnboardingRequest(
                    answers: [
                        "morning-goal": .single("build-routine"),
                        "workday-wake-time": .time(hour: 6, minute: 30),
                    ],
                    currentStep: 2
                )
        )
    }

    @Test(arguments: [nil, ""] as [String?])
    func aMissingTokenKeepsTheDraftAndAsksToSignIn(token: String?) async throws {
        let requests = LockIsolated(0)
        let server = try OnboardingURLProtocol
            .fixture(onRequest: { _ in requests.withValue { $0 += 1 }
            })
        let store = makeStore(OnboardingFeature.State(), server: server) {
            $0[AuthTokenStore.self].load = { token }
        }

        await store.send(.nextTapped) {
            $0.questionIndex = 1
            $0.pendingSync = .update
        }
        await store.receive(.delegate(.unauthorized))
        #expect(requests.value == 0)
        #expect(defaults.data(forKey: OnboardingFeature.draftKey) != nil)
    }

    @Test func anExpiredLoginKeepsTheDraftAndAsksToSignIn() async throws {
        let store = try makeStore(
            OnboardingFeature.State(), server: OnboardingURLProtocol.fixture(status: 401)
        )

        await store.send(.nextTapped) {
            $0.questionIndex = 1
            $0.pendingSync = .update
        }
        await store.receive(.delegate(.unauthorized))
        #expect(store.state.pendingSync == .update)
        #expect(defaults.data(forKey: OnboardingFeature.draftKey) != nil)
    }

    @Test func aRejectedDraftIsNotRetried() async throws {
        let requests = LockIsolated(0)
        let server = try OnboardingURLProtocol.fixture(
            status: 409, onRequest: { _ in requests.withValue { $0 += 1 } }
        )
        let store = makeStore(OnboardingFeature.State(), server: server)

        await store.send(.nextTapped) {
            $0.questionIndex = 1
            $0.pendingSync = .update
        }
        await store.finish() // A scheduled retry would keep this waiting.
        #expect(requests.value == 1)
    }

    @Test func offlineCompletionSurvivesRelaunchAndSyncsInTheBackground() async throws {
        let requests = LockIsolated<[URLRequest]>([])
        let server = try OnboardingURLProtocol.fixture(onRequest: { request in
            requests.withValue { $0.append(request) }
        })
        let store = makeStore(
            OnboardingFeature.State(
                step: .summary, morningWindowMin: .fortyFive, selectedTaskIDs: ["get-up"],
                isConnected: false
            ), server: server
        )

        await store.send(.finishTapped) {
            $0.isCompleted = true
            $0.pendingSync = .complete
        }
        await store.receive(.delegate(.completed))
        #expect(defaults.data(forKey: OnboardingFeature.draftKey) != nil)

        let restored = OnboardingFeature.State.restored(from: defaults, isCompleted: false)
        #expect(restored.isCompleted)
        #expect(restored.pendingSync == .complete)

        let reopened = makeStore(restored, server: server)
        await reopened.send(.task)
        await reopened.receive(.poolSelectionSaved)
        await reopened.receive(.syncSucceeded(.complete)) { $0.pendingSync = nil }

        #expect(
            requests.value.map { $0.url?.path } == [
                "/api/v1/users/me", "/api/v1/tasks", "/api/v1/users/me/task-pool",
                "/api/v1/onboarding/complete",
            ]
        )
        let setting = try JSONDecoder().decode(
            UpdateUserRequest.self, from: #require(requests.value.first?.httpBody)
        )
        #expect(setting.morningWindowMin == 45)
        let poolRequest = try #require(requests.value.first { $0.httpMethod == "PUT" })
        let selection = try JSONDecoder().decode(
            UpdateTaskPoolRequest.self, from: #require(poolRequest.httpBody)
        )
        #expect(selection.taskIds == [1])
        #expect(defaults.data(forKey: OnboardingFeature.draftKey) == nil)
        #expect(defaults.string(forKey: OnboardingFeature.pendingSyncKey) == nil)
        #expect(defaults.bool(forKey: OnboardingFeature.completedKey))
    }

    @Test func networkMonitorAutomaticallyFlushesPendingDrafts() async throws {
        let connection = AsyncStream<Bool>.makeStream()
        let store = try makeStore(
            OnboardingFeature.State(isConnected: false), server: OnboardingURLProtocol.fixture()
        ) {
            $0[NetworkMonitor.self].updates = { connection.stream }
        }

        await store.send(.task)
        await store.send(.nextTapped) {
            $0.questionIndex = 1
            $0.pendingSync = .update
        }
        connection.continuation.yield(true)
        await store.receive(.connectivityChanged(true)) { $0.isConnected = true }
        await store.receive(.syncSucceeded(.update)) { $0.pendingSync = nil }
        connection.continuation.finish()
        await store.finish()
    }

    @Test func failedUserUpdateNeverSubmitsCompletionAndRetriesInOrder() async throws {
        let requests = LockIsolated<[URLRequest]>([])
        let userAttempts = LockIsolated(0)
        let clock = TestClock()
        let server = try OnboardingURLProtocol.fixture(
            statusForRequest: { request in
                if request.url?.path.hasSuffix("users/me") == true {
                    return userAttempts.withValue { count in
                        count += 1
                        return count == 1 ? 500 : 200
                    }
                }
                return request.url?.path.hasPrefix("/api/v1/onboarding/") == true ? 204 : 200
            }, onRequest: { request in requests.withValue { $0.append(request) } }
        )
        let store = makeStore(
            OnboardingFeature.State(
                step: .summary, morningWindowMin: .sixty, selectedTaskIDs: ["get-up"],
                isConnected: false
            ),
            server: server
        ) {
            $0.continuousClock = clock
        }
        await store.send(.finishTapped) {
            $0.isCompleted = true
            $0.pendingSync = .complete
        }
        await store.receive(.delegate(.completed))
        await store.send(.connectivityChanged(true)) { $0.isConnected = true }
        await store.receive(.syncFailed)
        #expect(requests.value.map { $0.url?.path } == ["/api/v1/users/me"])
        #expect(defaults.data(forKey: OnboardingFeature.draftKey) != nil)
        await clock.advance(by: .seconds(30))
        await store.receive(.syncPending)
        await store.receive(.poolSelectionSaved)
        await store.receive(.syncSucceeded(.complete)) { $0.pendingSync = nil }
        #expect(
            requests.value.map { $0.url?.path } == [
                "/api/v1/users/me", "/api/v1/users/me", "/api/v1/tasks",
                "/api/v1/users/me/task-pool",
                "/api/v1/onboarding/complete",
            ]
        )
    }

    @Test func completionRetryDoesNotOverwriteAnAlreadySavedPool() async throws {
        let attempts = LockIsolated(0)
        let requests = LockIsolated<[URLRequest]>([])
        let clock = TestClock()
        let server = try OnboardingURLProtocol.fixture(
            statusForRequest: { request in
                if request.url?.path == "/api/v1/onboarding/complete" {
                    return attempts.withValue { count in
                        count += 1
                        return count == 1 ? 500 : 204
                    }
                }
                return 200
            }, onRequest: { request in requests.withValue { $0.append(request) } }
        )
        let store = makeStore(
            OnboardingFeature.State(
                step: .summary, morningWindowMin: .fortyFive, selectedTaskIDs: ["get-up"],
                isConnected: false
            ), server: server
        ) {
            $0.continuousClock = clock
        }
        await store.send(.finishTapped) {
            $0.isCompleted = true
            $0.pendingSync = .complete
        }
        await store.receive(.delegate(.completed))
        await store.send(.connectivityChanged(true)) { $0.isConnected = true }
        await store.receive(.poolSelectionSaved)
        await store.receive(.syncFailed)
        #expect(defaults.bool(forKey: OnboardingFeature.poolSyncedKey))
        await clock.advance(by: .seconds(30))
        await store.receive(.syncPending)
        await store.receive(.syncSucceeded(.complete)) { $0.pendingSync = nil }
        #expect(requests.value.filter { $0.httpMethod == "PUT" }.count == 1)
        #expect(!defaults.bool(forKey: OnboardingFeature.poolSyncedKey))
    }

    @Test func aFailedPoolSavePreventsOnboardingCompletionUntilRetry() async throws {
        let attempts = LockIsolated(0)
        let requests = LockIsolated<[URLRequest]>([])
        let clock = TestClock()
        let server = try OnboardingURLProtocol.fixture(
            statusForRequest: { request in
                if request.url?.path == "/api/v1/users/me/task-pool" {
                    return attempts.withValue { count in
                        count += 1
                        return count == 1 ? 500 : 200
                    }
                }
                return request.url?.path.hasPrefix("/api/v1/onboarding/") == true ? 204 : 200
            }, onRequest: { request in requests.withValue { $0.append(request) } }
        )
        let store = makeStore(
            OnboardingFeature.State(
                step: .summary, morningWindowMin: .fortyFive, selectedTaskIDs: ["get-up"],
                isConnected: false
            ), server: server
        ) {
            $0.continuousClock = clock
        }
        await store.send(.finishTapped) {
            $0.isCompleted = true
            $0.pendingSync = .complete
        }
        await store.receive(.delegate(.completed))
        await store.send(.connectivityChanged(true)) { $0.isConnected = true }
        await store.receive(.syncFailed)
        #expect(!defaults.bool(forKey: OnboardingFeature.poolSyncedKey))
        #expect(!requests.value.contains { $0.url?.path == "/api/v1/onboarding/complete" })
        await clock.advance(by: .seconds(30))
        await store.receive(.syncPending)
        await store.receive(.poolSelectionSaved)
        await store.receive(.syncSucceeded(.complete)) { $0.pendingSync = nil }
    }
}
