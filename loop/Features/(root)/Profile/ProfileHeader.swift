import SwiftUI

struct ProfileHeader: View {
    let user: User?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title) private var avatarSize = 76

    private var name: String {
        let name = user?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? "Your account" : name
    }

    private var initials: String {
        user?.name.split(whereSeparator: \.isWhitespace)
            .prefix(2)
            .compactMap(\.first)
            .map(String.init)
            .joined()
            .uppercased() ?? ""
    }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.lg))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Spacing.lg))

        layout {
            avatar

            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(name)
                    .font(.title2.bold())
                    .foregroundStyle(.textPrimary)

                if let user {
                    Text("Member since \(user.createdAt.formatted(.dateTime.month(.wide).year()))")
                        .font(.subheadline)
                        .foregroundStyle(.textSecondary)
                } else {
                    Text("Account details unavailable")
                        .font(.subheadline)
                        .foregroundStyle(.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, Spacing.sm)
        .accessibilityElement(children: .combine)
    }

    private var avatar: some View {
        AsyncImage(url: user.flatMap { URL(string: $0.avatarUrl) }) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                Circle()
                    .fill(.accentSubtle)
                    .overlay {
                        if initials.isEmpty {
                            Image("IconAppAccount")
                                .foregroundStyle(.textPrimary)
                        } else {
                            Text(initials)
                                .font(.title2.bold())
                                .foregroundStyle(.textPrimary)
                        }
                    }
            }
        }
        .frame(width: avatarSize, height: avatarSize)
        .clipShape(.circle)
        .accessibilityHidden(true)
    }
}
