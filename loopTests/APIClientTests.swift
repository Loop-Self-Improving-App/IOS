import ComposableArchitecture
import Foundation
import Testing
@testable import loop

@MainActor
struct APIClientTests {
    @Test(arguments: ["2026-11-09T12:30:00Z", "2026-11-09T12:30:00.123456789Z"])
    func decodesTheGoEnvelopeAndAuthenticatesTheRequest(timestamp: String) async throws {
        let body = Data("""
        {"data":{"user":{
          "id":42,"email":"alex@example.com","name":"Alex","avatarUrl":"",
          "createdAt":"\(timestamp)","updatedAt":"\(timestamp)"
        },"requiresOnboarding":true}}
        """.utf8)
        let request = LockIsolated<URLRequest?>(nil)
        let (session, baseURL) = try UserURLProtocol.session(body: body) { request.setValue($0) }
        defer { session.invalidateAndCancel() }
        let client = APIClient.live(session: session, baseURL: baseURL)

        let response = try await withDependencies { $0[AuthTokenStore.self].load = { "session-token" } } operation: { try await client.get("users/me", as: UserResponse.self) }

        #expect(response.user.id == 42)
        #expect(response.user.email == "alex@example.com")
        #expect(response.user.name == "Alex")
        #expect(response.user.avatarUrl == "")
        #expect(response.user.createdAt == response.user.updatedAt)
        #expect(response.requiresOnboarding)
        let sent = try #require(request.value)
        #expect(sent.httpMethod == "GET")
        #expect(sent.url?.path == "/api/v1/users/me")
        #expect(sent.value(forHTTPHeaderField: "Authorization") == "Bearer session-token")
    }

    @Test(arguments: [401, 500])
    func nonSuccessResponsesAreNotDecodedAsUsers(status: Int) async throws {
        let (session, baseURL) = try UserURLProtocol.session(status: status, body: Data())
        defer { session.invalidateAndCancel() }
        let client = APIClient.live(session: session, baseURL: baseURL)

        let error = await #expect(throws: APIClient.Failure.self) {
            try await withDependencies { $0[AuthTokenStore.self].load = { "session-token" } } operation: { try await client.get("users/me", as: UserResponse.self) }
        }
        #expect(error == (status == 401 ? .unauthorized : .httpStatus(status)))
    }

    @Test func missingOnboardingFlagIsAnErrorRatherThanADefaultRoute() async throws {
        let body = Data("""
        {"data":{"user":{
          "id":42,"email":"alex@example.com","name":"Alex","avatarUrl":"",
          "createdAt":"2026-11-09T12:30:00Z","updatedAt":"2026-11-09T12:30:00Z"
        }}}
        """.utf8)
        let (session, baseURL) = try UserURLProtocol.session(body: body)
        defer { session.invalidateAndCancel() }
        let client = APIClient.live(session: session, baseURL: baseURL)

        await #expect(throws: DecodingError.self) {
            try await withDependencies { $0[AuthTokenStore.self].load = { "session-token" } } operation: { try await client.get("users/me", as: UserResponse.self) }
        }
    }

    @Test(arguments: [nil, ""] as [String?])
    func requestsWithoutASavedTokenNeverLeaveTheDevice(token: String?) async throws {
        let requests = LockIsolated(0)
        let (session, baseURL) = try UserURLProtocol.session(body: Data()) { _ in requests.withValue { $0 += 1 } }
        defer { session.invalidateAndCancel() }
        let client = APIClient.live(session: session, baseURL: baseURL)

        let error = await #expect(throws: APIClient.Failure.self) {
            try await withDependencies { $0[AuthTokenStore.self].load = { token } } operation: {
                try await client.get("users/me", as: UserResponse.self)
            }
        }
        #expect(error == .unauthorized)
        #expect(requests.value == 0)
    }
    @Test(arguments: [30, 45, 60])
    func userUpdateUsesTheSettingsPayloadAndDecodesHTTP200(minutes: Int) async throws {
        let captured = LockIsolated<APIRequest?>(nil)
        let body = Data("""
        {"data":{"id":42,"email":"alex@example.com","name":"Alex","avatarUrl":"","morningWindowMin":\(minutes),"createdAt":"2026-12-18T08:00:00Z","updatedAt":"2026-12-18T08:00:00Z"}}
        """.utf8)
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
        let sent = try JSONDecoder().decode(UpdateUserRequest.self, from: try #require(request.body))
        #expect(sent.morningWindowMin == minutes)
    }

}
