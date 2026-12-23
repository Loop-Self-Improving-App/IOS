//
//  AlarmAPI.swift
//  loop
//
//  Created by Aleksander Ivanov on 09/12/2026.
//

import ComposableArchitecture

/// The alarm backup in the Loop API (`/alarms`). Scheduling on the device is AlarmScheduler's job.
struct AlarmAPI: Sendable {
    var list: @Sendable () async throws -> [Alarm]
    /// Replaces the whole backup with these alarms.
    var sync: @Sendable ([Alarm]) async throws -> Void
}

extension AlarmAPI: DependencyKey {
    static let liveValue = Self(
        list: {
            @Dependency(APIClient.self) var api
            return try await api.get("alarms")
        },
        sync: { alarms in
            @Dependency(APIClient.self) var api
            let _: [Alarm] = try await api.put("alarms", body: ["alarms": alarms])
        }
    )

    static let testValue = Self(
        list: unimplemented("AlarmAPI.list"),
        sync: unimplemented("AlarmAPI.sync")
    )
}
