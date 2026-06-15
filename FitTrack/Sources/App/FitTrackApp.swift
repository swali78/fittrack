import SwiftUI
import SwiftData
import ClerkKit

@main
struct FitTrackApp: App {
    let container: ModelContainer
    @State private var clerk = Clerk.shared
    @StateObject private var locationManager = LocationManager()
    @StateObject private var profile = UserProfileStore.shared
    @StateObject private var auth = AuthService()

    init() {
        Clerk.configure(publishableKey: ClerkConfig.publishableKey)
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
