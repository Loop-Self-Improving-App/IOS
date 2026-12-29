import ComposableArchitecture
import Foundation
@testable import loop
import Testing

@MainActor
struct APIClientTests {
    @Test(arguments: ["2026-11-09T12:30:00Z", "2026-11-09T12:30:00.123456789Z"])
    func decodesTheGoEnvelopeAndAuthenticatesTheRequest(timestamp: String) async throws {
        let body = Data(
            """
            {"data":{"user":{
              "id":42,"email":"alex@example.com","name":"Alex","avatarUrl":"","morningWindowMin":30,
              "createdAt":"\(timestamp)","updatedAt":"\(timestamp)"
            },"requiresOnboarding":true}}
            """.utf8
        )
        let request = LockIsolated<URLRequest?>(nil)
        let (session, baseURL) = try APIURLProtocol.session(body: body) { request.setValue($0) }
        defer { session.invalidateAndCancel() }
        let client = APIClient.live(session: session, baseURL: baseURL)

        let response = try await withDependencies {
            $0[AuthTokenStore.self].load = { "session-token" }
        } operation: {
            try await client.get("users/me", as: UserResponse.self)
        }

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
        let (session, baseURL) = try APIURLProtocol.session(status: status, body: Data())
        defer { session.invalidateAndCancel() }
        let client = APIClient.live(session: session, baseURL: baseURL)

        let error = await #expect(throws: APIClient.Failure.self) {
            try await withDependencies {
                $0[AuthTokenStore.self].load = { "session-token" }
            } operation: {
                try await client.get("users/me", as: UserResponse.self)
            }
        }
        #expect(error == (status == 401 ? .unauthorized : .httpStatus(status)))
    }

    @Test func missingOnboardingFlagIsAnErrorRatherThanADefaultRoute() async throws {
        let body = Data(
            """
            {"data":{"user":{
              "id":42,"email":"alex@example.com","name":"Alex","avatarUrl":"","morningWindowMin":30,
              "createdAt":"2026-11-09T12:30:00Z","updatedAt":"2026-11-09T12:30:00Z"
            }}}
            """.utf8
        )
        let (session, baseURL) = try APIURLProtocol.session(body: body)
        defer { session.invalidateAndCancel() }
        let client = APIClient.live(session: session, baseURL: baseURL)

        await #expect(throws: DecodingError.self) {
            try await withDependencies {
                $0[AuthTokenStore.self].load = { "session-token" }
            } operation: {
                try await client.get("users/me", as: UserResponse.self)
            }
        }
    }

    @Test(arguments: [nil, ""] as [String?])
    func requestsWithoutASavedTokenNeverLeaveTheDevice(token: String?) async throws {
        let requests = LockIsolated(0)
        let (session, baseURL) = try APIURLProtocol.session(body: Data()) { _ in
            requests.withValue { $0 += 1 }
        }
        defer { session.invalidateAndCancel() }
        let client = APIClient.live(session: session, baseURL: baseURL)

        let error = await #expect(throws: APIClient.Failure.self) {
            try await withDependencies {
                $0[AuthTokenStore.self].load = { token }
            } operation: {
                try await client.get("users/me", as: UserResponse.self)
            }
        }
        #expect(error == .unauthorized)
        #expect(requests.value == 0)
    }
}
