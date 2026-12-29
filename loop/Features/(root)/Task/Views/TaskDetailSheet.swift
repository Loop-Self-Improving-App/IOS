import ComposableArchitecture
import SwiftUI

struct TaskDetailSheet: View {
    let store: StoreOf<TasksFeature>
    let task: ServerTask

    private var isSelected: Bool { store.selectedTaskIDs.contains(task.id) }
    private var isLastTask: Bool { isSelected && store.pool.count == 1 }

    var body: some View {
        BottomSheet {
            TaskArtwork(task: task)
                .frame(width: 52, height: 52)
                .padding(22)
                .foregroundStyle(.textPrimary)
                .glassEffect(.regular, in: .circle)

            Text(task.name)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.textPrimary)
                .accessibilityAddTraits(.isHeader)

            Text(task.description)
                .font(.body)
                .foregroundStyle(.textSecondary)
                .multilineTextAlignment(.center)

            if let message = store.poolErrorMessage {
                Text(message).font(.callout).foregroundStyle(.danger)
                    .multilineTextAlignment(.center)
            }

            Button {
                store.send(.togglePoolMembership(task.id))
            } label: {
                if store.isSavingPool {
                    ProgressView().frame(maxWidth: .infinity)
                } else {
                    Text(isSelected ? "Remove from my tasks" : "Add to my tasks")
                }
            }
            .buttonStyle(isSelected ? .app(
                .secondary,
                tint: .backgroundPrimary,
                foreground: .danger
            ) : .app)
            .disabled(store.isSavingPool || isLastTask || store.isLoading)
            .multilineTextAlignment(.center)
            .accessibilityLabel(isSelected ? "Remove \(task.name) from my tasks" :
                "Add \(task.name) to my tasks")
        }
    }
}
