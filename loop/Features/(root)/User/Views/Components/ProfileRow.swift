import SwiftUI

/// One row of the profile screens.
struct ProfileRow: View {
    let title: LocalizedStringKey
    var icon: String?
    var color = Color.textPrimary
    var showsChevron = false
    var value: Text?

    init(
        _ title: LocalizedStringKey,
        icon: String? = nil,
        color: Color = .textPrimary,
        showsChevron: Bool = false,
        value: Text? = nil
    ) {
        self.title = title
        self.icon = icon
        self.color = color
        self.showsChevron = showsChevron
        self.value = value
    }

    var body: some View {
        HStack(spacing: Spacing.md) {
            if let icon {
                Image(icon).accessibilityHidden(true)
            }
            Text(title).layoutPriority(1)
            Spacer()
            if let value {
                value
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(.textSecondary)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(color)
    }
}

extension View {
    /// The shared look of the profile screens.
    func profileList(_ title: LocalizedStringKey) -> some View {
        listStyle(.insetGrouped)
            .listSectionSpacing(Spacing.md)
            .contentMargins(.horizontal, Spacing.lg, for: .scrollContent)
            .environment(\.defaultMinListRowHeight, 52)
            .scrollContentBackground(.hidden)
            .background(.backgroundPrimary)
            .screenTitle(title)
    }
}
