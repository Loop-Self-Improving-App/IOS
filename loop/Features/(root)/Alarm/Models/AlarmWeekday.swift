import Foundation

nonisolated enum AlarmWeekday: String, CaseIterable, Codable, Hashable, Identifiable {
    case sunday, monday, tuesday, wednesday, thursday, friday, saturday

    var id: Self { self }
    var title: String { rawValue.capitalized }
}
