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
    }

    @ObservableState
    struct State: Equatable {
        var selectedTab = Tab.alarms
        var alarms = AlarmsFeature.State()
        var tasks = TasksFeature.State()
    }

    enum Action: Equatable {
        case tabSelected(Tab)
        case alarms(AlarmsFeature.Action)
        case tasks(TasksFeature.Action)
        case delegate(Delegate)

        enum Delegate: Equatable {
            /// A tab got a 401: the app signs out.
            case unauthorized
        }
    }

    var body: some Reducer<State, Action> {
        Scope(state: \.alarms, action: \.alarms) { AlarmsFeature() }
        Scope(state: \.tasks, action: \.tasks) { TasksFeature() }

        Reduce { state, action in
            switch action {
            case let .tabSelected(tab):
                state.selectedTab = tab
                return .none

            case .alarms(.delegate(.unauthorized)), .tasks(.delegate(.unauthorized)):
                return .send(.delegate(.unauthorized))

            case .alarms, .tasks, .delegate:
                return .none
            }
        }
    }
}
