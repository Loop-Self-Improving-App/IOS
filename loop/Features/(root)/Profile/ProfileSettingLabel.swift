import SwiftUI

struct ProfileSettingLabel: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let icon: Image
    var value: LocalizedStringKey?
    var showsDisclosure = false
    var showsMoreOptions = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var iconSize = 36

    var body: some View {
        Label {
            HStack(spacing: Spacing.md) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(title)
                        .font(.body)
                        .foregroundStyle(.textPrimary)

                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.textSecondary)

                    if let value, dynamicTypeSize.isAccessibilitySize {
                        Text(value)
                            .font(.subheadline)
                            .foregroundStyle(.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if let value, !dynamicTypeSize.isAccessibilitySize {
                    Text(value)
                        .font(.subheadline)
                        .foregroundStyle(.textSecondary)
                }

                if showsMoreOptions {
                    Image(systemName: "ellipsis")
                        .rotationEffect(.degrees(90))
                        .font(.body)
                        .foregroundStyle(.textTertiary)
                        .accessibilityHidden(true)
                } else if showsDisclosure {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.textTertiary)
                        .accessibilityHidden(true)
                }
            }
        } icon: {
            icon
                .font(.body)
                .foregroundStyle(.textPrimary)
                .frame(width: iconSize, height: iconSize)
                .accessibilityHidden(true)
        }
        .padding(.vertical, Spacing.xs)
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}
