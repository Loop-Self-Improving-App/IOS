import ComposableArchitecture
import SwiftUI

struct AccountView: View {
    let store: StoreOf<AuthFeature>
    let user: User?

    @State private var isSignOutPresented = false
    @State private var isDeletePresented = false

    var body: some View {
        List {
            Section {
                ProfileRow("Name", icon: "IconAppAccount", value: Text(user?.name ?? "—"))
                ProfileRow("Email", icon: "IconInfoEmail", value: Text(user?.email ?? "—"))
            }
            .listRowBackground(Color.surfacePrimary)

            Section {
                Button {
                    isSignOutPresented = true
                } label: {
                    ProfileRow("Sign out", icon: "IconAppSignOut", color: .danger)
                }
            }
            .listRowBackground(Color.surfacePrimary)

            Section {
                Button {
                    isDeletePresented = true
                } label: {
                    ProfileRow("Delete account", icon: "IconInfoUserRemove", color: .danger)
                }
            }
            .listRowBackground(Color.surfacePrimary)
        }
        .profileList("Account")
        .sheet(isPresented: $isSignOutPresented) {
            SignOutSheet(store: store)
        }
        .sheet(isPresented: $isDeletePresented) {
            ConfirmationSheet(
                icon: "IconInfoUserRemove",
                title: "Delete your account?",
                message: "Your mornings, streak and settings are deleted for good. This can’t be undone.",
                actionTitle: "Delete account",
                isDisabled: store.isLoading,
                errorMessage: store.errorMessage,
                action: { store.send(.deleteAccountTapped) }
            )
        }
    }
}
