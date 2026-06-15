import Foundation

/// Clerk publishable key. Safe to ship in the app (it's a public key). Override
/// via the `CLERK_PUBLISHABLE_KEY` env var, or paste your key below.
enum ClerkConfig {
    static let publishableKey: String = {
        if let raw = ProcessInfo.processInfo.environment["CLERK_PUBLISHABLE_KEY"],
           !raw.isEmpty {
            return raw
        }
        // TODO: paste your Clerk Publishable Key here (pk_test_… or pk_live_…).
        return "pk_test_REPLACE_ME"
    }()
}
