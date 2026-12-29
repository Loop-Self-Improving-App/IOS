//
//  OnboardingAPI.swift
//  loop
//
//  Created by Aleksander Ivanov on 09/12/2026.
//

import ComposableArchitecture

/// `PATCH /onboarding/update` (save the draft) and `PATCH /onboarding/complete` (finish).
struct OnboardingAPI: Sendable {
    /// Uploads the current answers and step. Both operations return 204 with no body.
    var save:
        @Sendable (
            _ operation: OnboardingFeature.SyncOperation,
            _ body: OnboardingRequest
        ) async throws
        -> Void
}

extension OnboardingAPI: DependencyKey {
    static let liveValue = Self(
        save: { operation, body in
            @Dependency(APIClient.self) var api
            try await api.patch("onboarding/\(operation.rawValue)", body: body)
        }
    )
}
