import SwiftUI

extension Notification.Name {
    static let chatDidChange = Notification.Name("chatDidChange")
}

struct ChatListView: View {
    @EnvironmentObject var appState: AppState
    @State private var chats: [Chat] = []
    @State private var friends: [User] = []
    @State private var friendRequests: [FriendRequest] = []
    @State private var searchText = ""

    @State private var showAddFriend = false
    @State private var addQuery = ""
    @State private var addResults: [User] = []
    @State private var addError: String? = nil
    @State private var isSearching = false
    @State private var activeUser: User? = nil

    var body: some View {
        NavigationStack {
            ZStack {
                ThemeBackground()
                List {
                    if !friendRequests.isEmpty {
                        Section("Requests") {
                            ForEach(friendRequests) { request in
                                HStack(spacing: 12) {
                                    Circle()
                                        .fill(Theme.accent.opacity(0.15))
                                        .frame(width: 40, height: 40)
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
                                .snapCard()
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                                .padding(.vertical, 6)
                            }
                        }
                    }

                    if !filteredChats.isEmpty {
                        Section("Chats") {
                            ForEach(filteredChats) { chat in
                                Button {
                                    activeUser = chat.user
                                } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(chat.user.displayName).font(.headline)
                                        Text(chat.lastMessage.body)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    .snapCard()
                                }
                                .buttonStyle(.plain)
                                .contentShape(Rectangle())
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                                .padding(.vertical, 6)
                            }
                        }
                    }

                    Section("Friends") {
                        if filteredFriends.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: "person.2.fill")
                                    .font(.system(size: 28))
                                    .foregroundStyle(Theme.accent)
                                Text(searchText.isEmpty ? "No friends yet" : "No matches")
                                    .font(.headline)
                                Text("Search your friends and start a chat.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 140)
                            .listRowBackground(Color.clear)
                        } else {
                            ForEach(filteredFriends) { friend in
                                Button {
                                    activeUser = friend
                                } label: {
                                    HStack(spacing: 12) {
                                        Circle()
                                            .fill(Theme.accent.opacity(0.15))
                                            .frame(width: 40, height: 40)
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

                                        Spacer()

                                        Text("Message")
                                            .font(.subheadline.bold())
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(Theme.accent)
                                            .clipShape(Capsule())
                                    }
                                    .snapCard()
                                }
                                .buttonStyle(.plain)
                                .contentShape(Rectangle())
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                                .padding(.vertical, 6)
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .navigationTitle("Chat")
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button {
                            showAddFriend = true
                        } label: {
                            ZStack(alignment: .topTrailing) {
                                Image(systemName: "person.badge.plus")
                                if !friendRequests.isEmpty {
                                    Text("\(friendRequests.count)")
                                        .font(.caption2.bold())
                                        .foregroundStyle(.white)
                                        .padding(4)
                                        .background(Color.red)
                                        .clipShape(Circle())
                                        .offset(x: 8, y: -6)
                                }
                            }
                        }
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Refresh") { Task { await reloadAll() } }
                    }
                }
                .searchable(text: $searchText, prompt: "Search friends")
            }
            .navigationDestination(item: $activeUser) { user in
                ChatView(user: user)
            }
        }
        .task { await reloadAll() }
        .onAppear { Task { await reloadAll() } }
        .onReceive(NotificationCenter.default.publisher(for: .chatDidChange)) { _ in
            Task { await reloadAll() }
        }
        .navigationDestination(for: FriendProfileRoute.self) { route in
            FriendProfileView(user: route.user)
        }
        .sheet(isPresented: $showAddFriend) {
            AddFriendSheet(
                query: $addQuery,
                results: $addResults,
                errorText: $addError,
                isSearching: $isSearching,
                onSearch: { await searchUsers() },
                onSend: { user in await sendRequest(to: user) }
            )
        }
    }

    private var filteredChats: [Chat] {
        if searchText.isEmpty { return chats }
        let q = searchText.lowercased()
        return chats.filter { $0.user.displayName.lowercased().contains(q) || $0.user.username.lowercased().contains(q) }
    }

    private var filteredFriends: [User] {
        if searchText.isEmpty { return friends }
        let q = searchText.lowercased()
        return friends.filter { $0.displayName.lowercased().contains(q) || $0.username.lowercased().contains(q) }
    }

    private func reloadAll() async {
        await loadChats()
        await loadFriends()
        await loadRequests()
    }

    private func loadChats() async {
        do {
            chats = try await appState.api.fetchChats()
        } catch {
            chats = []
        }
    }

    private func loadFriends() async {
        do {
            friends = try await appState.api.fetchFriends()
        } catch {
            friends = []
        }
    }

    private func loadRequests() async {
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
        } catch {
            // ignore for now
        }
    }

    private func searchUsers() async {
        let trimmed = addQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            addResults = []
            return
        }
        isSearching = true
        addError = nil
        do {
            addResults = try await appState.api.searchUsers(query: trimmed)
        } catch {
            addError = "Search failed"
            addResults = []
        }
        isSearching = false
    }

    private func sendRequest(to user: User) async {
        do {
            try await appState.api.sendFriendRequest(userId: user.id)
        } catch {
            addError = "Request failed"
        }
        await loadRequests()
    }

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ")
        let first = parts.first?.first.map(String.init) ?? ""
        let second = parts.dropFirst().first?.first.map(String.init) ?? ""
        let result = (first + second).uppercased()
        return result.isEmpty ? "SL" : result
    }
}

