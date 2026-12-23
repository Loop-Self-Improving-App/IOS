import ComposableArchitecture
import Foundation

@Reducer
struct AppFeature {
    @ObservableState
    struct State: Equatable {
        enum Route: Equatable {
            case splash
            case auth
            case loadingUser
            case onboarding
            case root
        }
        
        var route = Route.splash
        var user: User?
        var userError: String?
        
        var auth = AuthFeature.State()
        var onboarding = OnboardingFeature.State()
        var root = RootFeature.State()

    }
    
    enum Action: Equatable {
        case splashFinished
        case retryUserFetch
        case userFetched(UserResponse)
        case userFetchFailed
        case userUnauthorized
        
        case auth(AuthFeature.Action)
        case root(RootFeature.Action)
        case onboarding(OnboardingFeature.Action)
    }
    
    nonisolated enum CancelID { case userFetch }
    
    @Dependency(UserAPI.self) var userAPI
    @Dependency(\.defaultAppStorage) var defaults
    
    var body: some Reducer<State, Action> {
        Scope(state: \.auth, action: \.auth) { AuthFeature() }
        Scope(state: \.root, action: \.root) { RootFeature() }
        Scope(state: \.onboarding, action: \.onboarding) { OnboardingFeature() }
        
        Reduce { state, action in
            switch action {
            case .splashFinished:
                return .send(.auth(.task))
                
            case .auth(.delegate(.authenticated)), .retryUserFetch:
                guard state.auth.session != nil else { return .send(.auth(.logout)) }
                state.route = .loadingUser
                state.user = nil
                state.userError = nil
                return .run { send in
                    do {
                        await send(.userFetched(try await userAPI.fetchUser()))
                    } catch APIClient.Failure.unauthorized {
                        await send(.userUnauthorized)
                    } catch {
                        await send(.userFetchFailed)
                    }
                }
                .cancellable(id: CancelID.userFetch, cancelInFlight: true)
                
            case let .userFetched(response):
                guard state.route == .loadingUser else { return .none }
                state.user = response.user
                state.onboarding = .restored(
                    from: defaults,
                    userID: response.user.id,
                    isCompleted: !response.requiresOnboarding,
                    morningWindowMin: response.user.morningWindowMin
                )
                state.route = state.onboarding.isCompleted ? .root : .onboarding
                return .send(.onboarding(.task))
                
            case .userFetchFailed:
                guard state.route == .loadingUser else { return .none }
                state.userError = "Could not load your account. Please retry."
                return .none
                
            case .userUnauthorized:
                guard state.route == .loadingUser else { return .none }
                return .send(.auth(.logout))

            case .auth(.accountDeleted):
                let userPrefix = (state.user?.id ?? state.onboarding.userID).map { "user.\($0)." }
                for key in defaults.dictionaryRepresentation().keys {
                    if key.hasPrefix("notifications.") || userPrefix.map({ key.hasPrefix($0) }) == true {
                        defaults.removeObject(forKey: key)
                    }
                }
                // Remove drafts from versions that saved onboarding before account scoping.
                for key in [OnboardingFeature.draftKey, OnboardingFeature.completedKey,
                            OnboardingFeature.pendingSyncKey, OnboardingFeature.poolSyncedKey] {
                    defaults.removeObject(forKey: key)
                }
                return clearUserState(&state)
                
            case .auth(.delegate(.unauthenticated)):
                state.route = .auth
                return clearUserState(&state)
                
            case .onboarding(.syncSucceeded(.complete)):
                guard state.route == .root,
                      state.root.tasks.hasLoaded || state.root.tasks.isLoading else { return .none }
                return .send(.root(.tasks(.refreshPulled)))

            case .onboarding(.delegate(.completed)):
                state.route = .root
                return .none
                
                
            case .root(.delegate(.unauthorized)):
                return .send(.auth(.logout))
                
            case .auth, .onboarding, .root:
                return .none
            }
        }
    }

    private func clearUserState(_ state: inout State) -> Effect<Action> {
        let alarmCancellations: [Effect<Action>] = state.root.alarms.saved.alarms.map {
            .cancel(id: AlarmsFeature.CancelID.toggle($0.id))
        }
        state.user = nil
        state.userError = nil
        state.onboarding = OnboardingFeature.State()
        // The next account must not see or upload these alarms.
        state.root.alarms.$saved.withLock { $0 = SavedAlarms() }
        state.root = RootFeature.State()
        return .merge(
            [
                .cancel(id: CancelID.userFetch),
                .cancel(id: AlarmsFeature.CancelID.sync),
                .cancel(id: TasksFeature.CancelID.load),
                .cancel(id: TasksFeature.CancelID.savePool),
                .cancel(id: AlarmFeature.CancelID.errorDismissal),
                .cancel(id: AppBlockingFeature.CancelID.authorization)
            ]
            + alarmCancellations
            + OnboardingFeature.CancelID.allCases.map { .cancel(id: $0) }
        )
    }
}
