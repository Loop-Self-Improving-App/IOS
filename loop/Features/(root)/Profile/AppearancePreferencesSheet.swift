import SwiftUI

struct AppearancePreferencesSheet: View {
    @Binding var appearance: AppAppearance

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var hasSaved = false

    private var optionsLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.md))
            : AnyLayout(HStackLayout(spacing: Spacing.md))
    }

    var body: some View {
        VStack(spacing: Spacing.lg) {
            HStack(spacing: Spacing.lg) {
                Text("Appearance")
                    .font(.title2.bold())
                    .foregroundStyle(.textPrimary)

                Spacer(minLength: 0)

                Button("Close", systemImage: "xmark") { dismiss() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.app(.secondary, size: .icon))
            }

            Divider()

            ScrollView {
                VStack(spacing: Spacing.lg) {
                    optionsLayout {
                        ForEach(AppAppearance.allCases) { option in
                            AppearanceOption(
                                option: option,
                                isSelected: appearance == option
                            ) {
                                appearance = option
                                hasSaved = true
                            }
                        }
                    }

                    Group {
                        if hasSaved {
                            Label("Saved to preferences", systemImage: "checkmark.circle")
                        } else {
                            Text("Choose your preferred appearance.")
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(.textSecondary)
                    .accessibilityAddTraits(.updatesFrequently)
                }
                .padding(.top, Spacing.xs)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(Spacing.xxl)
        .background(.surfaceSheet)
        .tint(.brand)
        .preferredColorScheme(appearance.colorScheme)
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(320)])
        .presentationDragIndicator(.hidden)
    }
}

#Preview {
    AppearancePreferencesSheet(appearance: .constant(.system))
}
