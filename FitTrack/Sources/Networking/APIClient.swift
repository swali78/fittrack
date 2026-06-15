import Foundation

enum APIError: LocalizedError {
    case unauthorized
    case server(status: Int, message: String)
    case decoding
    case transport(Error)

    var errorDescription: String? {
        switch self {
        case .unauthorized: return "Your session expired. Please sign in again."
        case .server(_, let message): return message
        case .decoding: return "Unexpected response from server."
        case .transport(let error): return error.localizedDescription
        }
    }
}

/// Thin async/await wrapper over URLSession. Injects the bearer token, encodes
/// JSON bodies, and decodes typed responses. Token provider is injected so the
/// client stays decoupled from auth storage.
struct APIClient: Sendable {
    var baseURL: URL = APIConfig.baseURL
    /// Returns the current access token, if any. Sendable so the client can be
    /// used from any actor context.
    var accessTokenProvider: @Sendable () -> String? = { nil }
    /// Called once on a 401 to attempt a token refresh; returns true if the
    /// access token was renewed and the original request should be retried.
    var tokenRefresher: (@Sendable () async -> Bool)?

    private let session: URLSession = .shared

    func send<Response: Decodable>(
        _ path: String,
        method: String = "GET",
        body: Encodable? = nil,
        authorized: Bool = true,
        as type: Response.Type = Response.self
    ) async throws -> Response {
        let data = try await rawSend(path, method: method, body: body, authorized: authorized)
        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw APIError.decoding
        }
    }

    /// For endpoints whose response we don't need to decode.
    @discardableResult
    func sendVoid(
        _ path: String,
        method: String = "POST",
        body: Encodable? = nil,
        authorized: Bool = true
    ) async throws -> Data {
        try await rawSend(path, method: method, body: body, authorized: authorized)
    }

    private func rawSend(
        _ path: String,
        method: String,
        body: Encodable?,
        authorized: Bool,
        allowRetry: Bool = true
    ) async throws -> Data {
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = method
        let encodedBody = try body.map { try JSONEncoder().encode(AnyEncodable($0)) }
        if let encodedBody {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = encodedBody
        }
        if authorized, let token = accessTokenProvider() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.transport(error)
        }

        guard let http = response as? HTTPURLResponse else { throw APIError.decoding }
        switch http.statusCode {
        case 200..<300:
            return data
        case 401:
            // Try a single token refresh, then replay the request once.
            if authorized, allowRetry, let refresher = tokenRefresher, await refresher() {
                return try await rawSend(
                    path, method: method, body: body, authorized: authorized, allowRetry: false
                )
            }
            throw APIError.unauthorized
        default:
            throw APIError.server(status: http.statusCode, message: Self.message(from: data, status: http.statusCode))
        }
    }

    /// FastAPI returns `{"detail": "..."}` on errors.
    private static func message(from data: Data, status: Int) -> String {
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let detail = obj["detail"] as? String {
            return detail
        }
        return "Request failed (\(status))."
    }
}

/// Type-erasing wrapper so `Encodable` values can be passed as a parameter.
private struct AnyEncodable: Encodable {
    private let encodeFunc: (Encoder) throws -> Void
    init(_ wrapped: Encodable) {
        self.encodeFunc = wrapped.encode
    }
    func encode(to encoder: Encoder) throws {
        try encodeFunc(encoder)
    }
}
