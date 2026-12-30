import SwiftUI

struct HelpSupportView: View {
    /// None of these rows has a destination yet.
    private let groups: [[(title: String, icon: String)]] = [
        [
            ("How Loop works", "IconInfoGuide"), (
                "Why are my apps still locked?",
                "IconAppLockedApps"
            ),
            ("Screen Time issues", "IconInfoScreenTime"),
        ],
        [("Contact support", "IconInfoSupport"), ("Report a problem", "IconInfoReport")],
        [("Terms & Conditions", "IconInfoTerms"), ("Privacy Policy", "IconInfoPrivacy")],
    ]

    var body: some View {
        List {
            ForEach(groups.indices, id: \.self) { index in
                Section {
                    ForEach(groups[index], id: \.title) { row in
                        ProfileRow(
                            LocalizedStringKey(row.title),
                            icon: row.icon,
                            showsChevron: true
                        )
                    }
                }
                .listRowBackground(Color.surfacePrimary)
            }
        }
        .profileList("Help & support")
    }
}
