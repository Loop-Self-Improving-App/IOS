import ComposableArchitecture
@testable import loop
import Testing

@MainActor
struct AuthFeatureTests {
    @Test(arguments: [String?.none, "saved-token"])
    func restorationResolvesBeforeRouting(token: String?) async {
        let store = TestStore(initialState: AuthFeature.State(errorMessage: "Old error")) {
            AuthFeature()
        } withDependencies: {
            $0[AuthTokenStore.self].load = { token }
        }

        await store.send(.task) {
            $0.isLoading = true
            $0.errorMessage = nil
        }
        let session = token.map { AuthSession(token: $0) }
        await store.receive(.sessionResolved(session)) {
            $0.session = session
            $0.isLoading = false
        }
        await store.receive(.delegate(session == nil ? .unauthenticated : .authenticated))
    }

    @Test func restorationFailureClearsLoadingBeforeRouting() async {
        let store = TestStore(initialState: AuthFeature.State()) {
            AuthFeature()
        } withDependencies: {
            $0[AuthTokenStore.self].load = { throw KeychainError.invalidData }
        }

        await store.send(.task) { $0.isLoading = true }
        await store.receive(.sessionRestoreFailed) {
            $0.isLoading = false
            $0.errorMessage = "Could not read your saved session."
        }
        await store.receive(.delegate(.unauthenticated))
    }

    @Test func cancelledSignInCanBeRetried() async {
        let attempts = LockIsolated(0)
        let savedToken = LockIsolated<String?>(nil)
        let session = AuthSession(token: "new-token")
        let store = TestStore(initialState: AuthFeature.State(errorMessage: "Old error")) {
            AuthFeature()
        } withDependencies: {
            $0[AuthClient.self].authenticate = { provider in
                #expect(provider == .google)
                let attempt = attempts.withValue {
                    $0 += 1
                    return $0
                }
                if attempt == 1 { throw AuthClientError.authenticationCancelled }
                return session
            }
            $0[AuthTokenStore.self].save = { savedToken.setValue($0) }
        }

        await store.send(.loginTapped(.google)) {
            $0.isLoading = true
            $0.errorMessage = nil
        }
        await store.receive(.authenticationCancelled) { $0.isLoading = false }
        await store.send(.loginTapped(.google)) { $0.isLoading = true }
        await store.receive(.sessionResolved(session)) {
            $0.session = session
            $0.isLoading = false
        }
        #expect(savedToken.value == session.token)
        await store.receive(.delegate(.authenticated))
    }

    @Test(arguments: [false, true])
    func signInAndPersistenceFailuresDoNotAuthenticate(saveFails: Bool) async {
        let store = TestStore(initialState: AuthFeature.State()) {
            AuthFeature()
        } withDependencies: {
            $0[AuthClient.self].authenticate = { _ in
                if !saveFails { throw AuthClientError.failedToStart }
                return AuthSession(token: "new-token")
            }
            $0[AuthTokenStore.self].save = { _ in throw KeychainError.invalidData }
        }

        await store.send(.loginTapped(.apple)) { $0.isLoading = true }
        await store.receive(.authenticationFailed) {
            $0.isLoading = false
            $0.errorMessage = "Could not sign in. Please try again."
        }
        #expect(store.state.session == nil)
    }

    @Test(arguments: [false, true])
    func logoutClearsTheSessionOnlyAfterSuccessfulDeletion(deleteFails: Bool) async {
        let session = AuthSession(token: "saved-token")
        let steps = LockIsolated<[String]>([])
        let store = TestStore(initialState: AuthFeature.State(session: session)) {
            AuthFeature()
        } withDependencies: {
            $0[AlarmScheduler.self].cancelAll = { steps.withValue { $0.append("alarms") } }
            $0[AuthTokenStore.self].delete = {
                steps.withValue { $0.append("token") }
                if deleteFails { throw KeychainError.invalidData }
            }
        }

        await store.send(.logout) { $0.isLoading = true }
        #expect(store.state.session == session)
        if deleteFails {
            await store.receive(.logoutFailed) {
                $0.isLoading = false
                $0.errorMessage = "Could not sign out. Please try again."
            }
            #expect(store.state.session == session)
        } else {
            await store.receive(.logoutSucceeded) {
                $0.session = nil
                $0.isLoading = false
            }
            await store.receive(.delegate(.unauthenticated))
        }
        #expect(steps.value == ["alarms", "token"])
    }

