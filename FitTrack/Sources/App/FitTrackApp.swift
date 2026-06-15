import SwiftUI
import SwiftData

@main
struct FitTrackApp: App {
    let container: ModelContainer
    @StateObject private var locationManager = LocationManager()
    @StateObject private var profile = UserProfileStore.shared

    init() {
        do {
            container = try ModelContainer(for: Workout.self, RoutePoint.self, Split.self)
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(locationManager)
                .environmentObject(profile)
                .environment(\.formatters, profile.formatters)
        }
        .modelContainer(container)
    }
}
