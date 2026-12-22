import ComposableArchitecture
import Foundation
import Testing
@testable import loop

@MainActor
struct AlarmAPITests {
    @Test(arguments: [204, 401, 500])
    func disableAllUsesTheSavedTokenAndPropagatesServerFailures(status: Int) async throws {
        let requests = LockIsolated<[URLRequest]>([])
        let (session, baseURL) = try APIURLProtocol.session(status: status, body: Data()) { request in
            requests.withValue { $0.append(request) }
        }
        defer { session.invalidateAndCancel() }

        await withDependencies {
            $0[APIClient.self] = .live(session: session, baseURL: baseURL)
            $0[AuthTokenStore.self].load = { "saved-token" }
        } operation: {
            do {
                try await AlarmAPI.liveValue.disableAll()
                #expect(status == 204)
            } catch {
                #expect(status != 204)
                let expected: APIClient.Failure = status == 401 ? .unauthorized : .httpStatus(status)
                #expect(error as? APIClient.Failure == expected)
            }
        }

        let request = try #require(requests.value.first)
        #expect(requests.value.count == 1)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/v1/alarms/disable-all")
        #expect(request.httpBody == nil)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer saved-token")
    }
}
