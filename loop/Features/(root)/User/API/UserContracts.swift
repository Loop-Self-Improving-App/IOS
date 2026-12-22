import Foundation

// MARK: - Requests

nonisolated struct UpdateUserRequest: Codable, Equatable, Sendable {
    let morningWindowMin: Int
}

// MARK: - Responses

nonisolated struct UserResponse: Decodable, Equatable, Sendable {
    let user: User
    let requiresOnboarding: Bool
}
