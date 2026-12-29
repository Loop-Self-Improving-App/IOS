//
//  MorningTaskFeature.swift
//  loop
//
//  Created by Aleksander Ivanov on 29/12/2026.
//
import ComposableArchitecture

@Reducer
struct MorningTaskFeature {
    @ObservableState
    struct State: Equatable {
        let task: ServerTask
        var progress = 0
    }

    enum Action: Equatable {
        case startTimer
        case ticked
        case finished
    }

    @Dependency(\.continuousClock) var clock

    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .startTimer:
                guard state.task.verificationType == "timer" else { return .none }
                
                return .run { [clock] send in
                    for await _ in clock.timer(interval: .seconds(1)) {
                        await send(.ticked)
                    }
                }

            case .ticked:
                guard state.progress < state.task.defaultTarget else { return .none }
                state.progress += 1
                return state.progress == state.task.defaultTarget ? .send(.finished) : .none

            case .finished:
                return .none
            }
        }
    }
}
