import ComposableArchitecture
import SwiftUI

struct ProfileView: View {
    let store: StoreOf<AuthFeature>
    let user: User?
    let tasks: StoreOf<TasksFeature>

    @State private var isSignOutPresented = false

    private enum Destination: Hashable {
        case tasks, notifications, help, account
    }

    var body: some View {
        List {
            Section {
                NavigationLink(value: Destination.tasks) {
                    ProfileRow("Wake-up Tasks", icon: "IconAppTasks", showsChevron: true)
                }
                ProfileRow("Locked apps", icon: "IconAppLockedApps",
                           color: .textTertiary) // Has no screen yet.
            } header: {
                Text("Morning")
            }
            .listRowBackground(Color.surfacePrimary)

            Section {
                // Turned off until notifications are actually scheduled.
                NavigationLink(value: Destination.notifications) {
                    ProfileRow("Notifications", icon: "IconAppNotifications", color: .textTertiary)
                }
                .disabled(true)
                NavigationLink(value: Destination.help) {
                    ProfileRow("Help & support", icon: "IconInfoHelp", showsChevron: true)
                }
            } header: {
                Text("General")
            }
            .listRowBackground(Color.surfacePrimary)

            Section {
                NavigationLink(value: Destination.account) {
                    ProfileRow("Account", icon: "IconAppAccount", showsChevron: true)
                }
                Button {
                    isSignOutPresented = true
                } label: {
                    ProfileRow("Sign out", icon: "IconAppSignOut", color: .danger)
                }
            } header: {
                Text("Account")
            }
            .listRowBackground(Color.surfacePrimary)
        }
        .navigationLinkIndicatorVisibility(.hidden) // ProfileRow draws its own chevron.
        .profileList("Profile")
        .navigationDestination(for: Destination.self) { destination in
            switch destination {
            case .tasks: TasksListView(store: tasks)
            case .notifications: NotificationsView()
            case .help: HelpSupportView()
            case .account: AccountView(store: store, user: user)
            }
        }
        .sheet(isPresented: $isSignOutPresented) {
            SignOutSheet(store: store)
        }
    }
}

#Preview {
    NavigationStack {
        ProfileView(
            store: Store(initialState: AuthFeature.State()) { AuthFeature() },
            user: nil,
            tasks: Store(initialState: TasksFeature.State()) { TasksFeature() }
        )
    }
}
