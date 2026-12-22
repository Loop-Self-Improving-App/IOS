//
//  TasksAPI.swift
//  loop
//
//  Created by Aleksander Ivanov on 15/12/2026.
//
import ComposableArchitecture

struct TasksAPI: Sendable {
    var list: @Sendable () async throws -> [ServerTask]
    var getPool: @Sendable () async throws -> [ServerTask]
    /// Replace the pool with the complete desired set of database task IDs.
    var updatePool: @Sendable (UpdateTaskPoolRequest) async throws -> [ServerTask]
}

extension TasksAPI: DependencyKey {
    static let liveValue = Self(
        list: {
            @Dependency(APIClient.self) var api
            return try await api.get("tasks")
        },
        getPool: {
            @Dependency(APIClient.self) var api
            return try await api.get("users/me/task-pool")
        },
        updatePool: { request in
            @Dependency(APIClient.self) var api
            return try await api.put("users/me/task-pool", body: request)
        }
    )

    static let testValue = Self(
        list: unimplemented("TasksAPI.list"),
        getPool: unimplemented("TasksAPI.getPool"),
        updatePool: unimplemented("TasksAPI.updatePool")
    )
}
