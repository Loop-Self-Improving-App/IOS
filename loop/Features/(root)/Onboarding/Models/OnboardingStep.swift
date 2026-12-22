import Foundation

nonisolated enum OnboardingStep: String, Codable, Sendable {
    case questions
    case alarm
    case apps
    case morningWindow
    case tasks
    case summary
}
