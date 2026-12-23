import Foundation

nonisolated enum QuestionBody: Equatable, Codable, Sendable {
    case single(options: [QuestionOption])
    case time(hour: Int, minute: Int)
}
