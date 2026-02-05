import SwiftUI

struct MainTabView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            CameraScreen {
                selectedTab = 2
            }
            .tabItem { Label("Camera", systemImage: "camera.fill") }
            .tag(0)

            MapScreen()
                .tabItem { Label("Map", systemImage: "map.fill") }
                .tag(1)

            StoriesView()
                .tabItem { Label("Stories", systemImage: "sparkles") }
                .tag(2)

            ChatListView()
                .tabItem { Label("Chat", systemImage: "bubble.left.and.bubble.right.fill") }
                .tag(3)

            ProfileView()
                .tabItem { Label("Me", systemImage: "person.crop.circle") }
                .tag(4)
        }
    }
}
