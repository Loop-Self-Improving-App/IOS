import Foundation

/// An answer choice. The ID is what gets stored and sent, so the wording can change freely.
nonisolated struct QuestionOption: Identifiable, Equatable, Codable, Sendable {
    let id: String
    let title: String
}
