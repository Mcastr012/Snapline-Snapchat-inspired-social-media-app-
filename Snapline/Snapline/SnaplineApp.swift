import SwiftUI

@main
struct SnaplineApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .tint(Theme.accent)
                .preferredColorScheme(appState.preferredScheme)
        }
    }
}
