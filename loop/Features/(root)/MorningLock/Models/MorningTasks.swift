//
//  MorningTasks.swift
//  loop
//
//  Created by Aleksander Ivanov on 29/12/2026.
//
import Foundation
import ComposableArchitecture

nonisolated struct MorningTasks: Codable, Equatable, Sendable {
    var pool: [ServerTask] = []
    var today: ServerTask?
}

nonisolated extension SharedKey where Self == FileStorageKey<MorningTasks>.Default {
    static var morningTasks: Self {
        Self[
            .fileStorage(URL.documentsDirectory.appending(path: "morning-tasks.json")),
            default: MorningTasks()
        ]
    }
}
