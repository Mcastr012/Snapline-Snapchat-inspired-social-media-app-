import SwiftUI
import UIKit

struct ProfileView: View {
    @EnvironmentObject var appState: AppState
    @State private var storyCount = 0
    @State private var friendCount = 0
    @State private var friends: [User] = []
    @State private var friendRequests: [FriendRequest] = []
    @State private var showFriends = false
    @State private var profileImage: UIImage? = nil
    @State private var showPhotoOptions = false
    @State private var activePicker: ProfilePhotoPicker? = nil
    @State private var saveToRoll = true
    @State private var allowReplies = true
    @State private var copiedNotice = false
    @State private var showNotifications = false

    var body: some View {
        ZStack {
            ThemeBackground()
            ScrollView {
                if let user = appState.currentUser {
                    VStack(spacing: 16) {
                        headerCard(for: user)

                        HStack(spacing: 12) {
                            statCard(value: storyCount, label: "Stories")
                            Button {
                                showFriends = true
                            } label: {
                                statCard(value: friendCount, label: "Friends")
                            }
                            .buttonStyle(.plain)
                        }

                        friendRequestsCard

                        VStack(spacing: 12) {
                            Toggle("Save snaps to camera roll", isOn: $saveToRoll)
                            Toggle("Allow story replies", isOn: $allowReplies)
                        }
                        .snapCard()

                        VStack(spacing: 12) {
                            Picker("Appearance", selection: Binding(
                                get: { appState.displayMode },
                                set: { appState.setDisplayMode($0) }
                            )) {
                                ForEach(DisplayMode.allCases) { mode in
                                    Text(mode.label).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                        .snapCard()

                        actionCard(for: user)
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 24)
                } else {
                    Text("Not signed in")
                        .padding()
                }
            }
        }
        .task { await loadStats() }
        .sheet(isPresented: $showFriends) {
            FriendsListView(friends: friends)
        }
        .confirmationDialog("Profile Photo", isPresented: $showPhotoOptions, titleVisibility: .visible) {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button("Take Photo") { activePicker = .camera }
            }
            Button("Choose from Library") { activePicker = .library }
            if profileImage != nil {
                Button("Remove Photo", role: .destructive) { removeProfileImage() }
            }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(item: $activePicker) { picker in
            ImagePicker(sourceType: picker.sourceType) { image in
                setProfileImage(image)
            }
        }
        .sheet(isPresented: $showNotifications) {
            NotificationsSheet()
        }
        .onAppear { loadProfileImage() }
    }

    private func headerCard(for user: User) -> some View {
        VStack(spacing: 14) {
            HStack {
                Button {
                    showNotifications = true
                } label: {
                    Image(systemName: "bell")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(10)
                        .background(Theme.accent.opacity(0.75))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)

                Spacer()
            }

            ZStack {
                Circle()
                    .fill(Theme.accent.opacity(0.12))
                    .frame(width: 96, height: 96)
                Circle()
                    .stroke(Theme.accent.opacity(0.25), lineWidth: 2)
                    .frame(width: 96, height: 96)

                if let profileImage {
                    Image(uiImage: profileImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 88, height: 88)
                        .clipShape(Circle())
                } else {
                    Text(initials(for: user.displayName))
                        .font(.title.bold())
                        .foregroundStyle(Theme.accent)
                }
            }

            Button("Edit Photo") {
                showPhotoOptions = true
            }
            .buttonStyle(.borderedProminent)

            VStack(spacing: 6) {
                Text(user.displayName)
                    .font(.title.bold())
                Text("@\(user.username)")
                    .foregroundStyle(.secondary)
                Text(user.email)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 10)
        .snapCard()
    }

    private func statCard(value: Int, label: String) -> some View {
        VStack(spacing: 6) {
            Text("\(value)")
                .font(.title2.bold())
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .snapCard()
    }

    private var friendRequestsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Friend Requests")
                .font(.headline)
            if friendRequests.isEmpty {
                Text("No pending requests")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(friendRequests) { request in
                    HStack(spacing: 12) {
                        Circle()
                            .fill(Theme.accent.opacity(0.15))
                            .frame(width: 44, height: 44)
                            .overlay(
                                Text(initials(for: request.user.displayName))
                                    .font(.subheadline.bold())
                                    .foregroundStyle(Theme.accent)
                            )

                        VStack(alignment: .leading, spacing: 2) {
                            Text(request.user.displayName)
                                .font(.headline)
                            Text("@\(request.user.username)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()

                        Button("Accept") {
                            Task { await respondToRequest(request, accept: true) }
                        }
                        .buttonStyle(.borderedProminent)

                        Button("Decline", role: .destructive) {
                            Task { await respondToRequest(request, accept: false) }
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
        .snapCard()
    }

    private func actionCard(for user: User) -> some View {
        VStack(spacing: 10) {
            Button("Copy username") {
                UIPasteboard.general.string = user.username
                copiedNotice = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                    copiedNotice = false
                }
            }
            .buttonStyle(.borderedProminent)

            if copiedNotice {
                Text("Copied!")
                    .font(.caption)
                    .foregroundStyle(Theme.accent)
            }

            Button("Log Out") { appState.logout() }
                .buttonStyle(.bordered)
        }
        .snapCard()
    }

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ")
        let first = parts.first?.first.map(String.init) ?? ""
        let second = parts.dropFirst().first?.first.map(String.init) ?? ""
        let result = (first + second).uppercased()
        return result.isEmpty ? "SL" : result
    }

    private func loadStats() async {
        guard let me = appState.currentUser else { return }
        do {
            let stories = try await appState.api.fetchStories()
            storyCount = stories.filter { $0.userId == me.id }.count
        } catch {
            storyCount = 0
        }
        do {
            friends = try await appState.api.fetchFriends()
            friendCount = friends.count
        } catch {
            friendCount = 0
        }
        do {
            friendRequests = try await appState.api.fetchFriendRequests()
        } catch {
            friendRequests = []
        }
    }

    private func respondToRequest(_ request: FriendRequest, accept: Bool) async {
        do {
            if accept {
                try await appState.api.acceptFriendRequest(userId: request.user.id)
            } else {
                try await appState.api.declineFriendRequest(userId: request.user.id)
            }
            friendRequests.removeAll { $0.id == request.id }
            friends = try await appState.api.fetchFriends()
            friendCount = friends.count
        } catch {
            // ignore for now
        }
    }

    private var profileImageURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("snapline_profile.jpg")
    }

    private func loadProfileImage() {
        guard let data = try? Data(contentsOf: profileImageURL),
              let image = UIImage(data: data) else { return }
        profileImage = image
    }

    private func setProfileImage(_ image: UIImage) {
        profileImage = image
        if let data = image.jpegData(compressionQuality: 0.85) {
            try? data.write(to: profileImageURL, options: .atomic)
        }
    }

    private func removeProfileImage() {
        profileImage = nil
        try? FileManager.default.removeItem(at: profileImageURL)
    }
}

private struct NotificationsSheet: View {
    var body: some View {
        NavigationView {
            ZStack {
                ThemeBackground()
                VStack(spacing: 12) {
                    Image(systemName: "bell.badge")
                        .font(.system(size: 36))
                        .foregroundStyle(Theme.accent)
                    Text("No new notifications")
                        .font(.headline)
                    Text("You’re all caught up.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle("Notifications")
        }
    }
}

private struct FriendsListView: View {
    let friends: [User]

    var body: some View {
        NavigationView {
            ZStack {
                ThemeBackground()
                List {
                    if friends.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "person.2.fill")
                                .font(.system(size: 30))
                                .foregroundStyle(Theme.accent)
                            Text("No friends yet")
                                .font(.headline)
                            Text("Send requests to start connecting.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 180)
                        .listRowBackground(Color.clear)
                    } else {
                        ForEach(friends) { friend in
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(Theme.accent.opacity(0.15))
                                    .frame(width: 44, height: 44)
                                    .overlay(
                                        Text(initials(for: friend.displayName))
                                            .font(.subheadline.bold())
                                            .foregroundStyle(Theme.accent)
                                    )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(friend.displayName)
                                        .font(.headline)
                                    Text("@\(friend.username)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .snapCard()
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                            .padding(.vertical, 6)
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .navigationTitle("Friends")
            }
        }
    }

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ")
        let first = parts.first?.first.map(String.init) ?? ""
        let second = parts.dropFirst().first?.first.map(String.init) ?? ""
        let result = (first + second).uppercased()
        return result.isEmpty ? "SL" : result
    }
}
