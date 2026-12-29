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

    private var title: String {
        switch store.task.kind {
        case .timer: "\(store.task.name) \(targetText) to unlock your apps"
        case .steps: "Walk \(target) steps to unlock your apps"
        case .squats: "Do \(target) squats to unlock your apps"
        case .puzzles: "Solve \(target) puzzles to unlock your apps"
        case nil: store.task.name
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxl) {
            HStack(spacing: Spacing.lg) {
                Text(title)
                    .font(.title.bold())
                    .lineLimit(2)
                    .minimumScaleFactor(0.6) // Keeps two lines on small iPhones.
                    .frame(maxWidth: .infinity, alignment: .leading)
                TaskArtwork(task: store.task)
                    .frame(width: 40, height: 40)
                    .padding(Spacing.lg)
                    .glassEffect(.regular.tint(.white.opacity(0.4)), in: .circle)
            }

            content

            if let errorMessage {
                Text(errorMessage).font(.callout)
            }

            Spacer()

            Button("Emergency unlock", action: emergencyUnlock)
                .buttonStyle(.app(.ghost, foreground: .black))
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.top, Spacing.xxxl)
        .foregroundStyle(.black)
        // The screen is orange in dark mode too, so its glass always uses the light look.
        .environment(\.colorScheme, .light)
        .task(id: scenePhase) {
            if scenePhase == .active { await store.send(.start).finish() }
        }
        // Keeps the screen on, since nobody touches the phone while stretching.
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    /// Each kind of task has its own view.
    @ViewBuilder private var content: some View {
        switch store.task.kind {
        case .timer:
            TaskBars(progress: store.progress, target: target)
                .frame(height: 200)
            Text(timeLeft)
                .font(.system(size: 52, weight: .semibold))
                .monospacedDigit()
                .contentTransition(.numericText(countsDown: true))
                .animation(.smooth(duration: 0.3), value: store.progress)
        case .puzzles:
            PuzzleView(store: store)
        case .steps, .squats, nil:
            EmptyView()
        }
    }
}

#Preview("Stretch") {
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
    .background(.taskBackground)
}

#Preview("Puzzles") {
    let task = ServerTask(
        id: 4, slug: "mental", name: "Mental Start", summary: "5 puzzles", description: "",
        assetKey: "TaskMental.png", verificationType: "puzzle_count", defaultTarget: 5,
        targetUnit: "puzzles", isActive: true, sortOrder: 4, createdAt: .now
    )
    MorningTaskView(
        store: Store(initialState: MorningTaskFeature.State(task: task, progress: 2)) {
            MorningTaskFeature()
        },
        emergencyUnlock: {}
    )
    .background(.taskBackground)
}
