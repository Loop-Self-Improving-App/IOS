import Foundation

/// The onboarding steps, in the order they are shown.
nonisolated enum OnboardingStep: String, CaseIterable, Codable, Sendable {
    case questions
    case alarm
    case apps
    case morningWindow
    case tasks
    case summary

    var index: Int { Self.allCases.firstIndex(of: self) ?? 0 }
    var next: Self { Self.allCases[min(index + 1, Self.allCases.count - 1)] }
    var previous: Self { Self.allCases[max(index - 1, 0)] }
}
