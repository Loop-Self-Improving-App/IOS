import ComposableArchitecture
import Foundation

/// The onboarding flow. Every change is saved on the device right away; the draft is uploaded
/// each time the user moves forward a step (and on finish). A pending upload survives relaunches
/// and is retried when back online, until the server accepts it.
@Reducer
struct OnboardingFeature {
    // MARK: - Persistence and cancellation

    static let appsKey = "onboarding.locked-apps"
    static let draftKey = "onboarding.draft"
    static let completedKey = "onboarding.completed"
    static let pendingSyncKey = "onboarding.pending-sync"
    static let poolSyncedKey = "onboarding.pool-synced"

    nonisolated enum SyncOperation: String, Sendable {
        case update
        case complete
    }

    nonisolated enum CancelID: CaseIterable {
        case tasks
        case connectivity
        case sync
        case retry
    }

    // MARK: - State

    @ObservableState
    struct State: Equatable {
        /// Identity
        var userID: Int?

        // Navigation
        var questionIndex = 0
        var step = OnboardingStep.questions
        var isNavigatingBack = false

        /// Questions
        var answers: [String: QuestionAnswer] = [:]

        /// Morning app lock
        var morningWindowMin: MorningLockDuration?

        // Wake-up tasks
        var selectedTaskIDs: Set<String> = []
        var tasks: [ServerTask] = []
        var isLoadingTasks = false
        var hasLoadedTasks = false
        var tasksErrorMessage: String?

        // Child features
        var alarm = AlarmFeature.State()
        var appBlocking = AppBlockingFeature.State()

        // Completion and persistence
        var isCompleted = false
        var persistenceErrorMessage: String?

        // Synchronization
        var isConnected = true
        var pendingSync: SyncOperation?

        // Derived state

        var question: Question { Question.all[questionIndex] }

        /// The position in the flow: one page per question, then one per remaining step.
        var currentStep: Int {
            step == .questions ? questionIndex : Question.all.count - 1 + step.index
        }

        static var stepCount: Int { Question.all.count - 1 + OnboardingStep.summary.index }
    }

    // MARK: - Actions

    enum Action: Equatable {
        /// Lifecycle
        case task

        // Questions
        case singleAnswerSelected(String)
        case timeAnswerSelected(hour: Int, minute: Int)

        /// Morning app lock
        case morningWindowSelected(MorningLockDuration)

        // Wake-up tasks
        case tasksRequested
        case tasksLoaded([ServerTask])
        case tasksFailed(String)
        case taskToggled(String)

        // Child features
        case alarm(AlarmFeature.Action)
        case appBlocking(AppBlockingFeature.Action)

        // Navigation
        case nextTapped
        case backTapped
        /// Jumps back to an earlier step from the summary to change it.
        case editTapped(OnboardingStep)
        case finishTapped

        // Synchronization
        case connectivityChanged(Bool)
        case syncPending
        case poolSelectionSaved
        case syncSucceeded(SyncOperation)
        case syncFailed

        /// Parent communication
        case delegate(Delegate)

        enum Delegate: Equatable {
            case completed
            /// The login expired: the app asks to sign in again.
            case unauthorized
        }
    }

    // MARK: - Dependencies

    @Dependency(UserAPI.self) var userAPI
    @Dependency(OnboardingAPI.self) var onboardingAPI
    @Dependency(TasksAPI.self) var tasksAPI

    @Dependency(NetworkMonitor.self) var networkMonitor
    @Dependency(\.continuousClock) var clock
    @Dependency(\.defaultAppStorage) var defaults

    // MARK: - Reducer composition

    var body: some Reducer<State, Action> {
        CombineReducers {
            Scope(state: \.alarm, action: \.alarm) { AlarmFeature() }
            Scope(state: \.appBlocking, action: \.appBlocking) { AppBlockingFeature() }
            Reduce(core)
        }
        .onChange(of: \.draft) { _, state in
            guard !state.isCompleted else { return .none }
            _ = saveDraft(&state)
            return .none
        }
        .onChange(of: \.currentStep) { previousStep, state in
            guard !state.isCompleted, state.currentStep > previousStep else { return .none }
            return queueSync(.update, &state)
        }
        .onChange(of: \.appBlocking.savedSelection) { _, state in
            defaults.set(
                state.appBlocking.savedSelection?.encodedSelection,
                forKey: state.storageKey(Self.appsKey)
            )
            return .none
        }
    }

    // MARK: - Action handling

