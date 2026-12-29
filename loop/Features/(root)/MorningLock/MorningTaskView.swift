import ComposableArchitecture
import SwiftUI
import UIKit

/// The wake-up task that unlocks the apps.
struct MorningTaskView: View {
    let store: StoreOf<MorningTaskFeature>
    var errorMessage: String?
    let emergencyUnlock: () -> Void

    @Environment(\.scenePhase) private var scenePhase

    private var target: Int { store.task.defaultTarget }

    private var targetText: String {
        Duration.seconds(target)
            .formatted(.units(allowed: [.minutes, .seconds], width: .abbreviated))
    }

    private var timeLeft: String {
        Duration.seconds(target - store.progress).formatted(.time(pattern: .minuteSecond))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            HStack(spacing: Spacing.lg) {
                Text("\(store.task.name) \(targetText) to unlock your apps")
                    .font(.title2.bold())
                    .frame(maxWidth: .infinity, alignment: .leading)
                TaskArtwork(task: store.task)
                    .frame(width: 36, height: 36)
                    .padding(14)
                    .background(.white.opacity(0.5), in: .circle)
            }

            TaskBars(progress: store.progress, target: target)
                .frame(height: 180)

            Text(timeLeft)
                .font(.system(size: 44, weight: .bold))
                .monospacedDigit()

            if let errorMessage {
                Text(errorMessage).font(.callout)
            }

            Spacer()

            Button("Emergency unlock", action: emergencyUnlock)
                .buttonStyle(.app(.ghost, foreground: .black))
        }
        .padding(.horizontal, Spacing.xxl)
        .padding(.top, Spacing.xxxl)
        .foregroundStyle(.black)
        .background(.taskBackground)
        .task(id: scenePhase) {
            if scenePhase == .active { await store.send(.startTimer).finish() }
        }
        // Keeps the screen on, since nobody touches the phone while stretching.
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

private struct TaskBars: View {
    let progress: Int
    let target: Int

    private let count = 12

    var body: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(0 ..< count, id: \.self) { index in
                Rectangle()
                    .fill(index < progress * count / max(1, target) ? Color.black : .taskSurface)
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    let task = ServerTask(
        id: 5, slug: "stretch", name: "Stretch", summary: "2 minutes", description: "",
        assetKey: "TaskWalk.png", verificationType: "timer", defaultTarget: 120,
        targetUnit: "seconds", isActive: true, sortOrder: 5, createdAt: .now
    )
    MorningTaskView(
        store: Store(initialState: MorningTaskFeature.State(task: task, progress: 43)) {
            MorningTaskFeature()
        },
        emergencyUnlock: {}
    )
}
