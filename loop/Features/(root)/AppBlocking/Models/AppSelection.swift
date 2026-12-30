import FamilyControls
import Foundation

/// A `FamilyActivitySelection`, JSON-encoded to save it on the phone.
nonisolated struct AppSelection: Codable, Equatable, Sendable {
    let encodedSelection: Data

    /// The number of chosen apps, or 0 when it includes categories.
    var appCount: Int {
        guard let selection = try? JSONDecoder()
            .decode(FamilyActivitySelection.self, from: encodedSelection),
            selection.categoryTokens.isEmpty
        else { return 0 }
        return selection.applicationTokens.count
    }
}
