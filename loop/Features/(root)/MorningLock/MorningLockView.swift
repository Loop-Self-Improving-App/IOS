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
    @Namespace private var orange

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

            orangeFill.zIndex(store.showsSummary ? 1 : 0)

            if isUnlocked, store.showsSummary {
                SummaryPromptView(
                    startedAt: store.startedAt ?? .now,
                    unlockedAt: store.unlockedAt ?? .now,
                    taskName: store.activeTask?.task.name ?? "",
                    buttonNamespace: orange
                ) { store.send(.summaryClosed) }
                    // It is already there when the orange shrinks away.
                    .transition(.identity)
            } else if isUnlocked {
                UnlockedView()
                    .transition(BlurReplaceTransition(configuration: .downUp)
                        .animation(.smooth(duration: 0.3)))
                    .zIndex(2)
            } else if let task = store.scope(state: \.activeTask, action: \.activeTask) {
                MorningTaskView(store: task, errorMessage: store.errorMessage) {
                    isUnlockPresented = true
                }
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
        // The orange is a dot by now, and drops into the button.
        .animation(
            .spring(response: 0.45, dampingFraction: 0.8).delay(0.25), value: store.showsSummary
        )
        .task(id: store.endsAt) { await store.send(.lockShown).finish() }
        .alert("Unlock your apps?", isPresented: $isUnlockPresented) {
            Button("Unlock", role: .destructive) { store.send(.emergencyUnlockTapped) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This ends your morning lock without finishing your task.")
        }
    }

    /// Grows from the middle until it fills everything. Before the summary it shrinks into a dot
    /// that drops into the button.
    private var orangeFill: some View {
        GeometryReader { geometry in
            let isFull = store.activeTask != nil
            let isDot = store.showsSummary && !reduceMotion
            let diameter = hypot(geometry.size.width, geometry.size.height)
            ZStack {
                Color.clear.matchedGeometryEffect(id: "screen", in: orange)
                Circle()
                    .fill(.taskBackground)
                    .frame(width: diameter, height: diameter)
                    .animation(isDot ? .spring(response: 0.4, dampingFraction: 0.85)
                        : .smooth(duration: 0.5))
                    {
                        $0.scaleEffect(isDot ? 28 / diameter : isFull || reduceMotion ? 1 : 0.001)
                    }
                    .animation(.smooth(duration: 0.15).delay(isDot ? 0.6 : 0)) {
                        $0.opacity(!store.showsSummary && (isFull || !reduceMotion) ? 1 : 0)
                    }
                    .matchedGeometryEffect(
                        id: isDot ? "button" : "screen", in: orange,
                        properties: .position, isSource: false
                    )
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .allowsHitTesting(isFull && !store.showsSummary)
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