    @Test func alarmCleanupFailureKeepsTheTokenAndCanBeRetried() async {
        let session = AuthSession(token: "saved-token")
        let attempts = LockIsolated(0)
        let tokenDeleted = LockIsolated(false)
        let store = TestStore(initialState: AuthFeature.State(session: session)) {
            AuthFeature()
        } withDependencies: {
            $0[AlarmScheduler.self].cancelAll = {
                let attempt = attempts.withValue {
                    $0 += 1
                    return $0
                }
                if attempt == 1 { throw APIClient.Failure.invalidResponse }
            }
            $0[AuthTokenStore.self].delete = { tokenDeleted.setValue(true) }
        }

        await store.send(.logout) { $0.isLoading = true }
        await store.receive(.alarmCleanupFailed) {
            $0.isLoading = false
            $0.errorMessage =
                "Could not back up or turn off your alarms. Please try again to finish signing out."
        }
        #expect(store.state.session == session)
        #expect(tokenDeleted.value == false)

        await store.send(.logout) {
            $0.isLoading = true
            $0.errorMessage = nil
        }
        await store.receive(.logoutSucceeded) {
            $0.session = nil
            $0.isLoading = false
        }
        await store.receive(.delegate(.unauthenticated))
        #expect(attempts.value == 2)
        #expect(tokenDeleted.value)
    }

    private func stateWithUnsentAlarm() -> AuthFeature.State {
        var state = AuthFeature.State(session: AuthSession(token: "saved-token"))
        state.$savedAlarms = Shared(
            value: SavedAlarms(alarms: [Alarm()], needsSync: true, isRestored: true)
        )
        return state
    }

    @Test func signingOutBacksUpUnsentAlarmsFirstAndCanBeRetried() async {
        let attempts = LockIsolated(0)
        let steps = LockIsolated<[String]>([])
        let store = TestStore(initialState: stateWithUnsentAlarm()) {
            AuthFeature()
        } withDependencies: {
            $0[AlarmScheduler.self].cancelAll = { steps.withValue { $0.append("alarms") } }
            $0[AlarmAPI.self].sync = { _ in
                steps.withValue { $0.append("backup") }
                let attempt = attempts.withValue {
                    $0 += 1
                    return $0
                }
                if attempt == 1 { throw APIClient.Failure.httpStatus(500) }
            }
            $0[AuthTokenStore.self].delete = { steps.withValue { $0.append("token") } }
        }
        store.exhaustivity = .off

        await store.send(.logout)
        await store.receive(.alarmCleanupFailed)
        #expect(store.state.session != nil)
        #expect(steps.value == ["backup"], "the alarms must keep ringing while still signed in")

        await store.send(.logout)
        await store.receive(.delegate(.unauthenticated))
        #expect(steps.value == ["backup", "backup", "alarms", "token"])
    }

    @Test func anExpiredSessionStillSignsOutWithUnsentAlarms() async {
        let store = TestStore(initialState: stateWithUnsentAlarm()) {
            AuthFeature()
        } withDependencies: {
            $0[AlarmScheduler.self].cancelAll = {}
            $0[AlarmAPI.self].sync = { _ in throw APIClient.Failure.unauthorized }
            $0[AuthTokenStore.self].delete = {}
        }
        store.exhaustivity = .off

        await store.send(.logout)
        await store.receive(.delegate(.unauthenticated))
        #expect(store.state.session == nil)
    }

