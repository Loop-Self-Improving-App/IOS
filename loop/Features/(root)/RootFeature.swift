//
//  RootFeature.swift
//  loop
//
//  Created by Aleksander Ivanov on 09/12/2026.
//

import ComposableArchitecture

/// The signed-in app: a tab bar whose tabs own their own features.
@Reducer
struct RootFeature {
    enum Tab: Hashable {
        case alarms
        case profile
        case add
    }

    @ObservableState
    struct State: Equatable {
        var selectedTab = Tab.alarms
        var alarms = AlarmsFeature.State()
        var newAlarm = AlarmFeature.State()
        var isAddingAlarm = false
    }

    enum Action: Equatable {
        case tabSelected(Tab)
        case addPresented(Bool)
        case alarms(AlarmsFeature.Action)
        case newAlarm(AlarmFeature.Action)
        
        case delegate(Delegate)

        enum Delegate: Equatable {
            /// A tab got a 401: the app signs out.
            case unauthorized
        }
    }

    @Dependency(\.calendar) var calendar

    var body: some Reducer<State, Action> {
        Scope(state: \.alarms, action: \.alarms) { AlarmsFeature() }
        Scope(state: \.newAlarm, action: \.newAlarm) { AlarmFeature() }

        Reduce { state, action in
            switch action {
            case .tabSelected(.add):
                if state.newAlarm.alarm.serverID != nil {
                    state.newAlarm = AlarmFeature.State(authorizationStatus: state.newAlarm.authorizationStatus)
                }
                state.isAddingAlarm = true
                return .none

            case let .alarms(.delegate(.edit(alarm))):
                state.newAlarm = AlarmFeature.State(
                    alarm: Alarm(alarm, calendar: calendar),
                    hasInitializedTime: true,
                    authorizationStatus: state.newAlarm.authorizationStatus
                )
                state.isAddingAlarm = true
                return .none

            case let .tabSelected(tab):
                state.selectedTab = tab
                return .none

            case let .addPresented(isPresented):
                state.isAddingAlarm = isPresented
                return .none
                
            case .newAlarm(.delegate(.saved)):
                state.newAlarm = AlarmFeature.State(authorizationStatus: state.newAlarm.authorizationStatus)
                state.isAddingAlarm = false
                return .send(.alarms(.refreshPulled))
                
            case .newAlarm(.delegate(.skipped)):
                state.isAddingAlarm = false
                return .none

            case .alarms(.delegate(.unauthorized)):
                return .send(.delegate(.unauthorized))

            case .alarms, .newAlarm, .delegate:
                return .none
            }
        }
    }
}
