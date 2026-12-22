//
//  UserAPI.swift
//  loop
//
//  Created by Aleksander Ivanov on 09/12/2026.
//
import ComposableArchitecture

struct UserAPI: Sendable {
    var fetchUser: @Sendable () async throws -> UserResponse
    var updateUser: @Sendable (UpdateUserRequest) async throws -> User
    var deleteUser: @Sendable () async throws -> Void
}

extension UserAPI: DependencyKey {
    static let liveValue = Self(
        fetchUser: {
            @Dependency(APIClient.self) var api
            return try await api.get("users/me")
        },
        updateUser: { body in
            @Dependency(APIClient.self) var api
            return try await api.patch("users/me", body: body, as: User.self)
        },
        deleteUser: {
            @Dependency(APIClient.self) var api
            try await api.delete("users/me")
        }
    )
}