private struct AddFriendSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var query: String
    @Binding var results: [User]
    @Binding var errorText: String?
    @Binding var isSearching: Bool

    var onSearch: () async -> Void
    var onSend: (User) async -> Void

    var body: some View {
        NavigationView {
            ZStack {
                ThemeBackground()
                List {
                    Section("Find friends") {
                        HStack {
                            TextField("Search by username", text: $query)
                                .textFieldStyle(.roundedBorder)
                                .submitLabel(.search)
                                .onSubmit { Task { await onSearch() } }
                            Button("Search") { Task { await onSearch() } }
                                .buttonStyle(.borderedProminent)
                        }

                        if isSearching {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        }

                        if let errorText {
                            Text(errorText)
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }

                    Section("Results") {
                        if results.isEmpty {
                            Text("No users yet")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(results) { user in
                                HStack(spacing: 12) {
                                    Circle()
                                        .fill(Theme.accent.opacity(0.15))
                                        .frame(width: 40, height: 40)
                                        .overlay(
                                            Text(initials(for: user.displayName))
                                                .font(.subheadline.bold())
                                                .foregroundStyle(Theme.accent)
                                        )

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(user.displayName)
                                            .font(.headline)
                                        Text("@\(user.username)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    Button("Add") {
                                        Task { await onSend(user) }
                                    }
                                    .buttonStyle(.borderedProminent)
                                }
                                .snapCard()
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                                .padding(.vertical, 6)
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .navigationTitle("Add Friends")
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Close") { dismiss() }
                    }
                }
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

struct ChatView: View {
    @EnvironmentObject var appState: AppState
    let user: User

    @State private var messages: [Message] = []
    @State private var text = ""

    var body: some View {
        ZStack {
            ThemeBackground()
            VStack {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        if messages.isEmpty {
                            Text("Say hi to \(user.displayName)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .padding(.top, 12)
                        }
                        ForEach(messages) { msg in
                            HStack {
                                if msg.senderId == appState.currentUser?.id {
                                    Spacer()
                                    MessageBubble(text: msg.body, isMe: true)
                                        .contextMenu {
                                            Button(role: .destructive) {
                                                Task { await deleteMessage(msg) }
                                            } label: {
                                                Label("Delete", systemImage: "trash")
                                            }
                                        }
                                } else {
                                    MessageBubble(text: msg.body, isMe: false)
                                    Spacer()
                                }
                            }
                        }
                    }
                    .padding()
                }
                .refreshable { await loadMessages() }

                HStack(spacing: 8) {
                    TextField("Message", text: $text)
                        .textFieldStyle(.roundedBorder)
                    Button("Send") { Task { await send() } }
                        .buttonStyle(.borderedProminent)
                }
                .padding()
                .background(Theme.card)
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                NavigationLink(value: FriendProfileRoute(user: user)) {
                    VStack(spacing: 2) {
                        Text(user.displayName)
                            .font(.headline)
                        Text("@\(user.username)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .task { await loadMessages() }
    }

    private func loadMessages() async {
        do {
            messages = try await appState.api.fetchMessages(with: user.id)
        } catch {
            messages = []
        }
    }

    private func send() async {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let messageText = text
        text = ""
        do {
            let message = try await appState.api.sendMessage(to: user.id, text: messageText)
            messages.append(message)
            NotificationCenter.default.post(name: .chatDidChange, object: nil)
        } catch {
            // no-op for now
        }
    }

    private func deleteMessage(_ message: Message) async {
        do {
            try await appState.api.deleteMessage(id: message.id)
            messages.removeAll { $0.id == message.id }
            NotificationCenter.default.post(name: .chatDidChange, object: nil)
        } catch {
            // ignore for now
        }
    }
}

private struct MessageBubble: View {
    let text: String
    let isMe: Bool

    var body: some View {
        Text(text)
            .foregroundStyle(.black)
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isMe ? Color.white : Color.white.opacity(0.92))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.black.opacity(0.08), lineWidth: 1)
                    )
            )
    }
}

private struct FriendProfileRoute: Hashable, Identifiable {
    let id: Int
    let user: User

    init(user: User) {
        self.user = user
        self.id = user.id
    }
}

private struct FriendProfileView: View {
    let user: User

    var body: some View {
        ZStack {
            ThemeBackground()
            VStack(spacing: 16) {
                Circle()
                    .fill(Theme.accent.opacity(0.15))
                    .frame(width: 96, height: 96)
                    .overlay(
                        Text(initials(for: user.displayName))
                            .font(.title.bold())
                            .foregroundStyle(Theme.accent)
                    )

                Text(user.displayName)
                    .font(.title.bold())
                Text("@\(user.username)")
                    .foregroundStyle(.secondary)
                Text(user.email)
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Spacer()
            }
            .padding()
        }
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ")
        let first = parts.first?.first.map(String.init) ?? ""
        let second = parts.dropFirst().first?.first.map(String.init) ?? ""
        let result = (first + second).uppercased()
        return result.isEmpty ? "SL" : result
    }
}