    private func core(_ state: inout State, _ action: Action) -> Effect<Action> {
        let canNavigate = !state.isCompleted && !state.alarm.isSaving

        switch action {
    // Lifecycle

        case .task:
            return .merge(
                sync(&state),
                .run { [networkMonitor] send in
                    for await isConnected in networkMonitor.updates() {
                        await send(.connectivityChanged(isConnected))
                    }
                }
                .cancellable(id: CancelID.connectivity, cancelInFlight: true)
            )

    // Questions

        case let .singleAnswerSelected(option):
            state.answers[state.question.id] = .single(option)
            return .none

        case let .timeAnswerSelected(hour, minute):
            state.answers[state.question.id] = .time(hour: hour, minute: minute)
            return .none

    // Morning app lock

        case let .morningWindowSelected(duration):
            guard !state.isCompleted else { return .none }
            state.morningWindowMin = duration
            return .none

    // Wake-up tasks

        case .tasksRequested:
            guard !state.isLoadingTasks, !state.hasLoadedTasks else { return .none }
            return loadTasks(&state)

        case let .tasksLoaded(tasks):
            state.isLoadingTasks = false
            state.hasLoadedTasks = true
            state.tasksErrorMessage = nil
            state.tasks =
                tasks
                    .filter(\.isActive)
                    .sorted { $0.sortOrder < $1.sortOrder }
            return .none

        case let .tasksFailed(message):
            state.isLoadingTasks = false
            state.tasksErrorMessage = message
            return .none

        case let .taskToggled(id):
            guard !state.isCompleted else { return .none }
            if state.selectedTaskIDs.remove(id) == nil { state.selectedTaskIDs.insert(id) }
            return .none

    // Child features

        case .alarm(.delegate(.saved)), .alarm(.delegate(.skipped)):
            guard !state.isCompleted else { return .none }
            state.isNavigatingBack = false
            state.step = OnboardingStep.alarm.next
            return .none

        case .appBlocking(.delegate(.skipped)):
            guard !state.isCompleted else { return .none }
            state.isNavigatingBack = false
            state.step = OnboardingStep.apps.next
            return .none

    // Navigation

        case .nextTapped:
            guard canNavigate else { return .none }
            state.isNavigatingBack = false
            switch state.step {
            case .questions where state.questionIndex < Question.all.count - 1:
                state.questionIndex += 1
                return .none

            case .questions:
                // Start the alarm at the workday wake-up time, unless the alarm was already set.
                if !state.alarm.hasInitializedTime,
                   case let .time(hour, minute) = state.answers[Question.wakeTimeID]
                {
                    state.alarm.alarm.hour = hour
                    state.alarm.alarm.minute = minute
                    state.alarm.hasInitializedTime = true
                }

            case .alarm:
                return .send(.alarm(.saveTapped))

            case .apps:
                guard state.appBlocking.authorizationStatus == .authorized,
                      state.appBlocking.errorMessage == nil
                else { return .none }

            case .morningWindow:
                // Continuing confirms the dial's initial 30-minute choice too.
                if state.morningWindowMin == nil { state.morningWindowMin = .thirty }

            case .tasks:
                guard !state.selectedTaskIDs.isEmpty else { return .none }

            case .summary:
                return .none
            }
            state.step = state.step.next
            return .none

        case .backTapped:
            guard canNavigate, state.currentStep > 0 else { return .none }
            state.isNavigatingBack = true
            if state.step == .questions {
                state.questionIndex -= 1
            } else {
                state.step = state.step.previous
            }
            return .none

        case let .editTapped(target):
            guard canNavigate, target != state.step else { return .none }
            state.isNavigatingBack = true
            state.step = target
            return .none

        case .finishTapped:
            guard canNavigate, state.step == .summary else { return .none }
            guard state.morningWindowMin != nil else {
                state.step = .morningWindow
                return .none
            }
            guard !state.selectedTaskIDs.isEmpty else {
                state.step = .tasks
                return .none
            }
            guard saveDraft(&state) else { return .none }
            state.isCompleted = true
            defaults.set(true, forKey: state.storageKey(Self.completedKey))
            return .merge(queueSync(.complete, &state), .send(.delegate(.completed)))

    // Synchronization

        case let .connectivityChanged(isConnected):
            state.isConnected = isConnected
            return sync(&state)

        case .syncPending:
            return sync(&state)

        case .poolSelectionSaved:
            defaults.set(true, forKey: state.storageKey(Self.poolSyncedKey))
            return .none

        case let .syncSucceeded(operation):
            guard operation == state.pendingSync else { return .none }
            state.pendingSync = nil
            defaults.removeObject(forKey: state.storageKey(Self.pendingSyncKey))
            if operation == .complete {
                defaults.removeObject(forKey: state.storageKey(Self.draftKey))
                defaults.removeObject(forKey: state.storageKey(Self.poolSyncedKey))
            }
            return .none

        case .syncFailed:
            guard state.isConnected else { return .none }
            return .run { send in
                try await clock.sleep(for: .seconds(30))
                await send(.syncPending)
            }
            .cancellable(id: CancelID.retry, cancelInFlight: true)

    // Unhandled child and delegate actions

        case .alarm, .appBlocking, .delegate:
            return .none
        }
    }

    // MARK: - Task loading

    private func loadTasks(_ state: inout State) -> Effect<Action> {
        state.isLoadingTasks = true
        state.tasksErrorMessage = nil

        return .run { [tasksAPI] send in
            do {
                try await send(.tasksLoaded(await tasksAPI.list()))
            } catch is CancellationError {
                return
            } catch {
                await send(.tasksFailed("Could not load tasks. Please try again."))
            }
        }
        .cancellable(id: CancelID.tasks, cancelInFlight: true)
    }
}
