import Foundation

nonisolated struct OnboardingDraft: Equatable, Codable, Sendable {
    var step: OnboardingStep = .questions
    var questionIndex = 0
    var answers: [String: QuestionAnswer] = [:]
    var alarm: Alarm?
    var distractingApps: [AppSelection] = []
    var taskIDs: Set<String> = []
    var morningWindowMin: MorningLockDuration?
}
