import Foundation
import ComposableArchitecture

// MARK: - Requests

/// PUT /users/me/task-pool: included tasks remain selected; omitted tasks are removed.
nonisolated struct UpdateTaskPoolRequest: Codable, Equatable, Sendable {
    let taskIds: [Int]
}

// MARK: - Responses

nonisolated struct ServerTask: Codable, Equatable, Identifiable, Sendable {
    let id: Int
    let slug: String
    let name: String
    let summary: String
    let description: String
    let assetKey: String
    let verificationType: String
    let defaultTarget: Int
    let targetUnit: String
    let isActive: Bool
    let sortOrder: Int
    let createdAt: Date
}
