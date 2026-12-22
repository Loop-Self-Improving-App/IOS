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
        /// The alarm being created or edited; non-nil while its sheet is up.
        @Presents var editAlarm: AlarmFeature.State?
    }

    enum Action: Equatable {
        case tabSelected(Tab)
        case addAlarmTapped
        case alarms(AlarmsFeature.Action)
        case tasks(TasksFeature.Action)
        case editAlarm(PresentationAction<AlarmFeature.Action>)
        case delegate(Delegate)

        enum Delegate: Equatable {
            /// A tab got a 401: the app signs out.
            case unauthorized
        }
    }

    @Dependency(\.calendar) var calendar

    var body: some Reducer<State, Action> {
        Scope(state: \.alarms, action: \.alarms) { AlarmsFeature() }
        Scope(state: \.tasks, action: \.tasks) { TasksFeature() }

        Reduce { state, action in
            switch action {
            case .addAlarmTapped:
                state.editAlarm = AlarmFeature.State()
                return .none

            case let .tabSelected(tab):
                state.selectedTab = tab
                return .none

            case let .alarms(.delegate(.edit(alarm))):
                state.editAlarm = AlarmFeature.State(alarm: Alarm(alarm, calendar: calendar), hasInitializedTime: true)
                return .none

            case .editAlarm(.presented(.delegate(.saved))):
                state.editAlarm = nil
                return .send(.alarms(.refreshPulled))

            case .editAlarm(.presented(.delegate(.skipped))):
                state.editAlarm = nil
                return .none

            case .alarms(.delegate(.unauthorized)), .tasks(.delegate(.unauthorized)):
                return .send(.delegate(.unauthorized))

            case .alarms, .tasks, .editAlarm, .delegate:
                return .none
            }
        }
        .ifLet(\.$editAlarm, action: \.editAlarm) { AlarmFeature() }
    }
}
