import ComposableArchitecture
import Foundation

/// The onboarding flow. Every change is saved on the device right away; the draft is uploaded
/// each time the user moves forward a step (and on finish). A pending upload survives relaunches
/// and is retried when back online, until the server accepts it.
@Reducer
struct OnboardingFeature {
    // MARK: - Persistence and cancellation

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
        // Identity
        var userID: Int?

        // Navigation
        var questionIndex = 0
        var step = OnboardingStep.questions
        var isNavigatingBack = false

        // Questions
        var answers: [String: QuestionAnswer] = [:]

        // Morning app lock
        var morningWindowMin: Int?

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

        /// The position in the flow: one page per question, then alarm, apps, morning lock, tasks and summary.
        var currentStep: Int {
            switch step {
            case .questions: questionIndex
            case .alarm: Question.all.count
            case .apps: Question.all.count + 1
            case .morningWindow: Question.all.count + 2
            case .tasks: Question.all.count + 3
            case .summary: Question.all.count + 4
            }
        }

        static var stepCount: Int { Question.all.count + 4 }

        // Draft persistence

        var draft: OnboardingDraft {
            OnboardingDraft(
                step: step,
                questionIndex: questionIndex,
                answers: answers,
                alarm: alarm.alarm,
                distractingApps: appBlocking.savedSelection.map { [$0] } ?? [],
                taskIDs: selectedTaskIDs,
                morningWindowMin: morningWindowMin
            )
        }

        func storageKey(_ key: String) -> String {
            userID.map { "user.\($0).\(key)" } ?? key
        }

