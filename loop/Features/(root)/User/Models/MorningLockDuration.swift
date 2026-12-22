import Foundation

nonisolated enum MorningLockDuration: Int, CaseIterable, Codable, Sendable {
    case thirty = 30
    case fortyFive = 45
    case sixty = 60
}
