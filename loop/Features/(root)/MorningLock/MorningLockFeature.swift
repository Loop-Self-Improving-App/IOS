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
        /// Saved on the phone, so a restart doesn't lose the lock. Set means locked.
        @Shared(.appStorage("morning-lock-ends-at")) var endsAt: Date?
        @Shared(.appStorage("morning-lock-started-at")) var startedAt: Date?
        /// 0 when whole categories are locked, since those can't be counted.
        @Shared(.appStorage("morning-lock-app-count")) var appCount = 0
        var isUnlocking = false
        var errorMessage: String?
    }
    
    enum Action: Equatable {
        case lock(AppSelection, MorningLockDuration)
        case lockFailed
        
        case emergencyUnlockTapped
        
        case unlocked
        case unlockFailed
    }
    
    @Dependency(AppBlockingClient.self) var appBlockingClient
    @Dependency(\.date.now) var now
    
    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
                
            case let .lock(selection, duration):
                
                guard state.endsAt == nil else { return .none }
                
                let startedAt = now
                let endsAt = startedAt.addingTimeInterval(TimeInterval(duration.rawValue * 60))
                
                state.errorMessage = nil
                state.$startedAt.withLock { $0 = startedAt }
                state.$appCount.withLock { $0 = selection.appCount }
                state.$endsAt.withLock { $0 = endsAt }
                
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
                
            case .emergencyUnlockTapped:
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
                return .none
                
            case .unlockFailed:
                state.isUnlocking = false
                state.errorMessage = "Could not unlock your apps. Please try again."
                return .none
            }
        }
    }
}
