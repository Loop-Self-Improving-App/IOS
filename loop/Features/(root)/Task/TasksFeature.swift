import ComposableArchitecture

/// The catalogue and the signed-in user's selected morning-task pool.
@Reducer
struct TasksFeature {
    @ObservableState
    struct State: Equatable {
        var tasks: [ServerTask] = []
        var pool: [ServerTask] = []
        var presentedTask: ServerTask?
        var isLoading = false
        var hasLoaded = false
        var isSavingPool = false
        var errorMessage: String?
        var poolErrorMessage: String?

        var selectedTaskIDs: Set<Int> { Set(pool.map(\.id)) }
    }

    enum Action: Equatable {
        case task
        case refreshPulled
        case retryTapped
        case tasksLoaded([ServerTask], pool: [ServerTask])
        case loadFailed(String)
        case taskPresented(ServerTask?)
        case togglePoolMembership(Int)
        case poolUpdated([ServerTask])
        case poolUpdateFailed
        case delegate(Delegate)

        enum Delegate: Equatable { case unauthorized }
    }

    nonisolated enum CancelID: Hashable { case load, savePool }

    static let loadFailedMessage = "Could not load tasks. Please try again."
    static let poolUpdateFailedMessage = "Could not update your tasks. Please try again."

    @Dependency(TasksAPI.self) var tasksAPI

    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .task:
                guard !state.hasLoaded, !state.isLoading, !state.isSavingPool else { return .none }
                return load(&state)

            case .refreshPulled, .retryTapped:
                guard !state.isSavingPool else { return .none }
                return load(&state)

            case let .tasksLoaded(tasks, pool):
                state.isLoading = false
                state.hasLoaded = true
                state.errorMessage = nil
                state.pool = pool
                let selectedIDs = Set(pool.map(\.id))
                // Keep selected inactive tasks visible so the user can still remove them.
                state.tasks = tasks.filter { $0.isActive || selectedIDs.contains($0.id) }
                    .sorted {
                        $0.sortOrder == $1.sortOrder ? $0.id < $1.id : $0.sortOrder < $1.sortOrder
                    }
                return .none

            case let .loadFailed(message):
                state.isLoading = false
                state.errorMessage = message
                return .none

            case let .taskPresented(task):
                guard task == nil || (!state.isLoading && !state.isSavingPool) else { return .none }
                state.presentedTask = task
                if task != nil { state.poolErrorMessage = nil }
                return .none

            case let .togglePoolMembership(id):
                guard state.hasLoaded, !state.isLoading, !state.isSavingPool,
                      state.tasks.contains(where: { $0.id == id })
                else { return .none }
                var ids = state.selectedTaskIDs
                if ids.contains(id) {
                    guard ids.count > 1 else {
                        state.poolErrorMessage = "Keep at least one task selected."
                        return .none
                    }
                    ids.remove(id)
                } else {
                    ids.insert(id)
                }
                state.isSavingPool = true
                state.poolErrorMessage = nil
                let request = UpdateTaskPoolRequest(taskIds: ids.sorted())
                return .run { [tasksAPI] send in
                    do {
                        try await send(.poolUpdated(await tasksAPI.updatePool(request)))
                    } catch is CancellationError {
                        return
                    } catch APIClient.Failure.unauthorized {
                        await send(.delegate(.unauthorized))
                    } catch {
                        await send(.poolUpdateFailed)
                    }
                }
                .cancellable(id: CancelID.savePool, cancelInFlight: true)

            case let .poolUpdated(pool):
                state.pool = pool
                state.isSavingPool = false
                state.poolErrorMessage = nil
                state.presentedTask = nil
                let selectedIDs = Set(pool.map(\.id))
                state.tasks.removeAll { !$0.isActive && !selectedIDs.contains($0.id) }
                return .none

            case .poolUpdateFailed:
                state.isSavingPool = false
                state.poolErrorMessage = Self.poolUpdateFailedMessage
                return .none

            case .delegate:
                state.isLoading = false
                state.isSavingPool = false
                return .none
            }
        }
    }

    private func load(_ state: inout State) -> Effect<Action> {
        state.isLoading = true
        state.errorMessage = nil
        return .run { [tasksAPI] send in
            do {
                async let catalogue = tasksAPI.list()
                async let pool = tasksAPI.getPool()
                let result = try await (catalogue, pool)
                await send(.tasksLoaded(result.0, pool: result.1))
            } catch is CancellationError {
                return
            } catch APIClient.Failure.unauthorized {
                await send(.delegate(.unauthorized))
            } catch {
                await send(.loadFailed(Self.loadFailedMessage))
            }
        }
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }
}
