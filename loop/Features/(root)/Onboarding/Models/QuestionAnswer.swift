import Foundation

nonisolated enum QuestionAnswer: Equatable, Codable, Sendable {
    case single(String)
    case time(Date)
}
