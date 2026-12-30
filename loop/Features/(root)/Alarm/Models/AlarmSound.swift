import Foundation

/// Every alarm plays the system sound for now. The other cases stay so alarms saved with them still
/// load.
nonisolated enum AlarmSound: String, Codable {
    case `default`, radar, birds
}
