import Foundation

nonisolated struct User: Decodable, Equatable, Sendable {
    let id: Int
    let email: String
    let name: String
    let avatarUrl: String
    let createdAt: Date
    let updatedAt: Date
}

nonisolated struct UserResponse: Decodable, Equatable, Sendable {
    let user: User
    let requiresOnboarding: Bool
}
