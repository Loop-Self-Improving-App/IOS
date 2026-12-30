import Foundation

nonisolated struct AppEnvironment: Sendable {
    let isDevelopment: Bool
    let apiBaseURL: URL
    let assetBaseURL: URL
    let authToken: String

    static let current: AppEnvironment = {
        let info = Bundle.main.infoDictionary ?? [:]
        guard let rawURL = info["API_BASE_URL"] as? String,
              let apiBaseURL = URL(string: rawURL)
        else {
            fatalError("API_BASE_URL is missing or invalid.")
        }
        guard let rawAssetURL = info["ASSET_BASE_URL"] as? String,
              let assetBaseURL = URL(string: rawAssetURL),
              assetBaseURL.scheme == "https", assetBaseURL.host != nil
        else {
            fatalError("ASSET_BASE_URL is missing or invalid.")
        }
        return AppEnvironment(
            isDevelopment: (info["APP_ENV"] as? String ?? "development") == "development",
            apiBaseURL: apiBaseURL,
            assetBaseURL: assetBaseURL,
            authToken: info["AUTH_TOKEN"] as? String ?? ""
        )
    }()
}
