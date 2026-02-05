import Foundation
import SwiftUI

enum DisplayMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

@MainActor
final class AppState: ObservableObject {
    @Published var token: String?
    @Published var currentUser: User?
    @Published var authError: String?
    @Published var displayMode: DisplayMode
    @Published var isBooting: Bool = true

    let api = APIClient(baseURL: "http://localhost:4000")

    init() {
        let storedToken = UserDefaults.standard.string(forKey: "snapline_token")
        let storedMode = UserDefaults.standard.string(forKey: "snapline_display_mode")
        self.displayMode = DisplayMode(rawValue: storedMode ?? "") ?? .system
        self.token = storedToken
        self.api.token = storedToken

        if storedToken != nil {
            Task {
                await refreshMe()
                await finishBoot()
            }
        } else {
            Task { await finishBoot() }
        }
    }

    var preferredScheme: ColorScheme? {
        switch displayMode {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    func setDisplayMode(_ mode: DisplayMode) {
        displayMode = mode
        UserDefaults.standard.set(mode.rawValue, forKey: "snapline_display_mode")
    }

    func refreshMe() async {
        do {
            let user = try await api.fetchMe()
            self.currentUser = user
            self.authError = nil
        } catch {
            self.authError = "Session expired"
            logout()
        }
    }

    func login(emailOrUsername: String, password: String) async {
        do {
            let resp = try await api.login(emailOrUsername: emailOrUsername, password: password)
            setToken(resp.token)
            currentUser = resp.user
            authError = nil
        } catch {
            authError = "Login failed"
        }
    }

    func register(username: String, email: String, password: String, displayName: String) async {
        do {
            let resp = try await api.register(username: username, email: email, password: password, displayName: displayName)
            setToken(resp.token)
            currentUser = resp.user
            authError = nil
        } catch {
            authError = "Registration failed"
        }
    }

    func logout() {
        token = nil
        currentUser = nil
        api.token = nil
        UserDefaults.standard.removeObject(forKey: "snapline_token")
    }

    private func setToken(_ token: String) {
        self.token = token
        self.api.token = token
        UserDefaults.standard.set(token, forKey: "snapline_token")
    }

    private func finishBoot() async {
        try? await Task.sleep(nanoseconds: 700_000_000)
        isBooting = false
    }
}
