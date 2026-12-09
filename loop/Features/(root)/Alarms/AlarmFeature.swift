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
        case synced(serverID: Int)
        case saveSucceeded(UUID?)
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
    @Dependency(AlarmAPI.self) var alarmAPI
    @Dependency(\.continuousClock) var clock
    @Dependency(\.date.now) var now
    @Dependency(\.calendar) var calendar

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
                return status == .authorized ? schedule(&state) : showError(Self.deniedMessage, &state)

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

            case let .synced(serverID):
                state.alarm.serverID = serverID
                return .none

            case let .saveSucceeded(id):
                state.isSaving = false
                state.errorMessage = nil
                state.alarm.scheduledID = id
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

    /// Saves on the server first (invalid input never reaches the device), then
    /// schedules on the device. An alarm that already has a serverID is replaced
    /// with PUT, and its old AlarmKit alarm is cancelled, so going back to the
    /// alarm step in onboarding and saving again never creates a second alarm.
    private func schedule(_ state: inout State) -> Effect<Action> {
        state.isSaving = true
        state.errorMessage = nil
        return .merge(
            .cancel(id: CancelID.errorDismissal),
            .run { [alarm = state.alarm, calendar] send in
                do {
                    let payload = AlarmPayload(alarm, calendar: calendar)
                    let serverID: Int
                    if let id = alarm.serverID {
                        do {
                            serverID = try await alarmAPI.update(id, payload).id
                        } catch APIClient.Failure.httpStatus(404) {
                            // Deleted on the server in the meantime: create it again.
                            serverID = try await alarmAPI.create(payload).id
                        }
                    } else {
                        serverID = try await alarmAPI.create(payload).id
                    }
                    // Kept right away: if scheduling fails below, a retry replaces
                    // this alarm instead of creating a second one on the server.
                    await send(.synced(serverID: serverID))

                    var synced = alarm
                    synced.serverID = serverID
                    if synced.isEnabled {
                        await send(.saveSucceeded(try await alarmScheduler.schedule(synced, alarm.scheduledID)))
                    } else {
                        // A switched-off alarm is kept on the server but must not ring.
                        if let scheduledID = alarm.scheduledID { try await alarmScheduler.cancel(scheduledID) }
                        await send(.saveSucceeded(nil))
                    }
                } catch {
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
