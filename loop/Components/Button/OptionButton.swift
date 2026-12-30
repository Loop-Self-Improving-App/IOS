import SwiftUI

/// A full-width glass choice. Selected options use the prominent foreground tint and a checkmark.
struct OptionButton<Label: View>: View {
    let isSelected: Bool
    var showsCheckmark = true
    var size = AppButtonStyle.Size.regular
    var unselectedTint: Color?
    let action: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.md) {
                label
                Spacer(minLength: Spacing.md)
                if showsCheckmark && isSelected {
                    Image(systemName: "checkmark").accessibilityHidden(true)
                }
            }
            .multilineTextAlignment(.leading)
        }
        .buttonStyle(
            isSelected
                ? .app(
                    size: size,
                    tint: .selectionSelectedFill,
                    foreground: .selectionSelectedLabel
                )
                : .app(
                    .secondary, size: size, tint: unselectedTint ?? .selectionFill,
                    foreground: .selectionLabel
                )
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
