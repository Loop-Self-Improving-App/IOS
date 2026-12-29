import ComposableArchitecture
import Foundation
@testable import loop
import Testing

@MainActor
struct TaskPoolAPITests {
    @Test func removingATaskSendsTheCompleteRemainingSelection() async throws {
        let captured = LockIsolated<APIRequest?>(nil)
        let response = try poolResponse(ids: [1, 3])
        let tasks = try await withDependencies {
            $0[APIClient.self].send = { request in
                captured.setValue(request)
                return response
            }
        } operation: {
            try await TasksAPI.liveValue.updatePool(UpdateTaskPoolRequest(taskIds: [1, 3]))
        }
        #expect(tasks.map(\.id) == [1, 3])
        let request = try #require(captured.value)
        #expect(request.method == .put)
        #expect(request.path == "users/me/task-pool")
        #expect(request.expectedStatus == 200)
        let body = try JSONSerialization
            .jsonObject(with: #require(request.body)) as? [String: [Int]]
        #expect(body == ["taskIds": [1, 3]])
    }

    @Test(arguments: [[1, 3], []])
    func readingThePoolDecodesSelectedTasks(ids: [Int]) async throws {
        let captured = LockIsolated<APIRequest?>(nil)
        let response = try poolResponse(ids: ids)
        let tasks = try await withDependencies {
            $0[APIClient.self].send = { request in
                captured.setValue(request)
                return response
            }
        } operation: {
            try await TasksAPI.liveValue.getPool()
        }
        #expect(tasks.map(\.id) == ids)
        for task in tasks {
            #expect(task.summary == "20 steps")
            #expect(task.description == "Walk 20 steps with your phone to unlock your apps.")
        }
        let request = try #require(captured.value)
        #expect(request.method == .get)
        #expect(request.path == "users/me/task-pool")
        #expect(request.expectedStatus == 200)
        #expect(request.body == nil)
    }

    @Test func removingTheLastTaskPropagatesTheServersRejection() async {
        let error = await #expect(throws: APIClient.Failure.self) {
            try await withDependencies {
                $0[APIClient.self].send = { _ in throw APIClient.Failure.httpStatus(422) }
            } operation: {
                try await TasksAPI.liveValue.updatePool(UpdateTaskPoolRequest(taskIds: []))
            }
        }
        #expect(error == .httpStatus(422))
    }

    private func poolResponse(ids: [Int]) throws -> Data {
        let tasks: [[String: Any]] = ids.map { id in
            [
                "id": id, "slug": "task-\(id)", "name": "Task \(id)",
                "summary": "20 steps",
                "description": "Walk 20 steps with your phone to unlock your apps.",
                "assetKey": "TaskGetUp.png",
                "verificationType": "step_count", "defaultTarget": 20,
                "targetUnit": "steps", "isActive": true, "sortOrder": id,
                "createdAt": "2026-12-18T08:00:00Z",
            ]
        }
        return try JSONSerialization.data(withJSONObject: ["data": tasks])
    }
}
