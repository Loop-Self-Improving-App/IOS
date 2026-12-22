//
//  AlarmAPI.swift
//  loop
//
//  Created by Aleksander Ivanov on 09/12/2026.
//

import ComposableArchitecture

/// The alarm endpoints of the Loop API (`/alarms`). Scheduling on the device is AlarmScheduler's job.
struct AlarmAPI: Sendable {
    var list: @Sendable () async throws -> [ServerAlarm]
    var create: @Sendable (AlarmRequest) async throws -> ServerAlarm
    var update: @Sendable (_ id: Int, AlarmRequest) async throws -> ServerAlarm
    var delete: @Sendable (_ id: Int) async throws -> Void
    var disableAll: @Sendable () async throws -> Void
}

extension AlarmAPI: DependencyKey {
    static let liveValue = Self(
        list: {
            @Dependency(APIClient.self) var api
            return try await api.get("alarms")
        },
        create: { payload in
            @Dependency(APIClient.self) var api
            return try await api.post("alarms", body: payload)
        },
        update: { id, payload in
            @Dependency(APIClient.self) var api
            return try await api.put("alarms/\(id)", body: payload)
        },
        delete: { id in
            @Dependency(APIClient.self) var api
            try await api.delete("alarms/\(id)")
        },
        disableAll: {
            @Dependency(APIClient.self) var api
            try await api.post("alarms/disable-all")
        }
    )

    static let testValue = Self(
        list: unimplemented("AlarmAPI.list"),
        create: unimplemented("AlarmAPI.create"),
        update: unimplemented("AlarmAPI.update"),
        delete: unimplemented("AlarmAPI.delete"),
        disableAll: unimplemented("AlarmAPI.disableAll")
    )
}
