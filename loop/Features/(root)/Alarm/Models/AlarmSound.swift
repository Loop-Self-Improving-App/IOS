import Foundation

nonisolated enum AlarmSound: String, CaseIterable, Codable, Hashable, Identifiable {
    case `default`, radar, birds

    var id: Self { self }
    var title: String { rawValue.capitalized }
}
