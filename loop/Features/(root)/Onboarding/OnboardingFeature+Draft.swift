import Foundation

/// Saving the draft on the device, and restoring it.
extension OnboardingFeature {
    func saveDraft(_ state: inout State) -> Bool {
        do {
            try defaults.set(
                JSONEncoder().encode(state.draft),
                forKey: state.storageKey(Self.draftKey)
            )
            state.persistenceErrorMessage = nil
            return true
        } catch {
            state.persistenceErrorMessage = "Could not save your progress: \(error.localizedDescription)"
            return false
        }
    }
}

extension OnboardingFeature.State {
    var draft: OnboardingDraft {
        OnboardingDraft(
            step: step,
            questionIndex: questionIndex,
            answers: answers,
            alarm: alarm.alarm,
            taskIDs: selectedTaskIDs,
            morningWindowMin: morningWindowMin
        )
    }

    func storageKey(_ key: String) -> String {
        userID.map { "user.\($0).\(key)" } ?? key
    }

    /// Restores a user's saved draft. A flow completed on this device stays completed
    /// while its completion is still waiting to reach the server.
    static func restored(
        from defaults: UserDefaults,
        userID: Int? = nil,
        isCompleted: Bool? = nil,
        morningWindowMin: Int? = nil
    ) -> Self {
        var state = Self(userID: userID)

        state.morningWindowMin = morningWindowMin
            .flatMap(MorningLockDuration.init(rawValue:))
        state.pendingSync = defaults
            .string(forKey: state.storageKey(OnboardingFeature.pendingSyncKey))
            .flatMap(OnboardingFeature.SyncOperation.init)

        let completedLocally = defaults
            .bool(forKey: state.storageKey(OnboardingFeature.completedKey))

        state.isCompleted =
            (isCompleted ?? completedLocally) ||
            (completedLocally && state.pendingSync == .complete)

        // Saved apart from the draft, which is deleted once onboarding is uploaded.
        state.appBlocking = .restored(
            from: defaults
                .data(forKey: state.storageKey(OnboardingFeature.appsKey))
                .map(AppSelection.init(encodedSelection:))
        )

        guard !state.isCompleted || state.pendingSync != nil,
              let data = defaults
                  .data(forKey: state.storageKey(OnboardingFeature.draftKey))
        else { return state }

        do {
            let draft = try JSONDecoder()
                .decode(OnboardingDraft.self, from: data)

            state.step = draft.step
            state.questionIndex = min(max(draft.questionIndex, 0), Question.all.count - 1)
            state.answers = draft.answers
            state.selectedTaskIDs = draft.taskIDs
            state.morningWindowMin = draft.morningWindowMin ?? state.morningWindowMin
            state.alarm = .restored(from: draft.alarm)
        } catch {
            state.persistenceErrorMessage = "Could not restore your setup. Please start again."
        }
        return state
    }
}