        /// Restores a user's saved draft. A flow completed on this device stays completed
        /// while its completion is still waiting to reach the server.
        static func restored(from defaults: UserDefaults, userID: Int? = nil, isCompleted: Bool? = nil, morningWindowMin: Int? = nil) -> Self {
            var state = Self(userID: userID)
            state.morningWindowMin = morningWindowMin.flatMap { MorningLockDuration(rawValue: $0)?.rawValue }
            state.pendingSync = defaults.string(forKey: state.storageKey(pendingSyncKey)).flatMap(SyncOperation.init)
            let completedLocally = defaults.bool(forKey: state.storageKey(completedKey))
            state.isCompleted = (isCompleted ?? completedLocally) || (completedLocally && state.pendingSync == .complete)

            guard !state.isCompleted || state.pendingSync != nil,
                  let data = defaults.data(forKey: state.storageKey(draftKey))
                    else { return state }

            do {
                let draft = try JSONDecoder().decode(OnboardingDraft.self, from: data)
                
                state.step = draft.step
                state.questionIndex = min(max(draft.questionIndex, 0), Question.all.count - 1)
                state.answers = draft.answers
                state.selectedTaskIDs = draft.taskIDs
                if let minutes = draft.morningWindowMin, MorningLockDuration(rawValue: minutes) != nil {
                    state.morningWindowMin = minutes
                }
                // Older drafts can already be past the newly introduced required step.
                if state.morningWindowMin == nil && (state.step == .tasks || state.step == .summary) {
                    state.step = .morningWindow
                    state.isCompleted = false
                    if state.pendingSync == .complete {
                        state.pendingSync = .update
                        defaults.set(SyncOperation.update.rawValue, forKey: state.storageKey(pendingSyncKey))
                        defaults.set(false, forKey: state.storageKey(completedKey))
                    }
                }
                if state.pendingSync == .complete && state.selectedTaskIDs.isEmpty {
                    state.isCompleted = false
                    state.step = state.morningWindowMin == nil ? .morningWindow : .tasks
                    state.pendingSync = .update
                    defaults.set(SyncOperation.update.rawValue, forKey: state.storageKey(pendingSyncKey))
                    defaults.set(false, forKey: state.storageKey(completedKey))
                }
                state.alarm = .restored(from: draft.alarm)
                state.appBlocking = .restored(from: draft.distractingApps.first)
                
            } catch {
                state.persistenceErrorMessage = "Could not restore your setup. Please start again."
            }
            return state
        }
    }

    // MARK: - Actions

    enum Action: Equatable {
        // Lifecycle
        case task

        // Questions
        case singleAnswerSelected(String)
        case timeAnswerSelected(Date)

        // Morning app lock
        case morningWindowSelected(Int)

        // Wake-up tasks
        case tasksRequested
        case tasksLoaded([ServerTask])
        case tasksFailed(String)
        case taskToggled(WakeUpTask.ID)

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
        case authenticationRequired

        // Parent communication
        case delegate(Delegate)

        enum Delegate: Equatable {
            case completed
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

        case let .timeAnswerSelected(date):
            state.answers[state.question.id] = .time(date)
            return .none

        // Morning app lock

        case let .morningWindowSelected(minutes):
            guard !state.isCompleted, MorningLockDuration(rawValue: minutes) != nil else { return .none }
            state.morningWindowMin = minutes
            return .none

        // Wake-up tasks

        case .tasksRequested:
            guard !state.isLoadingTasks, !state.hasLoadedTasks else { return .none }
            return loadTasks(&state)

        case let .tasksLoaded(tasks):
            state.isLoadingTasks = false
            state.hasLoadedTasks = true
            state.tasksErrorMessage = nil
            state.tasks = tasks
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
            state.step = .apps
            return .none

        case .appBlocking(.delegate(.skipped)):
            guard !state.isCompleted else { return .none }
            state.isNavigatingBack = false
            state.step = .morningWindow
            return .none

        // Navigation

        case .nextTapped:
            guard canNavigate else { return .none }
            state.isNavigatingBack = false
            switch state.step {
            case .questions where state.questionIndex < Question.all.count - 1:
                state.questionIndex += 1
            case .questions:
                // Start the alarm at the workday wake-up time, unless the alarm was already set.
                if !state.alarm.hasInitializedTime, case let .time(date) = state.answers[Question.wakeTimeID] {
                    state.alarm.alarm.time = date
                    state.alarm.hasInitializedTime = true
                }
                state.step = .alarm
            case .alarm:
                return .send(.alarm(.saveTapped))
            case .apps:
                guard state.appBlocking.authorizationStatus == .authorized,
                      state.appBlocking.errorMessage == nil else { return .none }
                state.step = .morningWindow
            case .morningWindow:
                // Continuing confirms the dial's initial 30-minute choice too.
                if state.morningWindowMin == nil { state.morningWindowMin = MorningLockDuration.thirty.rawValue }
                state.step = .tasks
            case .tasks:
                guard !state.selectedTaskIDs.isEmpty else { return .none }
                state.step = .summary
            case .summary:
                break
            }
            return .none

        case .backTapped:
            guard canNavigate, state.currentStep > 0 else { return .none }
            state.isNavigatingBack = true
            switch state.step {
            case .questions: state.questionIndex -= 1
            case .alarm: state.step = .questions
            case .apps: state.step = .alarm
            case .morningWindow: state.step = .apps
            case .tasks: state.step = .morningWindow
            case .summary: state.step = .tasks
            }
            return .none

        case let .editTapped(target):
            guard canNavigate, target != state.step else { return .none }
            state.isNavigatingBack = true
            state.step = target
            return .none

        case .finishTapped:
            guard canNavigate, state.step == .summary else { return .none }
            guard let minutes = state.morningWindowMin, MorningLockDuration(rawValue: minutes) != nil else {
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

        case .authenticationRequired:
            // An invalid token is not a connectivity failure: keep the draft, but don't retry or log out.
            return .none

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
                await send(.tasksLoaded(try await tasksAPI.list()))
            } catch is CancellationError {
                return
            } catch {
                await send(.tasksFailed("Could not load tasks. Please try again."))
            }
        }
        .cancellable(id: CancelID.tasks, cancelInFlight: true)
    }

    // MARK: - Local persistence

    private func saveDraft(_ state: inout State) -> Bool {
        do {
            defaults.set(try JSONEncoder().encode(state.draft), forKey: state.storageKey(Self.draftKey))
            state.persistenceErrorMessage = nil
            return true
        } catch {
            state.persistenceErrorMessage = "Could not save your progress: \(error.localizedDescription)"
            return false
        }
    }

    // MARK: - Backend synchronization

    private func queueSync(_ operation: SyncOperation, _ state: inout State) -> Effect<Action> {
        if state.pendingSync != .complete {
            state.pendingSync = operation
        }
        defaults.set(state.pendingSync?.rawValue, forKey: state.storageKey(Self.pendingSyncKey))
        return sync(&state)
    }

    /// Uploads the latest draft. A newer upload cancels the one in flight, so the response
    /// that arrives always describes the current draft.
    private func sync(_ state: inout State) -> Effect<Action> {
        guard state.isConnected, let operation = state.pendingSync else {
            return .cancel(id: CancelID.sync)
        }
        let body = OnboardingRequest(answers: state.answers, currentStep: state.currentStep)
        let minutes = state.morningWindowMin
        let selectedSlugs = state.selectedTaskIDs
        let cachedCatalogue = state.tasks
        let poolWasSaved = defaults.bool(forKey: state.storageKey(Self.poolSyncedKey))
        return .merge(
            .cancel(id: CancelID.retry),
            .run { send in
                do {
                    if operation == .complete {
                        guard let minutes, MorningLockDuration(rawValue: minutes) != nil else {
                            await send(.syncFailed)
                            return
                        }
                        _ = try await userAPI.updateUser(UpdateUserRequest(morningWindowMin: minutes))
                        try Task.checkCancellation()
                        if !poolWasSaved {
                            var catalogue = cachedCatalogue
                            if !selectedSlugs.isSubset(of: Set(catalogue.map(\.slug))) {
                                catalogue = try await tasksAPI.list()
                            }
                            let selected = catalogue.filter { selectedSlugs.contains($0.slug) }
                            guard !selected.isEmpty, Set(selected.map(\.slug)) == selectedSlugs else {
                                throw APIClient.Failure.invalidResponse
                            }
                            _ = try await tasksAPI.updatePool(UpdateTaskPoolRequest(taskIds: selected.map(\.id).sorted()))
                            // Once saved, completion retries must not overwrite later pool edits.
                            await send(.poolSelectionSaved)
                        }
                        try Task.checkCancellation()
                    }
                    try await onboardingAPI.save(operation, body)
                    await send(.syncSucceeded(operation))
                } catch is CancellationError {
                    return
                } catch APIClient.Failure.unauthorized {
                    await send(.authenticationRequired)
                } catch {
                    await send(.syncFailed)
                }
            }
                .cancellable(id: CancelID.sync, cancelInFlight: true)
        )
    }
}
