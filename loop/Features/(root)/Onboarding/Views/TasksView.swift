import ComposableArchitecture
import SwiftUI

/// Picks the Wake-up Tasks the alarm can ask for; one is given each morning.
struct TasksView: View {
    let store: StoreOf<OnboardingFeature>

    @Binding var isScrolling: Bool
    @State private var isScrolledDown = false

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.sm) {
                if let message = store.tasksErrorMessage {
                    Text(message)
                        .foregroundStyle(.textSecondary)

                    Button("Try Again") {
                        store.send(.tasksRequested)
                    }
                    .buttonStyle(.app)
                } else if !store.hasLoadedTasks {
                    ProgressView("Loading tasks…")
                        .frame(maxWidth: .infinity)
                } else if store.tasks.isEmpty {
                    Text("No wake-up tasks available.")
                        .foregroundStyle(.textSecondary)
                } else {
                    ForEach(store.tasks, id: \.id) { task in
                        taskOption(task)
                    }
                }
            }
        }
        .task {
            await store.send(.tasksRequested).finish()
        }
        .contentMargins(.top, Spacing.xs, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .onScrollPhaseChange { _, phase in isScrolling = phase.isScrolling }
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > 0
        } action: { _, scrolledDown in
            isScrolledDown = scrolledDown
        }
        .mask {
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [isScrolledDown ? .clear : .black, .black], startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: Spacing.lg)
                Color.black
            }
            .padding(.horizontal, -Spacing.lg)
            .ignoresSafeArea(edges: .bottom)
        }
        .sensoryFeedback(.selection, trigger: store.selectedTaskIDs)
    }

    private func taskOption(_ task: ServerTask) -> some View {
        OptionButton(isSelected: store.selectedTaskIDs.contains(task.slug)) {
            store.send(.taskToggled(task.slug))
        } label: {
            TaskArtwork(task: task)
                .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(task.name)
                    .font(.title3.weight(.medium))

                Text(task.summary)
                    .font(.subheadline)
                    .foregroundStyle(
                        store.selectedTaskIDs.contains(task.slug)
                            ? Color.selectionSelectedDetail : .selectionDetail
                    )
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
    }
}
