import Foundation

// MARK: - Requests

nonisolated struct OnboardingRequest: Codable, Equatable, Sendable {
    let answers: [String: QuestionAnswer]
    let currentStep: Int
}
