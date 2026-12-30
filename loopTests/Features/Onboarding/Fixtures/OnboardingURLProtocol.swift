import ComposableArchitecture
import Foundation
import Testing

/// URLProtocol's superclass is unchecked Sendable; our only shared state is locked.
final nonisolated class OnboardingURLProtocol: URLProtocol, @unchecked Sendable {
    private static let handlers = LockIsolated<[String: @Sendable (URLRequest) -> Int]>([:])

    static func fixture(
        status: Int = 204,
        statusForRequest: (@Sendable (URLRequest) -> Int)? = nil,
        onRequest: @escaping @Sendable (URLRequest) -> Void = { _ in }
    ) throws -> (session: URLSession, baseURL: URL) {
        let host = "\(UUID().uuidString.lowercased()).invalid"
        handlers.withValue { handlers in
            handlers[host] = { request in
                onRequest(request)
                return statusForRequest?(request)
                    ?? (status == 204 && request.url?.path.hasPrefix("/api/v1/onboarding/") == false
                        ? 200 : status)
            }
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [Self.self]
        let baseURL = try #require(URL(string: "https://\(host)/api/v1"))
        return (URLSession(configuration: configuration), baseURL)
    }

    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host.map { handlers.value[$0] != nil } ?? false
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var request = request
        if request.httpBody == nil, let stream = request.httpBodyStream {
            stream.open()
            defer { stream.close() }
            var data = Data()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                guard count > 0 else { break }
                data.append(contentsOf: buffer.prefix(count))
            }
            request.httpBody = data
        }
        guard let url = request.url,
              let host = url.host,
              let handler = Self.handlers.value[host],
              let response = HTTPURLResponse(
                  url: url,
                  statusCode: handler(request),
                  httpVersion: "HTTP/1.1",
                  headerFields: nil
              )
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if url.path.hasSuffix("users/me") {
            let settings = request.httpBody.flatMap {
                try? JSONSerialization.jsonObject(with: $0) as? [String: Int]
            }
            let minutes = settings?["morningWindowMin"] ?? 30
            let body = Data(
                """
                {"data":{"id":42,"email":"test@example.com","name":"Test","avatarUrl":"","morningWindowMin":\(minutes),"createdAt":"2026-12-18T08:00:00Z","updatedAt":"2026-12-18T08:00:00Z"}}
                """.utf8
            )
            client?.urlProtocol(self, didLoad: body)
        }
        if url.path == "/api/v1/tasks" || url.path == "/api/v1/users/me/task-pool" {
            let body = Data(
                #"{"data":[{"id":1,"slug":"get-up","name":"Get Up","summary":"Walk 20 steps","description":"Walk 20 steps with your phone. Reach the step goal to unlock your apps.","assetKey":"TaskGetUp.png","verificationType":"step_count","defaultTarget":20,"targetUnit":"steps","isActive":true,"sortOrder":1,"createdAt":"2026-12-18T08:00:00Z"}]}"#
                    .utf8
            )
            client?.urlProtocol(self, didLoad: body)
        }
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
