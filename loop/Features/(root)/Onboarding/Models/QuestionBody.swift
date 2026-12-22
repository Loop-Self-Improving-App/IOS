import Foundation

nonisolated enum QuestionBody: Equatable, Codable, Sendable {
    case single(options: [QuestionOption])
    /// A clock time, starting at the given hour and minute until the user answers.
    case time(hour: Int, minute: Int)
}
