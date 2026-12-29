import ComposableArchitecture
import Foundation
@testable import loop
import Testing

@MainActor
struct UserAPITests {
    @Test(arguments: [30, 45, 60])
    func userUpdateUsesTheSettingsPayloadAndDecodesHTTP200(minutes: Int) async throws {
        let captured = LockIsolated<APIRequest?>(nil)
        let body = Data(
            """
            {"data":{"id":42,"email":"alex@example.com","name":"Alex","avatarUrl":"","morningWindowMin":\(minutes),"createdAt":"2026-12-18T08:00:00Z","updatedAt":"2026-12-18T08:00:00Z"}}
            """.utf8
        )
        let updated = try await withDependencies {
            $0[APIClient.self].send = { request in
                captured.setValue(request)
                return body
            }
        } operation: {
            try await UserAPI.liveValue.updateUser(UpdateUserRequest(morningWindowMin: minutes))
        }
        #expect(updated.morningWindowMin == minutes)
        let request = try #require(captured.value)
        #expect(request.method == .patch)
        #expect(request.path == "users/me")
        #expect(request.expectedStatus == 200)
        let sent = try JSONDecoder().decode(UpdateUserRequest.self, from: #require(request.body))
        #expect(sent.morningWindowMin == minutes)
    }
}
