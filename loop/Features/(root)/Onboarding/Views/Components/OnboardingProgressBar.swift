import SwiftUI

struct OnboardingProgressBar: View {
    let value: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Capsule()
            .fill(.border)
            .overlay(alignment: .leading) {
                GeometryReader { geometry in
                    Capsule().fill(.controlTint).frame(width: geometry.size.width * value)
                }
            }
            .frame(height: 2)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: value)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Onboarding progress")
            .accessibilityValue(Text(value, format: .percent.precision(.fractionLength(0))))
    }
}
