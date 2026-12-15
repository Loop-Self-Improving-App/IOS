import SwiftUI

struct PersonalDetailsView: View {
    let user: User?

    var body: some View {
        Group {
            if let user {
                List {
                    Section("Account information") {
                        LabeledContent("Name", value: user.name)
                        LabeledContent("Email", value: user.email)
                    }
                    .listRowBackground(Color.surfacePrimary)

                    Section("Membership") {
                        LabeledContent("Member since") {
                            Text(user.createdAt, format: .dateTime.day().month(.wide).year())
                        }
                    }
                    .listRowBackground(Color.surfacePrimary)
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .textSelection(.enabled)
            } else {
                ContentUnavailableView(
                    "Account details unavailable",
                    systemImage: "person.crop.circle.badge.exclamationmark",
                    description: Text("Your account information will appear here once it’s available.")
                )
            }
        }
        .background(.backgroundSecondary)
        .navigationTitle("Personal details")
        .navigationBarTitleDisplayMode(.inline)
    }
}
