import Foundation

/// A `FamilyActivitySelection`, JSON-encoded to save it on the phone.
nonisolated struct AppSelection: Codable, Equatable, Sendable {
    let encodedSelection: Data
}
