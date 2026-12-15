import Foundation

/// A morning challenge the user can be given. Only tasks the phone can verify:
/// steps (Core Motion pedometer), squats (accelerometer, phone in hand) and in-app puzzles.
nonisolated struct WakeUpTask: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let summary: String
    let description: String
    /// Asset name of the task's figure.
    let icon: String

    static let all: [WakeUpTask] = [
        WakeUpTask(id: "get-up", title: "Get Up", summary: "Walk 20 steps", description: "Walk 20 steps with your phone. Reach the step goal to unlock your apps.", icon: "TaskGetUp"),
        WakeUpTask(id: "walk", title: "Walk", summary: "300 steps", description: "Walk 300 steps with your phone. Reach the step goal to unlock your apps.", icon: "TaskWalk"),
        WakeUpTask(id: "body", title: "Body Start", summary: "20 squats, phone in hand", description: "Hold your phone in your hand and complete 20 squats to unlock your apps.", icon: "TaskBody"),
        WakeUpTask(id: "mental", title: "Mental Start", summary: "5 puzzles", description: "Complete five in-app puzzles to wake up your mind and unlock your apps.", icon: "TaskMental")
    ]
}
