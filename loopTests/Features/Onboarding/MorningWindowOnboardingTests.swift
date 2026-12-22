import ComposableArchitecture
import Foundation
import Testing
@testable import loop

@MainActor
struct MorningWindowOnboardingTests {
    @Test(arguments: [30, 45, 60])
    func selectionSurvivesNavigationAndRelaunch(minutes: Int) async throws {
        let defaults = try #require(UserDefaults(suiteName: "loop.morning-window.\(UUID())"))
        let store = TestStore(initialState: OnboardingFeature.State(step: .morningWindow, isConnected: false)) {
            OnboardingFeature()
        } withDependencies: { $0.defaultAppStorage = defaults }
        await store.send(.morningWindowSelected(minutes)) { $0.morningWindowMin = minutes }
        await store.send(.nextTapped) {
            $0.step = .tasks
            $0.pendingSync = .update
        }
        await store.send(.backTapped) {
            $0.step = .morningWindow
            $0.isNavigatingBack = true
        }
        #expect(OnboardingFeature.State.restored(from: defaults).morningWindowMin == minutes)
    }

    @Test func unsupportedDurationIsIgnoredAndFinishRequiresAChoice() async throws {
        let defaults = try #require(UserDefaults(suiteName: "loop.morning-window.\(UUID())"))
        let store = TestStore(initialState: OnboardingFeature.State(step: .summary, isConnected: false)) {
            OnboardingFeature()
        } withDependencies: { $0.defaultAppStorage = defaults }
        await store.send(.morningWindowSelected(15))
        await store.send(.finishTapped) { $0.step = .morningWindow }
        #expect(!store.state.isCompleted)
    }

    @Test func olderDraftsReturnToTheNewRequiredStep() throws {
        let defaults = try #require(UserDefaults(suiteName: "loop.morning-window.\(UUID())"))
        // Missing optional fields must keep existing persisted drafts readable.
        defaults.set(Data(#"{"step":"summary","questionIndex":0,"answers":{},"distractingApps":[],"taskIDs":[]}"#.utf8), forKey: OnboardingFeature.draftKey)
        defaults.set(true, forKey: OnboardingFeature.completedKey)
        defaults.set("complete", forKey: OnboardingFeature.pendingSyncKey)
        let restored = OnboardingFeature.State.restored(from: defaults, isCompleted: false)
        #expect(restored.step == .morningWindow)
        #expect(restored.morningWindowMin == nil)
        #expect(!restored.isCompleted)
        #expect(restored.pendingSync == .update)
    }
}
