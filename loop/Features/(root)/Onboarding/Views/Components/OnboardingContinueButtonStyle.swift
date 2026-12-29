import SwiftUI

/// A solid capsule rather than Liquid Glass: glass is rebuilt instead of resized when its
/// width changes this much, so it can't animate from a circle to full width.
struct OnboardingContinueButtonStyle: ButtonStyle {
    let isExpanded: Bool

    func makeBody(configuration: Configuration) -> some View {
        StyledLabel(configuration: configuration, isExpanded: isExpanded)
    }

    private struct StyledLabel: View {
        let configuration: Configuration
        let isExpanded: Bool

        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(
                    Color(
                        isEnabled
                            ? "LoopSemantic-Button-Primary-Foreground" : "LoopSemantic-Button-Disabled-Foreground"
                    )
                )
                .frame(minWidth: 56, maxWidth: isExpanded ? .infinity : 56, minHeight: 56)
                .clipShape(.capsule) // Keep the cross-fading label inside the shape while it
                // stretches.
                .background(
                    Color(
                        isEnabled ? "LoopSemantic-Button-Primary-Tint" :
                            "LoopSemantic-Button-Disabled-Tint"
                    ),
                    in: .capsule
                )
                .shadow(color: .black.opacity(0.1), radius: 10, y: 4)
                .contentShape(.capsule)
                .scaleEffect(configuration.isPressed ? 0.96 : 1)
                .animation(.snappy(duration: 0.15), value: configuration.isPressed)
        }
    }
}
