//
//  MorningLockFeature.swift
//  loop
//
//  Created by Aleksander Ivanov on 29/12/2026.
//
import ComposableArchitecture
import Foundation

@Reducer
struct MorningLockFeature {
    @ObservableState
    struct State: Equatable {
        @Shared(.morningTasks) var tasks
        @Shared(.appStorage("morning-lock-ends-at")) var endsAt: Date?
        @Shared(.appStorage("morning-lock-started-at")) var startedAt: Date?
        @Shared(.appStorage("morning-lock-app-count")) var appCount = 0
        
        var isUnlocking = false
        var errorMessage: String?
        var activeTask: MorningTaskFeature.State?
        /// Keeps the screen up for a moment to show that the apps are unlocked.
        var showsUnlocked = false

        var isPresented: Bool { endsAt != nil || showsUnlocked }
    }
    
    enum Action: Equatable {
        case lock(AppSelection, MorningLockDuration)
        case lockFailed
        
        case emergencyUnlockTapped
        
        case unlocked
        case unlockFailed
        case unlockedShown

        case startTaskTapped
        case activeTask(MorningTaskFeature.Action)
    }
    
    @Dependency(AppBlockingClient.self) var appBlockingClient
    @Dependency(\.date.now) var now
    @Dependency(\.continuousClock) var clock
    
    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
                
            case let .lock(selection, duration):
                
                guard state.endsAt == nil else { return .none }
                
                let startedAt = now
                let endsAt = startedAt.addingTimeInterval(TimeInterval(duration.rawValue * 60))
                
                state.errorMessage = nil
                state.activeTask = nil
                state.showsUnlocked = false
                state.$startedAt.withLock { $0 = startedAt }
                state.$appCount.withLock { $0 = selection.appCount }
                state.$endsAt.withLock { $0 = endsAt }
                state.$tasks.withLock { $0.today = $0.pool.filter(\.isActive).randomElement()}
                
                return .run { send in
                    do {
                        try await appBlockingClient.lock(selection)
                    } catch {
                        await send(.lockFailed)
                    }
                }
                    
            case .lockFailed:
                state.$endsAt.withLock { $0 = nil }
                state.errorMessage = "Could not lock your apps."
                return .none
                
            case .emergencyUnlockTapped, .activeTask(.finished):
                guard state.endsAt != nil, !state.isUnlocking else { return .none }
                
                state.isUnlocking = true
                state.errorMessage = nil
                
                return .run { send in
                    do {
                        try await appBlockingClient.unlock()
                        await send(.unlocked)
                    }
                    catch {
                        await send(.unlockFailed)
                    }
                }
            case .unlocked:
                state.isUnlocking = false
                state.$endsAt.withLock { $0 = nil }
                // The task stays until the next lock, so it doesn't vanish while the screen fades.
                guard state.activeTask?.isFinished == true else { return .none }
                state.showsUnlocked = true
                return .run { [clock] send in
                    try await clock.sleep(for: .seconds(2))
                    await send(.unlockedShown)
                }

            case .unlockedShown:
                state.showsUnlocked = false
                return .none
                
            case .unlockFailed:
                state.isUnlocking = false
                state.errorMessage = "Could not unlock your apps. Please try again."
                return .none
                
            case .startTaskTapped:
                guard let task = state.tasks.today else { return .none }
                state.activeTask = MorningTaskFeature.State(task: task)
                return .none
                
            case .activeTask:
                return .none
            }
        }
        .ifLet(\.activeTask, action: \.activeTask) { MorningTaskFeature() }
    }
}
