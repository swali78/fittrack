import Foundation
import SwiftUI

/// Owns authentication state and JWT storage. Drives whether the app shows the
/// auth gate or the main tabs.
@MainActor
final class AuthService: ObservableObject {
    @Published private(set) var isAuthenticated: Bool
    @Published var isWorking = false
    @Published var errorMessage: String?

    private let accessKey = "access_token"
    private let refreshKey = "refresh_token"

    /// An API client pre-wired with a Sendable token provider (reads the access
    /// token from the Keychain) and an auto-refresh hook for expired tokens.
    private(set) lazy var client = APIClient(
        accessTokenProvider: { KeychainStore.get("access_token") },
        tokenRefresher: { [weak self] in await self?.refreshTokens() ?? false }
    )

    /// A refresher-free client used to perform the refresh call itself (avoids
    /// infinite recursion if the refresh endpoint returns 401).
    private static let plainClient = APIClient()

    init() {
        isAuthenticated = KeychainStore.get("access_token") != nil
    }

    /// Exchanges the stored refresh token for a new token pair. Signs out on
    /// failure. Returns true when the access token was renewed.
    func refreshTokens() async -> Bool {
        guard let refresh = KeychainStore.get(refreshKey) else {
            logout()
            return false
        }
        do {
            let token: TokenResponse = try await Self.plainClient.send(
                "auth/refresh", method: "POST",
                body: RefreshRequest(refresh_token: refresh), authorized: false
            )
            store(token)
            return true
        } catch {
            logout()
            return false
        }
    }

    var accessToken: String? { KeychainStore.get(accessKey) }

    func register(email: String, password: String, displayName: String) async {
        await perform {
            let token: TokenResponse = try await self.client.send(
                "auth/register",
                method: "POST",
                body: RegisterRequest(email: email, password: password, display_name: displayName),
                authorized: false
            )
            self.store(token)
        }
    }

    func login(email: String, password: String) async {
        await perform {
            let token: TokenResponse = try await self.client.send(
                "auth/login",
                method: "POST",
                body: LoginRequest(email: email, password: password),
                authorized: false
            )
            self.store(token)
        }
    }

    func logout() {
        KeychainStore.delete(accessKey)
        KeychainStore.delete(refreshKey)
        isAuthenticated = false
    }

    private func store(_ token: TokenResponse) {
        KeychainStore.set(token.access_token, for: accessKey)
        KeychainStore.set(token.refresh_token, for: refreshKey)
        isAuthenticated = true
    }

    private func perform(_ work: @escaping () async throws -> Void) async {
        isWorking = true
        errorMessage = nil
        do {
            try await work()
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
        }
        isWorking = false
    }
}
