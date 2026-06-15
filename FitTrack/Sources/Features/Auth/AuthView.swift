import SwiftUI

/// Sign-in / sign-up gate shown when the user isn't authenticated.
struct AuthView: View {
    @EnvironmentObject private var auth: AuthService

    @State private var mode: Mode = .login
    @State private var email = ""
    @State private var password = ""
    @State private var displayName = ""

    enum Mode { case login, register }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 24) {
                Spacer()
                VStack(spacing: 6) {
                    Image(systemName: "figure.run.circle.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(Theme.accent)
                    Text("FitTrack")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                    Text(mode == .login ? "Welcome back" : "Create your account")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                }

                VStack(spacing: 12) {
                    if mode == .register {
                        field("Name", text: $displayName, system: "person")
                    }
                    field("Email", text: $email, system: "envelope", keyboard: .emailAddress)
                    field("Password", text: $password, system: "lock", secure: true)
                }

                if let error = auth.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(Theme.danger)
                        .multilineTextAlignment(.center)
                }

                Button {
                    Task { await submit() }
                } label: {
                    if auth.isWorking {
                        ProgressView().tint(Theme.background)
                    } else {
                        Text(mode == .login ? "Sign In" : "Sign Up")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(auth.isWorking || !isValid)

                Button {
                    withAnimation { mode = (mode == .login ? .register : .login); auth.errorMessage = nil }
                } label: {
                    Text(mode == .login ? "New here? Create an account" : "Already have an account? Sign in")
                        .font(.footnote)
                        .foregroundStyle(Theme.accent)
                }
                Spacer()
            }
            .padding(24)
        }
        .preferredColorScheme(.dark)
    }

    private var isValid: Bool {
        email.contains("@") && password.count >= 8 &&
        (mode == .login || !displayName.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    private func submit() async {
        switch mode {
        case .login:
            await auth.login(email: email, password: password)
        case .register:
            await auth.register(email: email, password: password, displayName: displayName)
        }
    }

    private func field(
        _ placeholder: String,
        text: Binding<String>,
        system: String,
        secure: Bool = false,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        HStack {
            Image(systemName: system).foregroundStyle(Theme.textSecondary).frame(width: 22)
            Group {
                if secure {
                    SecureField(placeholder, text: text)
                } else {
                    TextField(placeholder, text: text)
                        .keyboardType(keyboard)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .foregroundStyle(Theme.textPrimary)
        }
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
