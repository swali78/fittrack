import SwiftUI
import SwiftData

@main
struct FitTrackApp: App {
    let container: ModelContainer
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
                if auth.isAuthenticated {
                    RootView()
                } else {
                    AuthView()
                }
            }
            .environmentObject(locationManager)
            .environmentObject(profile)
            .environmentObject(auth)
            .environment(\.formatters, profile.formatters)
        }
        .modelContainer(container)
    }
}
