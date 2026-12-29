import ComposableArchitecture
import Foundation

@Reducer
struct AlarmFeature {
    @ObservableState
    struct State: Equatable {
        var alarm = Alarm()
        var hasInitializedTime = false
        var authorizationStatus = PermissionStatus.unknown
        var isSaving = false
        var errorMessage: String?
        @Shared(.savedAlarms) var saved

        var isNew: Bool { !saved.alarms.contains { $0.id == alarm.id } }

        static func restored(from alarm: Alarm?) -> Self {
            Self(alarm: alarm ?? Alarm(), hasInitializedTime: alarm != nil)
        }
    }

    enum Action: BindableAction, Equatable {
        case binding(BindingAction<State>)
        case appeared
        case authorizationRefreshed
        case authorizationChecked(PermissionStatus)
        case authorizationResponse(PermissionStatus)
        case saveTapped
        case permissionSkipped
        case saveSucceeded
        case saveFailed(String)
        case errorDismissed
        case delegate(Delegate)

        enum Delegate: Equatable {
            case saved
            case skipped
        }
    }

    nonisolated enum CancelID { case errorDismissal }

    @Dependency(AlarmScheduler.self) var alarmScheduler
    @Dependency(\.continuousClock) var clock
    @Dependency(\.date.now) var now

    var body: some Reducer<State, Action> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding, .delegate:
                return .none

            case .appeared:
                guard !state.hasInitializedTime else { return .none }
                state.alarm.time = now
                state.hasInitializedTime = true
                return .none

            case .authorizationRefreshed:
                return .run { send in
                    await send(.authorizationChecked(alarmScheduler.authorizationStatus()))
                }

            case let .authorizationChecked(status):
                // The system prompt deactivates the scene; ignore refreshes while it is up.
                guard state.authorizationStatus != .requesting else { return .none }
                state.authorizationStatus = status
                return .none

            case let .authorizationResponse(status):
                state.authorizationStatus = status
                return status == .authorized ? schedule(&state) : showError(
                    Self.deniedMessage,
                    &state
                )

            case .permissionSkipped:
                guard !state.isSaving else { return .none }
                return .merge(.cancel(id: CancelID.errorDismissal), .send(.delegate(.skipped)))

            case .saveTapped:
                guard !state.isSaving else { return .none }
                switch state.authorizationStatus {
                case .authorized:
                    return schedule(&state)

                case .unknown:
                    state.authorizationStatus = .requesting
                    return .run { send in
                        await send(.authorizationResponse(alarmScheduler.requestAuthorization()))
                    }

                case .denied:
                    return showError(Self.deniedMessage, &state)

                case .requesting:
                    return .none
                }

            case .saveSucceeded:
                state.isSaving = false
                state.errorMessage = nil
                let alarm = state.alarm
                state.$saved.withLock { $0.save(alarm) }
                return .send(.delegate(.saved))

            case let .saveFailed(message):
                state.isSaving = false
                return showError(message, &state)

            case .errorDismissed:
                state.errorMessage = nil
                return .none
            }
        }
    }

    static let deniedMessage = "Alarm access is off. Turn it on in Settings to set an alarm."

    private func schedule(_ state: inout State) -> Effect<Action> {
        state.isSaving = true
        state.errorMessage = nil
        return .merge(
            .cancel(id: CancelID.errorDismissal),
            .run { [alarm = state.alarm, saved = state.$saved] send in
                do {
                    if alarm.isEnabled {
                        try await alarmScheduler.schedule(alarm)
                    } else {
                        try await alarmScheduler.cancel(alarm.id)
                    }
                    await send(.saveSucceeded)
                } catch {
                    // Scheduling cancels the old alarm first, so put it back.
                    if alarm.isEnabled,
                       var previous = saved.wrappedValue.alarms.first(where: { $0.id == alarm.id }),
                       previous.isEnabled
                    {
                        do {
                            try await alarmScheduler.schedule(previous)
                        } catch {
                            // Show it as off rather than pretend that it will ring.
                            previous.isEnabled = false
                            saved.withLock { $0.save(previous) }
                        }
                    }
                    await send(.saveFailed(error.localizedDescription))
                }
            }
        )
    }

    private func showError(_ message: String, _ state: inout State) -> Effect<Action> {
        state.errorMessage = message
        return .run { send in
            try await clock.sleep(for: .seconds(3))
            await send(.errorDismissed)
        }
        .cancellable(id: CancelID.errorDismissal, cancelInFlight: true)
    }
}
