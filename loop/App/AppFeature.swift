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
        var morningLock = MorningLockFeature.State()
        @Shared(.alarmStoppedAt) var alarmStoppedAt

        /// The lock needs the user's apps and duration, so it waits until they are loaded.
        var isLockDue: Bool { alarmStoppedAt != nil && route == .root }
    }

    enum Action: Equatable {
        case splashFinished
        case retryUserFetch
        case userFetched(UserResponse)
        case userFetchFailed
        case userUnauthorized
        case lockDue

        case auth(AuthFeature.Action)
        case root(RootFeature.Action)
        case onboarding(OnboardingFeature.Action)
        case morningLock(MorningLockFeature.Action)
    }

    /// The last signed-in user, so the app opens without a connection. Saved once onboarding is
    /// done.
    static let savedUserKey = "saved-user"

    nonisolated enum CancelID { case userFetch }

    @Dependency(UserAPI.self) var userAPI
    @Dependency(AlarmScheduler.self) var alarmScheduler
    @Dependency(\.defaultAppStorage) var defaults

    var body: some Reducer<State, Action> {
        Scope(state: \.auth, action: \.auth) { AuthFeature() }
        Scope(state: \.root, action: \.root) { RootFeature() }
        Scope(state: \.onboarding, action: \.onboarding) { OnboardingFeature() }
        Scope(state: \.morningLock, action: \.morningLock) { MorningLockFeature() }

        Reduce { state, action in
            switch action {
            case .splashFinished:
                return .send(.auth(.task))

            case .auth(.delegate(.authenticated)), .retryUserFetch:
                guard state.auth.session != nil else {
                    return .send(.auth(.logout))
                }

                state.route = .loadingUser
                state.user = nil
                state.userError = nil

                let savedUser = defaults.data(forKey: Self.savedUserKey)
                    .flatMap { try? JSONDecoder().decode(User.self, from: $0) }
                // Open with the saved user right away; the fetch below refreshes it.
                let openSavedUser: Effect<Action> =
                    savedUser.map {
                        .send(.userFetched(UserResponse(user: $0, requiresOnboarding: false)))
                    } ?? .none

                return .merge(
                    openSavedUser,
                    .run { send in
                        do {
                            try await send(.userFetched(await userAPI.fetchUser()))
                        } catch APIClient.Failure.unauthorized, APIClient.Failure.httpStatus(404) {
                            // The login expired, or the account no longer exists.
                            await send(.userUnauthorized)
                        } catch {
                            await send(.userFetchFailed)
                        }
                    }
                    .cancellable(id: CancelID.userFetch, cancelInFlight: true)
                )

            case let .userFetched(response):
                if state.route == .root {
                    state.user = response.user
                    saveUser(response.user)
                    return .none
                }

                guard state.route == .loadingUser else { return .none }

                state.user = response.user
                state.onboarding = .restored(
                    from: defaults,
                    userID: response.user.id,
                    isCompleted: !response.requiresOnboarding,
                    morningWindowMin: response.user.morningWindowMin
                )
                state.route = state.onboarding.isCompleted ? .root : .onboarding
                if state.route == .root { saveUser(response.user) }
                
                if let owner = state.root.alarms.saved.userID, owner != response.user.id {
                    state.morningLock.$tasks.withLock { $0 = MorningTasks() }
                }

                let userID = response.user.id
                let previousAlarms = state.root.alarms.$saved.withLock { saved -> [Alarm] in
                    let isOtherUser = saved.userID != nil && saved.userID != userID
                    let previous = isOtherUser ? saved.alarms : []
                    if isOtherUser { saved = SavedAlarms() }
                    saved.userID = userID
                    return previous
                }

                return .merge(
                    .send(.onboarding(.task)),
                    .run { _ in
                        for alarm in previousAlarms { try? await alarmScheduler.cancel(alarm.id) }
                    }
                )

            case .userFetchFailed:
                guard state.route == .loadingUser else {
                    return .none
                }

                state.userError = "Could not load your account. Please retry."

                return .none

            case .userUnauthorized:
                return .send(.auth(.sessionExpired))

            case .lockDue:
                guard state.isLockDue, let stoppedAt = state.alarmStoppedAt else { return .none }
                state.$alarmStoppedAt.withLock { $0 = nil }
                // Open sheets would cover the lock.
                state.root.editAlarm = nil
                state.root.tasks.presentedTask = nil
                return .send(.morningLock(.lock(
                    state.onboarding.appBlocking.savedSelection
                        ?? AppSelection(encodedSelection: Data()),
                    state.onboarding.morningWindowMin ?? .thirty,
                    startedAt: stoppedAt
                )))

            case .auth(.accountDeleted):
                let userPrefix = (state.user?.id ?? state.onboarding.userID).map { "user.\($0)." }

                for key in defaults.dictionaryRepresentation().keys {
                    if key.hasPrefix("notifications.") || userPrefix
                        .map({ key.hasPrefix($0) }) == true
                    {
                        defaults.removeObject(forKey: key)
                    }
                }

                for key in [
                    OnboardingFeature.draftKey, OnboardingFeature.completedKey,
                    OnboardingFeature.pendingSyncKey, OnboardingFeature.poolSyncedKey,
                ] {
                    defaults.removeObject(forKey: key)
                }

                return clearUserState(&state, removesAlarms: true)

            case .auth(.logoutSucceeded):
                return clearUserState(&state, removesAlarms: true)

            case .auth(.delegate(.unauthenticated)):
                state.route = .auth
                return clearUserState(&state)

            case .onboarding(.syncSucceeded(.complete)):
                guard state.route == .root,
                      state.root.tasks.hasLoaded || state.root.tasks.isLoading
                else {
                    return .none
                }

                return .send(.root(.tasks(.refreshPulled)))

            case .onboarding(.delegate(.completed)):
                state.route = .root
                saveUser(state.user)
                return .none

            case .root(.delegate(.unauthorized)), .onboarding(.delegate(.unauthorized)):
                return .send(.auth(.sessionExpired))
            
            
            case let .root(.tasks(.tasksLoaded(_, pool: pool))), let .root(.tasks(.poolUpdated(pool))):
                state.morningLock.$tasks.withLock { $0.pool = pool }
                return .none


            case .auth, .onboarding, .root, .morningLock:
                return .none
            }
        }
    }

    private func saveUser(_ user: User?) {
        defaults.set(try? JSONEncoder().encode(user), forKey: Self.savedUserKey)
    }

    private func clearUserState(_ state: inout State,
                                removesAlarms: Bool = false) -> Effect<Action>
    {
        let alarmCancellations: [Effect<Action>] = state.root.alarms.saved.alarms.map {
            .cancel(id: AlarmsFeature.CancelID.toggle($0.id))
        }

        defaults.removeObject(forKey: Self.savedUserKey)
        state.user = nil
        state.userError = nil
        state.onboarding = OnboardingFeature.State()
  
        // An expired session keeps the alarms, so they still ring.
        if removesAlarms { state.root.alarms.$saved.withLock { $0 = SavedAlarms() } }
        if removesAlarms { state.morningLock.$tasks.withLock { $0 = MorningTasks() } }
        if removesAlarms { state.$alarmStoppedAt.withLock { $0 = nil } }
        
        state.root = RootFeature.State()

        return .merge(
            [
                .cancel(id: CancelID.userFetch),
                .cancel(id: AlarmsFeature.CancelID.sync),
                .cancel(id: TasksFeature.CancelID.load),
                .cancel(id: TasksFeature.CancelID.savePool),
                .cancel(id: AlarmFeature.CancelID.errorDismissal),
                .cancel(id: AppBlockingFeature.CancelID.authorization),
            ]
                + alarmCancellations
                + OnboardingFeature.CancelID.allCases.map { .cancel(id: $0) }
        )
    }
}
