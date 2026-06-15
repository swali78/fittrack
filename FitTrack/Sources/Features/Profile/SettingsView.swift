import SwiftUI
import ClerkKit

struct SettingsView: View {
    @EnvironmentObject private var profile: UserProfileStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Profile") {
                    TextField("Display name", text: $profile.displayName)
                    HStack {
                        Text("Weight")
                        Spacer()
                        TextField("kg", value: $profile.weightKg, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text("kg").foregroundStyle(Theme.textSecondary)
                    }
                }

                Section("Units") {
                    Picker("Distance", selection: Binding(
                        get: { profile.distanceUnit },
                        set: { profile.distanceUnit = $0 }
                    )) {
                        ForEach(DistanceUnit.allCases) { unit in
                            Text(unit.displayName).tag(unit)
                        }
                    }
                }

                Section("Tracking") {
                    Toggle("Low-power GPS mode", isOn: $profile.lowPowerMode)
                    Text("Reduces GPS sampling to extend battery on long activities.")
                        .font(.caption).foregroundStyle(Theme.textSecondary)
                }

                Section {
                    Button(role: .destructive) {
                        Task {
                            try? await Clerk.shared.auth.signOut()
                            dismiss()
                        }
                    } label: {
                        Text("Sign Out")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.foregroundStyle(Theme.accent)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
