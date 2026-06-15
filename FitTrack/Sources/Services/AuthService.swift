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

    /// An API client pre-wired with a self-free, Sendable token provider that
    /// reads the current access token straight from the Keychain.
    let client = APIClient(accessTokenProvider: { KeychainStore.get("access_token") })

    init() {
        isAuthenticated = KeychainStore.get("access_token") != nil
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
