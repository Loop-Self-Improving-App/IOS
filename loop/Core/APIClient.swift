import ComposableArchitecture
import Foundation

/// The shared HTTP transport for the Loop backend. Like an axios instance with an auth
/// interceptor: every request gets the saved token from `AuthTokenStore`, a missing token
/// or a 401 throws `Failure.unauthorized`, and any other unexpected status throws
/// `Failure.httpStatus`.
///
/// It knows no endpoints. Each domain has its own small client built on it
/// (`UserAPI`, `OnboardingAPI`, `AlarmAPI`, `TasksAPI`), so a feature depends only on what it uses.
///
struct APIClient: Sendable {
    /// Sends one authenticated request and returns the body if the status matches.
    var send: @Sendable (APIRequest) async throws -> Data

    nonisolated enum Failure: Error, Equatable, Sendable {
        case unauthorized
        case invalidResponse
        case httpStatus(Int)
    }

    static func live(session: URLSession, baseURL: URL, allowsHTTP: Bool = false) -> Self {
        Self(send: { endpoint in
            @Dependency(AuthTokenStore.self) var authTokenStore

            guard let token = try await authTokenStore.load(), !token.isEmpty else {
                throw Failure.unauthorized
            }

            guard baseURL.host != nil,
                  baseURL.scheme == "https" || (allowsHTTP && baseURL.scheme == "http")
            else {
                throw URLError(.badURL)
            }

            var request = URLRequest(url: baseURL.appending(path: endpoint.path))
            request.httpMethod = endpoint.method.rawValue
            request.httpBody = endpoint.body
            request.timeoutInterval = 20
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            if endpoint.body != nil {
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }

            let (data, response) = try await session.data(for: request)

            guard let response = response as? HTTPURLResponse else { throw Failure.invalidResponse }

            if response.statusCode == 401 { throw Failure.unauthorized }
            guard response.statusCode == endpoint.expectedStatus else {
                throw Failure.httpStatus(response.statusCode)
            }
            return data
        })
    }
}

extension APIClient: DependencyKey {
    static let liveValue = live(
        session: .shared,
        baseURL: AppEnvironment.current.apiBaseURL,
        allowsHTTP: AppEnvironment.current.isDevelopment
    )
}

/// One request to the backend, relative to the base URL (`.../api/v1`).
nonisolated struct APIRequest: Equatable, Sendable {
    enum Method: String, Sendable {
        case get = "GET"
        case post = "POST"
        case put = "PUT"
        case patch = "PATCH"
        case delete = "DELETE"
    }

    var method: Method
    var path: String
    var body: Data? = nil
    var expectedStatus: Int
}

// MARK: - Typed helpers for the domain clients

/// Each helper expects the status the Go API returns for that method:
/// GET/PUT → 200 with data, POST creation → 201 with data.
/// Bodyless POST commands and PATCH/DELETE → 204 without a body.
/// Settings PATCH endpoints use the typed overload for a 200 response with data.
nonisolated extension APIClient {
    func get<Value: Decodable & Sendable>(
        _ path: String,
        as _: Value.Type = Value.self
    ) async throws
        -> Value
    {
        try unwrap(await send(APIRequest(method: .get, path: path, expectedStatus: 200)))
    }

    func post<Value: Decodable & Sendable>(
        _ path: String, body: some Encodable, as _: Value.Type = Value.self
    ) async throws -> Value {
        try unwrap(
            await send(
                APIRequest(
                    method: .post,
                    path: path,
                    body: JSONEncoder().encode(body),
                    expectedStatus: 201
                )
            )
        )
    }

    func post(_ path: String) async throws {
        _ = try await send(APIRequest(method: .post, path: path, expectedStatus: 204))
    }

    func put<Value: Decodable & Sendable>(
        _ path: String, body: some Encodable, as _: Value.Type = Value.self
    ) async throws -> Value {
        try unwrap(
            await send(
                APIRequest(
                    method: .put,
                    path: path,
                    body: JSONEncoder().encode(body),
                    expectedStatus: 200
                )
            )
        )
    }

    func patch(_ path: String, body: some Encodable) async throws {
        _ = try await send(
            APIRequest(
                method: .patch,
                path: path,
                body: JSONEncoder().encode(body),
                expectedStatus: 204
            )
        )
    }

    /// Some settings endpoints return the updated resource with HTTP 200.
    func patch<Value: Decodable & Sendable>(_ path: String, body: some Encodable, as _: Value.Type)
        async throws -> Value
    {
        try unwrap(
            await send(
                APIRequest(
                    method: .patch, path: path, body: JSONEncoder().encode(body),
                    expectedStatus: 200
                )
            )
        )
    }

    func delete(_ path: String) async throws {
        _ = try await send(APIRequest(method: .delete, path: path, expectedStatus: 204))
    }
}

/// The Go API wraps every success body as `{"data": ...}`.
private nonisolated struct Envelope<Value: Decodable & Sendable>: Decodable, Sendable {
    let data: Value
}

private nonisolated func unwrap<Value: Decodable & Sendable>(_ data: Data) throws -> Value {
    try decoder.decode(Envelope<Value>.self, from: data).data
}

/// The Go backend sends RFC 3339 timestamps with or without fractional seconds.
private nonisolated var decoder: JSONDecoder {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .custom { decoder in
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)
        let formatter = ISO8601DateFormatter()
        for options: ISO8601DateFormatter.Options in [
            [.withInternetDateTime, .withFractionalSeconds], [.withInternetDateTime],
        ] {
            formatter.formatOptions = options
            if let date = formatter.date(from: value) { return date }
        }
        throw DecodingError.dataCorruptedError(
            in: container, debugDescription: "Invalid timestamp: \(value)"
        )
    }
    return decoder
}
