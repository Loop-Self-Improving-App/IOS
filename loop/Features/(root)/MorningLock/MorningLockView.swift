//
//  MorningLockView.swift
//  loop
//
//  Created by Aleksander Ivanov on 29/12/2026.
//
import ComposableArchitecture
import SwiftUI

/// Covers the app while the chosen apps are locked.
struct MorningLockView: View {
    let store: StoreOf<MorningLockFeature>
    
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isUnlockPresented = false

    private var endsAt: Date { store.endsAt ?? .now }
    private var endTime: String { endsAt.formatted(date: .omitted, time: .shortened) }

    private var title: String {
        switch store.appCount {
        case 0: "Apps are locked"
        case 1: "1 app is locked"
        default: "\(store.appCount) apps are locked"
        }
    }
    
    private var taskName: String { store.tasks.today?.name ?? "your wake-up task" }


    var body: some View {
        ZStack {
            if let task = store.scope(state: \.activeTask, action: \.activeTask) {
                MorningTaskView(store: task, errorMessage: store.errorMessage) {
                    isUnlockPresented = true
                }
                .transition(SlideTransition(reduceMotion: reduceMotion))
            } else if store.endsAt != nil {
                lockScreen
                    .transition(SlideTransition(reduceMotion: reduceMotion))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(store.activeTask == nil ? Color.backgroundPrimary : .taskBackground)
        .animation(.smooth(duration: 0.3), value: store.activeTask == nil)
        .alert("Unlock your apps?", isPresented: $isUnlockPresented) {
            Button("Unlock", role: .destructive) { store.send(.emergencyUnlockTapped) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This ends your morning lock without finishing your task.")
        }
    }

    private var lockScreen: some View {
        PermissionScreen(
            title: title,
            description: store.errorMessage
                ?? "Finish \(taskName) to unlock them, or wait until \(endTime).",
            primaryTitle: "Start task",
            secondaryTitle: "Emergency unlock",
            // Steps and squats come later.
            isPrimaryEnabled: [.timer, .puzzles].contains(store.tasks.today?.kind),
            secondaryColor: .danger,
            primaryAction: { store.send(.startTaskTapped) },
            secondaryAction: { isUnlockPresented = true }
        ) {
            LockCountdown(startedAt: store.startedAt ?? .now, endsAt: endsAt)
        }
    }
}

#Preview {
    var state = MorningLockFeature.State()
    state.$endsAt = Shared<Date?>(value: Date.now.addingTimeInterval(21 * 60))
    state.$startedAt = Shared<Date?>(value: Date.now.addingTimeInterval(-9 * 60))
    state.$appCount = Shared(value: 5)
    return MorningLockView(store: Store(initialState: state) { MorningLockFeature() })
}
