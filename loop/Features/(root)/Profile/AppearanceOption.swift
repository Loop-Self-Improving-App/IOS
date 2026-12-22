import SwiftUI

struct AppearanceOption: View {
    let option: AppAppearance
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: Spacing.md) {
                Image(systemName: option.systemImage)
                    .font(.largeTitle)
                    .accessibilityHidden(true)

                Text(option.title)
                    .font(.subheadline.bold())
            }
            .foregroundStyle(.textPrimary)
            .padding(Spacing.lg)
            .frame(maxWidth: .infinity, minHeight: 112)
            .background(
                isSelected ? Color.brand.opacity(0.1) : Color.surfacePrimary,
                in: .rect(cornerRadius: Spacing.xl)
            )
            .overlay {
                RoundedRectangle(cornerRadius: Spacing.xl)
                    .stroke(isSelected ? Color.brand : Color.border, lineWidth: isSelected ? 2 : 1)
            }
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.body)
                        .foregroundStyle(.brand)
                        .padding(Spacing.sm)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect(cornerRadius: Spacing.xl))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
