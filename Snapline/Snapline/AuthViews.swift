import SwiftUI

struct RootView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        if appState.isBooting {
            SplashView()
        } else if appState.token == nil {
            AuthContainerView()
        } else {
            MainTabView()
        }
    }
}

struct AuthContainerView: View {
    @State private var showRegister = false

    var body: some View {
        ZStack {
            ThemeBackground()
            LoginBackdrop()
            VStack {
                Spacer(minLength: 40)
                if showRegister {
                    RegisterView(onSwitch: { showRegister = false })
                } else {
                    LoginView(onSwitch: { showRegister = true })
                }
                Spacer(minLength: 40)
            }
            .padding(.horizontal, 24)
        }
    }
}

struct LoginView: View {
    @EnvironmentObject var appState: AppState
    @State private var emailOrUsername = ""
    @State private var password = ""
    @State private var canUseBiometrics = false
    @State private var isBiometricLoading = false
    let onSwitch: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            HStack {
                ZStack {
                    Circle()
                        .fill(Theme.accent.opacity(0.18))
                        .frame(width: 92, height: 92)
                    LogoMark(size: 62)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Snapline")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.accentDark)
                Text("Moments that move with you")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 12) {
                TextField("Email or Username", text: $emailOrUsername)
                    .textInputAutocapitalization(.never)
                    .modifier(GlassField())
                SecureField("Password", text: $password)
                    .modifier(GlassField())
            }

            if let error = appState.authError {
                Text(error).foregroundStyle(.red)
            }

            Button("Log In") {
                Task {
                    await appState.login(emailOrUsername: emailOrUsername, password: password)
                    if appState.token != nil {
                        KeychainStore.save(key: "snapline_login", value: emailOrUsername)
                        KeychainStore.save(key: "snapline_pass", value: password)
                        canUseBiometrics = BiometricAuth.isAvailable()
                    }
                }
            }
            .buttonStyle(.borderedProminent)

            if canUseBiometrics {
                Button {
                    startBiometricLogin()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "faceid")
                        Text(isBiometricLoading ? "Checking..." : "Use Face ID")
                    }
                }
                .buttonStyle(.bordered)
                .disabled(isBiometricLoading)
            }

            Button("Create account") { onSwitch() }
                .font(.footnote)
                .foregroundStyle(Theme.accent)
        }
        .onAppear {
            canUseBiometrics = BiometricAuth.isAvailable()
                && KeychainStore.read(key: "snapline_login") != nil
                && KeychainStore.read(key: "snapline_pass") != nil
        }
    }

    private func startBiometricLogin() {
        guard BiometricAuth.isAvailable() else { return }
        isBiometricLoading = true
        BiometricAuth.authenticate(reason: "Log in to Snapline") { success in
            isBiometricLoading = false
            guard success else { return }
            if let savedLogin = KeychainStore.read(key: "snapline_login"),
               let savedPass = KeychainStore.read(key: "snapline_pass") {
                emailOrUsername = savedLogin
                password = savedPass
                Task {
                    await appState.login(emailOrUsername: savedLogin, password: savedPass)
                }
            }
        }
    }
}

struct RegisterView: View {
    @EnvironmentObject var appState: AppState
    @State private var username = ""
    @State private var email = ""
    @State private var displayName = ""
    @State private var password = ""
    let onSwitch: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                ZStack {
                    Circle()
                        .fill(Theme.accent.opacity(0.18))
                        .frame(width: 86, height: 86)
                    LogoMark(size: 58)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Create Snapline")
                    .font(.title.bold())
                    .foregroundStyle(Theme.accentDark)
                Text("Start sharing in seconds")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 12) {
                TextField("Display Name", text: $displayName)
                    .modifier(GlassField())
                TextField("Username", text: $username)
                    .textInputAutocapitalization(.never)
                    .modifier(GlassField())
                TextField("Email", text: $email)
                    .textInputAutocapitalization(.never)
                    .modifier(GlassField())
                SecureField("Password", text: $password)
                    .modifier(GlassField())
            }

            if let error = appState.authError {
                Text(error).foregroundStyle(.red)
            }

            Button("Sign Up") {
                Task { await appState.register(username: username, email: email, password: password, displayName: displayName) }
            }
            .buttonStyle(.borderedProminent)

            Button("Back to login") { onSwitch() }
                .font(.footnote)
                .foregroundStyle(Theme.accent)
        }
    }
}

private struct LoginBackdrop: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.accent.opacity(0.18))
                .frame(width: 320, height: 320)
                .blur(radius: 10)
                .offset(x: -120, y: -220)

            RoundedRectangle(cornerRadius: 60, style: .continuous)
                .fill(Theme.accent.opacity(0.12))
                .frame(width: 280, height: 180)
                .blur(radius: 6)
                .rotationEffect(.degrees(-12))
                .offset(x: 130, y: 250)
        }
        .ignoresSafeArea()
    }
}

private struct GlassField: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.22), lineWidth: 1)
            )
    }
}

