import ComposableArchitecture
import SwiftUI

struct ProfileView: View {
    let store: StoreOf<AuthFeature>
    let user: User?
    let tasks: StoreOf<TasksFeature>
    let onSelectAlarms: () -> Void

    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system
    @State private var isAppearancePresented = false

    private enum Destination: Hashable {
        case personalDetails
        case tasks
    }

    var body: some View {
        List {
            Section {
                ProfileHeader(user: user)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: Spacing.sm, leading: 0, bottom: Spacing.lg, trailing: 0))
                    .listRowSeparator(.hidden)
            }

            Section("Your account") {
                NavigationLink(value: Destination.personalDetails) {
                    ProfileSettingLabel(
                        title: "Personal details",
                        subtitle: "Your name and email",
                        icon: Image("IconAppAccount")
                    )
                }
                NavigationLink(value: Destination.tasks) {
                    ProfileSettingLabel(
                        title: "Wake-up tasks",
                        subtitle: "Choose your morning tasks",
                        icon: Image("IconAppTasks")
                    )
                }
            }
            .listRowBackground(Color.surfacePrimary)

            Section("App preferences") {
                Button {
                    isAppearancePresented = true
                } label: {
                    ProfileSettingLabel(
                        title: "Appearance",
                        subtitle: "Choose how Loop looks",
                        icon: Image(systemName: "circle.lefthalf.filled"),
                        value: appearance.title,
                        showsMoreOptions: true
                    )
                }

                NotificationPreferencesRow()

                Button(action: onSelectAlarms) {
                    ProfileSettingLabel(
                        title: "Alarms",
                        subtitle: "Manage your wake-up schedule",
                        icon: Image("IconAppAlarms"),
                        showsDisclosure: true
                    )
                }
            }
            .listRowBackground(Color.surfacePrimary)

            Section {
                Button(role: .destructive) {
                    store.send(.logout)
                } label: {
                    HStack(spacing: Spacing.md) {
                        Label("Sign out", image: "IconAppSignOut")
                        Spacer()
                        if store.isLoading {
                            ProgressView()
                        }
                    }
                    .frame(minHeight: 44)
                }
                .disabled(store.isLoading)
            } footer: {
                if let message = store.errorMessage {
                    Text(message)
                        .foregroundStyle(.danger)
                        .accessibilityAddTraits(.updatesFrequently)
                }
            }
            .listRowBackground(Color.surfacePrimary)
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(Spacing.xxl)
        .scrollContentBackground(.hidden)
        .background(.backgroundSecondary)
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.large)
        .navigationDestination(for: Destination.self) { destination in
            switch destination {
            case .personalDetails:
                PersonalDetailsView(user: user)
            case .tasks:
                TasksListView(store: tasks)
            }
        }
        .sheet(isPresented: $isAppearancePresented) {
            AppearancePreferencesSheet(appearance: $appearance)
        }
        .tint(.brand)
        .preferredColorScheme(appearance.colorScheme)
    }
}

#Preview {
    NavigationStack {
        ProfileView(
            store: Store(initialState: AuthFeature.State()) { AuthFeature() },
            user: User(
                id: 1,
                email: "alex@example.com",
                name: "Alex Ivanov",
                avatarUrl: "",
                createdAt: Date(timeIntervalSince1970: 1_767_225_600),
                updatedAt: .now
            ),
            tasks: Store(initialState: TasksFeature.State()) { TasksFeature() },
            onSelectAlarms: {}
        )
    }
}
