import Foundation

nonisolated enum QuestionAnswer: Equatable, Codable, Sendable {
    case single(String)
    case time(hour: Int, minute: Int)
}
