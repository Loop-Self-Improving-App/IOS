//
//  AlarmsFEATURE.swift
//  loop
//
//  Created by Aleksander Ivanov on 09/12/2026.
//

import ComposableArchitecture
import Foundation

/// The Alarms tab: the signed-in user's alarms, loaded from the server.
@Reducer
struct AlarmsFeature {
    @ObservableState
    struct State: Equatable {
        var alarms: [ServerAlarm] = []
        var isLoading = false
        var hasLoaded = false
        var errorMessage: String?
    }

    enum Action: Equatable {
        case task
        case refreshPulled
        case retryTapped
        case alarmsLoaded([ServerAlarm])
        case loadFailed(String)
        case alarmTapped(ServerAlarm)
        case enabledToggled(id: Int, isOn: Bool)
        case toggleFailed(id: Int, wasOn: Bool)
        case deleteSwiped(id: Int)
        case deleteFailed(ServerAlarm, index: Int)
        case delegate(Delegate)

        enum Delegate: Equatable {
            case unauthorized
            case edit(ServerAlarm)
        }
    }

    nonisolated enum CancelID: Hashable {
        case load
        case toggle(Int)
    }

    static let loadFailedMessage = "Could not load your alarms. Pull down to try again."

    @Dependency(AlarmAPI.self) var alarmAPI
    @Dependency(AlarmScheduler.self) var alarmScheduler
    @Dependency(\.calendar) var calendar

    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .task, .refreshPulled, .retryTapped:
                // Reload every time the tab appears, so alarms saved elsewhere show up.
                return load(&state)

            case let .alarmsLoaded(alarms):
                state.isLoading = false
                state.hasLoaded = true
                state.errorMessage = nil
                state.alarms = alarms
                return .none

            case let .loadFailed(message):
                state.isLoading = false
                state.errorMessage = message
                return .none

            case let .alarmTapped(alarm):
                return .send(.delegate(.edit(alarm)))

            case let .enabledToggled(id, isOn):
                guard let index = state.alarms.firstIndex(where: { $0.id == id }) else { return .none }
                state.alarms[index].isEnabled = isOn
                state.errorMessage = nil
                let alarm = Alarm(state.alarms[index], calendar: calendar)
                return .run { [calendar] send in
                    do {
                        _ = try await alarmAPI.update(id, AlarmPayload(alarm, calendar: calendar))
                        if isOn {
                            _ = try await alarmScheduler.schedule(alarm, alarm.scheduledID)
                        } else if let scheduledID = alarm.scheduledID {
                            try await alarmScheduler.cancel(scheduledID)
                        }
                    } catch APIClient.Failure.unauthorized {
                        await send(.delegate(.unauthorized))
                    } catch {
                        await send(.toggleFailed(id: id, wasOn: !isOn))
                    }
                }
                .cancellable(id: CancelID.toggle(id), cancelInFlight: true)

            case let .toggleFailed(id, wasOn):
                if let index = state.alarms.firstIndex(where: { $0.id == id }) {
                    state.alarms[index].isEnabled = wasOn
                }
                state.errorMessage = "Could not update the alarm. Please try again."
                return .none

            case let .deleteSwiped(id):
                guard let index = state.alarms.firstIndex(where: { $0.id == id }) else { return .none }
                let removed = state.alarms.remove(at: index)
                state.errorMessage = nil
                let scheduledID = Alarm(removed, calendar: calendar).scheduledID
                return .run { send in
                    do {
                        try await alarmAPI.delete(id)
                        if let scheduledID { try? await alarmScheduler.cancel(scheduledID) }
                    } catch APIClient.Failure.unauthorized {
                        await send(.delegate(.unauthorized))
                    } catch {
                        await send(.deleteFailed(removed, index: index))
                    }
                }

            case let .deleteFailed(alarm, index):
                state.alarms.insert(alarm, at: min(index, state.alarms.count))
                state.errorMessage = "Could not delete the alarm. Please try again."
                return .none

            case .delegate:
                return .none
            }
        }
    }

    private func load(_ state: inout State) -> Effect<Action> {
        state.isLoading = true
        state.errorMessage = nil
        return .run { send in
            do {
                await send(.alarmsLoaded(try await alarmAPI.list()))
            } catch APIClient.Failure.unauthorized {
                await send(.delegate(.unauthorized))
            } catch {
                await send(.loadFailed(Self.loadFailedMessage))
            }
        }
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }
}

