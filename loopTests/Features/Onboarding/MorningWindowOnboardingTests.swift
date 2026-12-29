import ComposableArchitecture
import Foundation
@testable import loop
import Testing

@MainActor
struct MorningWindowOnboardingTests {
    @Test(arguments: MorningLockDuration.allCases)
    func selectionSurvivesNavigationAndRelaunch(duration: MorningLockDuration) async throws {
        let defaults = try #require(UserDefaults(suiteName: "loop.morning-window.\(UUID())"))
        let store = TestStore(
            initialState: OnboardingFeature.State(step: .morningWindow, isConnected: false)
        ) {
            OnboardingFeature()
        } withDependencies: {
            $0.defaultAppStorage = defaults
        }
        await store.send(.morningWindowSelected(duration)) { $0.morningWindowMin = duration }
        await store.send(.nextTapped) {
            $0.step = .tasks
            $0.pendingSync = .update
        }
        await store.send(.backTapped) {
            $0.step = .morningWindow
            $0.isNavigatingBack = true
        }
        #expect(OnboardingFeature.State.restored(from: defaults).morningWindowMin == duration)
    }

    @Test func finishRequiresAChoice() async throws {
        let defaults = try #require(UserDefaults(suiteName: "loop.morning-window.\(UUID())"))
        let store = TestStore(initialState: OnboardingFeature.State(
            step: .summary,
            isConnected: false
        )) {
            OnboardingFeature()
        } withDependencies: {
            $0.defaultAppStorage = defaults
        }
        await store.send(.finishTapped) { $0.step = .morningWindow }
        #expect(!store.state.isCompleted)
    }
}
