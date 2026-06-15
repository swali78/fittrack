import Foundation

/// Base configuration for the FitTrack backend API.
///
/// Defaults to a local uvicorn instance (`http://127.0.0.1:8000`), which works
/// from the iOS Simulator. Override via the `FITTRACK_API_BASE_URL` env var or
/// by editing `baseURL` for a deployed backend (e.g. Render).
enum APIConfig {
    static let baseURL: URL = {
        if let raw = ProcessInfo.processInfo.environment["FITTRACK_API_BASE_URL"],
           let url = URL(string: raw) {
            return url
        }
        return URL(string: "http://127.0.0.1:8000")!
    }()
}
