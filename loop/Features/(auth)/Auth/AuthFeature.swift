import ComposableArchitecture

@Reducer
struct AuthFeature {
    @ObservableState
    struct State: Equatable {
        var session: AuthSession?
        var isLoading = false
        var isLoginPresented = false
        var errorMessage: String?
        var accountDeletionSucceeded = false
    }

    enum Action: BindableAction, Equatable {
        case binding(BindingAction<State>)
        case task
        case getStartedTapped
        case loginTapped(AuthProviderKind)
        case sessionResolved(AuthSession?)
        case sessionRestoreFailed
        case authenticationCancelled
        case authenticationFailed
        case logout
        case logoutSucceeded
        case logoutFailed
        case alarmCleanupFailed
        case deleteAccountTapped
        case accountDeleted
        case deleteAccountFailed
        case delegate(Delegate)

        enum Delegate: Equatable {
            case authenticated
            case unauthenticated
        }
    }

    @Dependency(AuthClient.self) var authClient
    @Dependency(AuthTokenStore.self) var authTokenStore
    @Dependency(UserAPI.self) var userAPI
    @Dependency(AlarmScheduler.self) var alarmScheduler
    @Dependency(AlarmAPI.self) var alarmAPI

    var body: some Reducer<State, Action> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding, .delegate:
                return .none

            case .getStartedTapped:
                state.isLoginPresented = true
                return .none

            case .task:
                guard !state.isLoading, state.session == nil else { return .none }
                state.isLoading = true
                state.errorMessage = nil
                return .run { send in
                    do {
                        let token = try await authTokenStore.load()
                        await send(.sessionResolved(token.map(AuthSession.init(token:))))
                    } catch {
                        await send(.sessionRestoreFailed)
                    }
                }

            case let .loginTapped(provider):
                guard !state.isLoading, state.session == nil else { return .none }
                state.isLoading = true
                state.errorMessage = nil
                return .run { send in
                    do {
                        let session = try await authClient.authenticate(provider)
                        try await authTokenStore.save(session.token)
                        await send(.sessionResolved(session))
                    } catch AuthClientError.authenticationCancelled {
                        await send(.authenticationCancelled)
                    } catch {
                        await send(.authenticationFailed)
                    }
                }

            case let .sessionResolved(session):
                state.session = session
                state.isLoading = false
                guard session != nil else { return .send(.delegate(.unauthenticated)) }
                state.isLoginPresented = false
                return .send(.delegate(.authenticated))

            case .sessionRestoreFailed:
                state.isLoading = false
                state.errorMessage = "Could not read your saved session."
                return .send(.delegate(.unauthenticated))

            case .authenticationCancelled:
                state.isLoading = false
                return .none

            case .authenticationFailed:
                state.isLoading = false
                state.errorMessage = "Could not sign in. Please try again."
                return .none

            case .logout:
                guard !state.isLoading, state.session != nil else { return .none }
                state.isLoading = true
                state.errorMessage = nil
                return clearSession(accountDeleted: state.accountDeletionSucceeded)

            case .deleteAccountTapped:
                guard !state.isLoading, state.session != nil else { return .none }
                state.isLoading = true
                state.errorMessage = nil
                // A failed local cleanup can be retried after the server account is gone.
                if state.accountDeletionSucceeded { return clearSession(accountDeleted: true) }
                return .run { send in
                    do {
                        try await userAPI.deleteUser()
                    } catch {
                        await send(.deleteAccountFailed)
                        return
                    }
                    await send(.accountDeleted)
                }

            case .accountDeleted:
                state.accountDeletionSucceeded = true
                return clearSession(accountDeleted: true)

            case .deleteAccountFailed:
                state.isLoading = false
                state.errorMessage = "Could not delete your account. Please try again."
                return .none

            case .logoutSucceeded:
                state.session = nil
                state.isLoading = false
                state.isLoginPresented = false
                state.accountDeletionSucceeded = false
                return .send(.delegate(.unauthenticated))

            case .alarmCleanupFailed:
                state.isLoading = false
                state.errorMessage = "Could not turn off your alarms. Please try again to finish signing out."
                return .none

            case .logoutFailed:
                state.isLoading = false
                state.errorMessage = "Could not sign out. Please try again."
                return .none
            }
        }
    }

    private func clearSession(accountDeleted: Bool) -> Effect<Action> {
        .run { send in
            do {
                // Device and server alarms must be off before clearing authentication.
                try await alarmScheduler.cancelAll()
                
                if !accountDeleted {
                    try await alarmAPI.disableAll()
                }
                
            } catch {
                await send(.alarmCleanupFailed)
                return
            }
            do {
                try await authTokenStore.delete()
                await send(.logoutSucceeded)
            } catch {
                await send(.logoutFailed)
            }
        }
    }
}
