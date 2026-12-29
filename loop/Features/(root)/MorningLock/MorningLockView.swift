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

    /// The task is done and the apps are free.
    private var isUnlocked: Bool { store.activeTask?.isFinished == true && store.endsAt == nil }

    var body: some View {
        ZStack {
            if store.endsAt != nil {
                lockScreen
                    .accessibilityHidden(store.activeTask != nil)
                    .transition(.opacity)
            }

            orangeFill

            if isUnlocked {
                UnlockedView().transition(.blurReplace)
            } else if let task = store.scope(state: \.activeTask, action: \.activeTask) {
                MorningTaskView(store: task, errorMessage: store.errorMessage) {
                    isUnlockPresented = true
                }
                // Waits a moment, so the orange is there before the task.
                .transition(
                    BlurReplaceTransition(configuration: .downUp)
                        .animation(.smooth(duration: 0.4).delay(0.15))
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.backgroundPrimary)
        .animation(.smooth(duration: 0.5), value: store.activeTask == nil)
        .animation(.smooth(duration: 0.5), value: isUnlocked)
        .alert("Unlock your apps?", isPresented: $isUnlockPresented) {
            Button("Unlock", role: .destructive) { store.send(.emergencyUnlockTapped) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This ends your morning lock without finishing your task.")
        }
    }

    /// Grows from the middle over the lock screen until it fills everything.
    private var orangeFill: some View {
        GeometryReader { geometry in
            let isFull = store.activeTask != nil
            let diameter = hypot(geometry.size.width, geometry.size.height)
            Circle()
                .fill(.taskBackground)
                .frame(width: diameter, height: diameter)
                .scaleEffect(isFull || reduceMotion ? 1 : 0.001)
                .opacity(isFull || !reduceMotion ? 1 : 0)
                .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
                .allowsHitTesting(isFull)
        }
        .ignoresSafeArea()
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
