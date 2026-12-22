import Foundation

/// A `FamilyActivitySelection`, JSON-encoded for the onboarding draft.
nonisolated struct AppSelection: Codable, Equatable, Sendable {
    let encodedSelection: Data
}
