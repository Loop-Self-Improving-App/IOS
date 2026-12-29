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
    
    @State private var isUnlockPresented = false

    private var endsAt: Date { store.endsAt ?? .now }
    private var endTime: String { endsAt.formatted(date: .omitted, time: .shortened) }

    private var title: String {
        switch store.appCount {
        case 0: "Your apps are locked"
        case 1: "1 app is locked"
        default: "\(store.appCount) apps are locked"
        }
    }
    
    private var taskName: String { store.tasks.today?.name ?? "your wake-up task" }


    var body: some View {
        Group {
            if let task = store.scope(state: \.activeTask, action: \.activeTask) {
                MorningTaskView(store: task, errorMessage: store.errorMessage) {
                    isUnlockPresented = true
                }
            } else {
                lockScreen
            }
        }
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
            // Only the timer works for now. Steps, squats and puzzles come later.
            isPrimaryEnabled: store.tasks.today?.verificationType == "timer",
            secondaryColor: .danger,
            primaryAction: { store.send(.startTaskTapped) },
            secondaryAction: { isUnlockPresented = true }
        ) {
            LockCountdown(startedAt: store.startedAt ?? .now, endsAt: endsAt)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .background(.backgroundPrimary)
    }
}

/// The time left, as a ring that empties. Sized for the 402pt wide phone mock-up.
private struct LockCountdown: View {
    let startedAt: Date
    let endsAt: Date

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = max(0, endsAt.timeIntervalSince(context.date))
            let total = max(1, endsAt.timeIntervalSince(startedAt))

            VStack(spacing: Spacing.xl) {
                ZStack {
                    Circle()
                        .stroke(.surfaceInput, lineWidth: 16)
                    Circle()
                        .trim(from: 0, to: min(1, left / total))
                        .stroke(.controlTint, lineWidth: 16)
                        .rotationEffect(.degrees(-90))
                    Image("IconAppLockedApps")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 72, height: 72)
                }
                .frame(width: 190, height: 190)

                Text("\(Int((left / 60).rounded(.up))) min left")
                    .font(.system(size: 40, weight: .bold))
                    .monospacedDigit()

                Text("Apps unlock at \(endsAt.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 16))
                    .foregroundStyle(.textTertiary)
            }
        }
        .padding(.top, 260)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

#Preview {
    var state = MorningLockFeature.State()
    state.$endsAt = Shared<Date?>(value: Date.now.addingTimeInterval(21 * 60))
    state.$startedAt = Shared<Date?>(value: Date.now.addingTimeInterval(-9 * 60))
    state.$appCount = Shared(value: 5)
    return MorningLockView(store: Store(initialState: state) { MorningLockFeature() })
}
