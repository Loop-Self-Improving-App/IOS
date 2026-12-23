import Foundation

nonisolated struct QuestionOption: Identifiable, Equatable, Codable, Sendable {
    let id: String
    let title: String
}
