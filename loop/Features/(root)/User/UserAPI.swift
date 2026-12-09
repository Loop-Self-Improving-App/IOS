//
//  AuthAPI.swift
//  loop
//
//  Created by Aleksander Ivanov on 09/12/2026.
//
import ComposableArchitecture

struct UserAPI: Sendable {
    var fetchUser: @Sendable () async throws -> UserResponse
}

extension UserAPI: DependencyKey {
    static let liveValue = Self(
        fetchUser: {
            @Dependency(APIClient.self) var api
            return try await api.get("users/me")
        }
    )
}