    @Test func busyStateIgnoresNewOperations() async {
        let store = TestStore(initialState: AuthFeature.State(isLoading: true)) {
            AuthFeature()
        }

        await store.send(.task)
        await store.send(.loginTapped(.google))
        await store.send(.logout)
    }

    @Test func existingSessionIgnoresRestorationAndLogin() async {
        let store = TestStore(
            initialState: AuthFeature.State(session: AuthSession(token: "saved-token"))
        ) {
            AuthFeature()
        }

        await store.send(.task)
        await store.send(.loginTapped(.apple))
    }

    @Test func logoutWithoutASessionDoesNothing() async {
        let store = TestStore(initialState: AuthFeature.State()) {
            AuthFeature()
        }

        await store.send(.logout)
    }

    @Test func deletingTheAccountCancelsAlarmsAndSignsOut() async {
        let steps = LockIsolated<[String]>([])
        let store = TestStore(initialState: AuthFeature
            .State(session: AuthSession(token: "token")))
        {
            AuthFeature()
        } withDependencies: {
            $0[UserAPI.self].deleteUser = { steps.withValue { $0.append("account") } }
            $0[AlarmScheduler.self].cancelAll = { steps.withValue { $0.append("alarms") } }
            $0[AuthTokenStore.self].delete = { steps.withValue { $0.append("token") } }
        }

        await store.send(.deleteAccountTapped) { $0.isLoading = true }
        await store.receive(.accountDeleted) { $0.accountDeletionSucceeded = true }
        await store.receive(.logoutSucceeded) {
            $0.session = nil
            $0.isLoading = false
            $0.accountDeletionSucceeded = false
        }
        await store.receive(.delegate(.unauthenticated))
        #expect(steps.value == ["account", "alarms", "token"])
    }

    @Test func deletionCleanupRetryDoesNotDeleteTheAccountAgain() async {
        let deletions = LockIsolated(0)
        let cleanups = LockIsolated(0)
        let store = TestStore(initialState: AuthFeature
            .State(session: AuthSession(token: "token")))
        {
            AuthFeature()
        } withDependencies: {
            $0[UserAPI.self].deleteUser = { deletions.withValue { $0 += 1 } }
            $0[AlarmScheduler.self].cancelAll = {
                let attempt = cleanups.withValue {
                    $0 += 1
                    return $0
                }
                if attempt == 1 { throw APIClient.Failure.invalidResponse }
            }
            $0[AuthTokenStore.self].delete = {}
        }

        await store.send(.deleteAccountTapped) { $0.isLoading = true }
        await store.receive(.accountDeleted) { $0.accountDeletionSucceeded = true }
        await store.receive(.alarmCleanupFailed) {
            $0.isLoading = false
            $0.errorMessage =
                "Could not back up or turn off your alarms. Please try again to finish signing out."
        }
        await store.send(.deleteAccountTapped) {
            $0.isLoading = true
            $0.errorMessage = nil
        }
        await store.receive(.logoutSucceeded) {
            $0.session = nil
            $0.isLoading = false
            $0.accountDeletionSucceeded = false
        }
        await store.receive(.delegate(.unauthenticated))
        #expect(deletions.value == 1)
        #expect(cleanups.value == 2)
    }

    @Test func failedDeletionKeepsTheSession() async {
        let session = AuthSession(token: "token")
        let store = TestStore(initialState: AuthFeature.State(session: session)) {
            AuthFeature()
        } withDependencies: {
            $0[UserAPI.self].deleteUser = { throw APIClient.Failure.httpStatus(500) }
        }

        await store.send(.deleteAccountTapped) { $0.isLoading = true }
        await store.receive(.deleteAccountFailed) {
            $0.isLoading = false
            $0.errorMessage = "Could not delete your account. Please try again."
        }
    }
}
