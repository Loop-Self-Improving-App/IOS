import Foundation

nonisolated struct User: Decodable, Equatable, Sendable {
    let id: Int
    let email: String
    let name: String
    let avatarUrl: String
    let createdAt: Date
    let updatedAt: Date
    var morningWindowMin: Int? = nil
}
