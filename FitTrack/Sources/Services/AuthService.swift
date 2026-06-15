import Foundation
import ClerkKit

/// Provides the backend API client wired to Clerk's session token. Clerk owns
/// all auth state (sign-in/up, sessions, refresh); this just supplies the
/// current JWT as the bearer token for backend requests.
@MainActor
final class AuthService: ObservableObject {
    /// API client whose token provider reads the active Clerk session token.
    let client = APIClient(accessTokenProvider: {
        await MainActor.run { Clerk.shared.session?.lastActiveToken?.jwt }
    })

    /// Pushes the Clerk display name to the backend so leaderboards show it.
    /// Best-effort; ignores failures.
    func syncProfile() async {
        let user = Clerk.shared.user
        let name = [user?.firstName, user?.lastName]
            .compactMap { $0 }
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        struct MeUpdate: Encodable { let display_name: String }
        _ = try? await client.sendVoid(
            "users/me", method: "PATCH", body: MeUpdate(display_name: name)
        )
    }
}
