import ComposableArchitecture
import FamilyControls

struct AppBlockingClient: Sendable, DependencyKey {
    
    var lock: @Sendable (AppSelection) async throws -> Void
    var unlock: @Sendable () async throws -> Void
    var requestAuthorization: @Sendable () async throws -> Bool
    

    static let liveValue = Self(
        lock: { _ in},
        unlock : {},
        requestAuthorization: { @MainActor in
            #if DEBUG
                // Family Controls needs a distribution entitlement; debug builds pretend access was
                // granted.
                return true
            #else
                let center = AuthorizationCenter.shared
                if center.authorizationStatus != .approved {
                    try await center.requestAuthorization(for: .individual)
                }
                return center.authorizationStatus == .approved
            #endif
        }
    )
}
