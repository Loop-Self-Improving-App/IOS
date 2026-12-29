import ComposableArchitecture
import Foundation

/// Uploading the draft to the server.
extension OnboardingFeature {
    func queueSync(_ operation: SyncOperation, _ state: inout State) -> Effect<Action> {
        if state.pendingSync != .complete {
            state.pendingSync = operation
        }
        defaults.set(state.pendingSync?.rawValue, forKey: state.storageKey(Self.pendingSyncKey))
        return sync(&state)
    }

    /// Uploads the latest draft. A newer upload cancels the one in flight, so the response
    /// that arrives always describes the current draft.
    func sync(_ state: inout State) -> Effect<Action> {
        guard state.isConnected, let operation = state.pendingSync else {
            return .cancel(id: CancelID.sync)
        }
        let body = OnboardingRequest(answers: state.answers, currentStep: state.currentStep)
        let morningWindow = state.morningWindowMin
        let selectedSlugs = state.selectedTaskIDs
        let cachedCatalogue = state.tasks
        let poolWasSaved = defaults.bool(forKey: state.storageKey(Self.poolSyncedKey))

        return .merge(
            .cancel(id: CancelID.retry),
            .run { send in
                do {
                    if operation == .complete {
                        if let morningWindow {
                            _ = try await userAPI
                                .updateUser(UpdateUserRequest(morningWindowMin: morningWindow
                                        .rawValue))
                            try Task.checkCancellation()
                        }
                        if !poolWasSaved {
                            try await savePool(selectedSlugs, cachedCatalogue: cachedCatalogue)
                            await send(.poolSelectionSaved)
                        }
                        try Task.checkCancellation()
                    }
                    try await onboardingAPI.save(operation, body)
                    await send(.syncSucceeded(operation))
                } catch is CancellationError {
                    return
                } catch APIClient.Failure.unauthorized {
                    await send(.delegate(.unauthorized))
                } catch let APIClient.Failure.httpStatus(status) where status < 500 {
                    // The server rejected the draft, so sending the same one again cannot succeed.
                    return
                } catch {
                    await send(.syncFailed)
                }
            }
            .cancellable(id: CancelID.sync, cancelInFlight: true)
        )
    }

    private func savePool(_ selectedSlugs: Set<String>,
                          cachedCatalogue: [ServerTask]) async throws
    {
        var catalogue = cachedCatalogue

        if !selectedSlugs.isSubset(of: Set(catalogue.map(\.slug))) {
            catalogue = try await tasksAPI.list()
        }

        let selected = catalogue.filter { selectedSlugs.contains($0.slug) }

        guard !selected.isEmpty, Set(selected.map(\.slug)) == selectedSlugs else {
            throw APIClient.Failure.invalidResponse
        }

        _ = try await tasksAPI
            .updatePool(UpdateTaskPoolRequest(taskIds: selected.map(\.id).sorted()))
    }
}
