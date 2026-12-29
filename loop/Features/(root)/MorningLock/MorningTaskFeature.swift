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
        var puzzle: Puzzle?

        var isFinished: Bool { progress >= task.defaultTarget }
    }

    enum Action: Equatable {
        case start
        case ticked
        case answerTapped(Int)
        case finished
    }

    @Dependency(\.continuousClock) var clock

    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .start:
                switch state.task.kind {
                case .timer:
                    return .run { [clock] send in
                        for await _ in clock.timer(interval: .seconds(1)) {
                            await send(.ticked)
                        }
                    }
                case .puzzles:
                    if state.puzzle == nil { state.puzzle = .random() }
                    return .none
                case .steps, .squats, nil:
                    return .none
                }

            case .ticked:
                guard state.progress < state.task.defaultTarget else { return .none }
                state.progress += 1
                return state.progress == state.task.defaultTarget ? .send(.finished) : .none

            case let .answerTapped(answer):
                guard let puzzle = state.puzzle, state.progress < state.task.defaultTarget
                else { return .none }
                // A wrong answer also gives a new puzzle, so guessing doesn't help.
                state.puzzle = .random()
                guard answer == puzzle.solution else { return .none }
                state.progress += 1
                return state.progress == state.task.defaultTarget ? .send(.finished) : .none

            case .finished:
                return .none
            }
        }
    }
}
