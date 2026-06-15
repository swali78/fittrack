import SwiftUI
import ClerkKit
import ClerkKitUI

/// Signed-out gate: FitTrack branding + a button that presents Clerk's prebuilt
/// AuthView (email, social logins, MFA — all managed by Clerk).
struct AuthGateView: View {
    @State private var authPresented = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 24) {
                Spacer()
                Image(systemName: "figure.run.circle.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(Theme.accent)
                VStack(spacing: 6) {
                    Text("FitTrack")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Track runs, rides, and segments.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                Button { authPresented = true } label: {
                    Text("Get Started")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            .padding(24)
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $authPresented) {
            AuthView()
        }
    }
}
