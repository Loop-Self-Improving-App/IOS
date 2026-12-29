//
//  AlarmsFeature.swift
//  loop
//
//  Created by Aleksander Ivanov on 09/12/2026.
//

import ComposableArchitecture
import Foundation

/// The Alarms tab: the alarms saved on this phone, backed up to the server now and then.
@Reducer
struct AlarmsFeature {
    @ObservableState
    struct State: Equatable {
        @Shared(.savedAlarms) var saved
        var isSyncing = false
        var errorMessage: String?

        /// Earliest first.
        var alarms: [Alarm] {
            saved.alarms.sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
        }
    }

    enum Action: Equatable {
        case sync
        case syncFinished(succeeded: Bool)
        case alarmTapped(Alarm)
        case enabledToggled(id: UUID, isOn: Bool)
        case deleteSwiped(id: UUID)
        /// The device refused the change; carries the alarm as it was.
        case changeFailed(Alarm)
        case delegate(Delegate)

        enum Delegate: Equatable {
            case unauthorized
            case edit(Alarm)
        }
    }

    nonisolated enum CancelID: Hashable {
        case sync
        case toggle(UUID)
    }

    static let loadFailedMessage = "Could not load your alarms. Pull down to try again."

    @Dependency(AlarmScheduler.self) var alarmScheduler

    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .sync:
                guard !state.isSyncing else { return .none }
                state.isSyncing = true
                state.errorMessage = nil
                return .run { [saved = state.$saved] send in
                    do {
                        try? await saved.turnOffFinishedAlarms()
                        try await saved.sync()
                        await send(.syncFinished(succeeded: true))
                    } catch APIClient.Failure.unauthorized {
                        await send(.syncFinished(succeeded: false))
                        await send(.delegate(.unauthorized))
                    } catch {
                        await send(.syncFinished(succeeded: false))
                    }
                }
                .cancellable(id: CancelID.sync)

            case let .syncFinished(succeeded):
                state.isSyncing = false
                // A failed upload is retried later; only a failed restore leaves alarms missing.
                if !succeeded,
                   !state.saved.isRestored { state.errorMessage = Self.loadFailedMessage }
                return .none

            case let .alarmTapped(alarm):
                return .send(.delegate(.edit(alarm)))

            case let .enabledToggled(id, isOn):
                guard let previous = state.saved.alarms.first(where: { $0.id == id })
                else { return .none }
                var alarm = previous
                alarm.isEnabled = isOn
                state.errorMessage = nil
                state.$saved.withLock { $0.save(alarm) }
                return .run { [alarm] send in
                    do {
                        if isOn {
                            try await alarmScheduler.schedule(alarm)
                        } else {
                            try await alarmScheduler.cancel(id)
                        }
                    } catch {
                        await send(.changeFailed(previous))
                    }
                }
                .cancellable(id: CancelID.toggle(id), cancelInFlight: true)

            case let .deleteSwiped(id):
                guard let previous = state.saved.alarms.first(where: { $0.id == id })
                else { return .none }
                state.errorMessage = nil
                state.$saved.withLock {
                    $0.alarms.removeAll { $0.id == id }
                    $0.needsSync = true
                }
                return .run { send in
                    do {
                        try await alarmScheduler.cancel(id)
                    } catch {
                        await send(.changeFailed(previous))
                    }
                }

            case let .changeFailed(previous):
                state.$saved.withLock { $0.save(previous) }
                state.errorMessage = "Could not update the alarm. Please try again."
                return .none

            case .delegate:
                return .none
            }
        }
    }
}
