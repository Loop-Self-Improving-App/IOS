import ComposableArchitecture
import SwiftUI

struct TasksListView: View {
    @Bindable var store: StoreOf<TasksFeature>

    var body: some View {
        Group {
            if !store.hasLoaded, let message = store.errorMessage {
                ContentUnavailableView {
                    Label("Couldn't load tasks", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(message)
                } actions: {
                    Button("Try Again") { store.send(.retryTapped) }.buttonStyle(.app)
                }
            } else if !store.hasLoaded {
                ProgressView("Loading tasks…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: Spacing.sm) {
                        if let message = store.errorMessage ?? store.poolErrorMessage {
                            Text(message).font(.callout).foregroundStyle(.danger)
                                .multilineTextAlignment(.center)
                        }
                        if store.tasks.isEmpty {
                            ContentUnavailableView(
                                "No tasks available",
                                image: "IconAppTasks",
                                description: Text("Your wake-up tasks will appear here.")
                            )
                        }
                        ForEach(store.tasks) { task in
                            TaskRowView(
                                task: task,
                                isSelected: store.selectedTaskIDs.contains(task.id)
                            ) {
                                store.send(.taskPresented(task))
                            }
                        }
                    }
                    .padding(.horizontal, Spacing.lg)
                    .padding(.vertical, Spacing.sm)
                }
                .scrollIndicators(.hidden)
                .refreshable { await store.send(.refreshPulled).finish() }
            }
        }
        .background(.backgroundPrimary)
        .screenTitle("Tasks")
        .sheet(item: $store.presentedTask.sending(\.taskPresented)) { task in
            TaskDetailSheet(store: store, task: task)
        }
        .task { await store.send(.task).finish() }
        .sensoryFeedback(.selection, trigger: store.selectedTaskIDs)
    }
}
