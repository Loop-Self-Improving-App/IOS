import ComposableArchitecture
import SwiftUI
import Testing
import UIKit
@testable import loop

@MainActor
struct TaskSheetPresentationTests {
    @Test func repeatedPresentationsStaySizedToTheirContent() async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let tasks = [
            ServerTask(id: 1, slug: "get-up", name: "Get Up", summary: "Walk 20 steps", description: "Walk 20 steps with your phone. Reach the step goal to unlock your apps.", assetKey: "TaskGetUp.png", verificationType: "step_count", defaultTarget: 20, targetUnit: "steps", isActive: true, sortOrder: 1, createdAt: .now),
            ServerTask(id: 2, slug: "walk", name: "Walk", summary: "300 steps", description: "Walk 300 steps with your phone. Reach the step goal to unlock your apps.", assetKey: "TaskWalk.png", verificationType: "step_count", defaultTarget: 300, targetUnit: "steps", isActive: true, sortOrder: 2, createdAt: .now)
        ]
        for textSize in [DynamicTypeSize.large, .accessibility1] {
            let window = UIWindow(windowScene: scene)
            window.overrideUserInterfaceStyle = .light
            defer { window.isHidden = true }
            let store = Store(initialState: TasksFeature.State(tasks: tasks, pool: [tasks[0]], hasLoaded: true)) { TasksFeature() }
            let host = UIHostingController(rootView: NavigationStack { TasksListView(store: store) }
                .preferredColorScheme(.light))
            let category: UIContentSizeCategory = textSize == .large ? .large : .accessibilityMedium
            window.rootViewController = host
            window.makeKeyAndVisible()
            try await Task.sleep(for: .milliseconds(500))
            for index in 0..<4 {
                store.send(.taskPresented(tasks[index % tasks.count]))
                try await Task.sleep(for: .milliseconds(900))
                let presented = try #require(host.presentedViewController)
                presented.traitOverrides.preferredContentSizeCategory = category
                try await Task.sleep(for: .milliseconds(400))
                let height = try #require(presented.presentationController?.presentedView?.bounds.height)
                #expect(presented.traitCollection.preferredContentSizeCategory == category)
                #expect(height > 250)
                if textSize.isAccessibilitySize {
                    #expect(height > 400, "Accessibility text must increase the fitted height")
                }
                #expect(height < window.bounds.height * 0.85, "The task drawer must not fall back to a full-height presentation")
                #expect(presented.sheetPresentationController?.detents.count == 1, "The settled sheet must not offer a second expansion height")
                if index == 1 {
                    store.send(.poolUpdateFailed)
                    try await Task.sleep(for: .milliseconds(600))
                    let errorHeight = try #require(presented.presentationController?.presentedView?.bounds.height)
                    #expect(errorHeight > height, "A save error must increase the fitted height")
                    #expect(errorHeight < window.bounds.height * 0.9)
                    #expect(presented.sheetPresentationController?.detents.count == 1)
                }
                store.send(.taskPresented(nil))
                try await Task.sleep(for: .milliseconds(500))
            }
        }
    }
}
