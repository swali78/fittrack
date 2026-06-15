import SwiftUI
import SwiftData
import ClerkKit

@main
struct FitTrackApp: App {
    let container: ModelContainer
    // Configure Clerk in the property initializer so it runs before `Clerk.shared`
    // is first accessed (stored-property defaults evaluate before `init`'s body).
    @State private var clerk: Clerk = {
        Clerk.configure(publishableKey: ClerkConfig.publishableKey)
        return Clerk.shared
    }()
    @StateObject private var locationManager = LocationManager()
    @StateObject private var profile = UserProfileStore.shared
    @StateObject private var auth = AuthService()

    init() {
        do {
            container = try ModelContainer(for: Workout.self, RoutePoint.self, Split.self)
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if !clerk.isLoaded {
                    ZStack {
                        Theme.background.ignoresSafeArea()
                        ProgressView().tint(Theme.accent)
                    }
                } else if clerk.user != nil {
                    RootView()
                        .task { await auth.syncProfile() }
                } else {
                    AuthGateView()
                }
            }
            .environment(clerk)
            .environmentObject(locationManager)
            .environmentObject(profile)
            .environmentObject(auth)
            .environment(\.formatters, profile.formatters)
            .task {
                // Load Clerk environment + client (session). Offline failures
                // leave isLoaded false and the spinner showing.
                _ = try? await Clerk.shared.refreshEnvironment()
                _ = try? await Clerk.shared.refreshClient()
            }
        }
        .modelContainer(container)
    }
}
