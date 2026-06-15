import SwiftUI

struct RootView: View {
    @EnvironmentObject private var location: LocationManager
    @State private var selection: Tab = .home

    enum Tab: Hashable { case home, track, explore, profile }

    var body: some View {
        TabView(selection: $selection) {
            HomeView(onStart: { selection = .track })
                .tabItem { Label("Home", systemImage: "house.fill") }
                .tag(Tab.home)

            TrackView()
                .tabItem { Label("Track", systemImage: "location.fill") }
                .tag(Tab.track)

            ExploreView()
                .tabItem { Label("Explore", systemImage: "map.fill") }
                .tag(Tab.explore)

            ProfileView()
                .tabItem { Label("Profile", systemImage: "person.fill") }
                .tag(Tab.profile)
        }
        .tint(Theme.accent)
        .preferredColorScheme(.dark)
        .onAppear {
            UITabBar.appearance().backgroundColor = UIColor(Theme.surface)
            if location.authorizationStatus == .notDetermined {
                location.requestAuthorization()
            }
        }
    }
}
