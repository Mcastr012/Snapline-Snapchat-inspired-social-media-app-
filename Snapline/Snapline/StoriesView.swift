import SwiftUI

struct StoriesView: View {
    @EnvironmentObject var appState: AppState
    @State private var stories: [Story] = []
    @State private var isLoading = false
    @State private var selectedStory: Story?

    var body: some View {
        NavigationView {
            ZStack {
                ThemeBackground()
                List {
                    if stories.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 32))
                                .foregroundStyle(Theme.accent)
                            Text("No stories yet")
                                .font(.headline)
                            Text("Pull to refresh or post one from the Camera tab.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 200)
                        .listRowBackground(Color.clear)
                    } else {
                        ForEach(stories) { story in
                            StoryCard(story: story) {
                                selectedStory = story
                            }
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                                .padding(.vertical, 6)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    if story.userId == appState.currentUser?.id {
                                        Button(role: .destructive) {
                                            Task { await deleteStory(story) }
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                    }
                                }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .refreshable { await loadStories() }
                .navigationTitle("Stories")
                .toolbar {
                    Button("Refresh") { Task { await loadStories() } }
                }
            }
        }
        .task { await loadStories() }
        .sheet(item: $selectedStory) { story in
            StoryCommentsSheet(story: story)
                .environmentObject(appState)
        }
    }

    private func loadStories() async {
        isLoading = true
        do {
            stories = try await appState.api.fetchStories()
        } catch {
            stories = []
        }
        isLoading = false
    }

    private func deleteStory(_ story: Story) async {
        do {
            try await appState.api.deleteStory(id: story.id)
            stories.removeAll { $0.id == story.id }
        } catch {
            // ignore for now
        }
    }
}

private struct StoryCard: View {
    let story: Story
    var onComments: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(story.displayName)
                    .font(.headline)
                Text("@\(story.username)")
                    .foregroundStyle(.secondary)
            }

            AsyncImage(url: URL(string: story.mediaUrl)) { phase in
                switch phase {
                case .empty:
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 200)
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity, minHeight: 220)
                        .clipped()
                        .cornerRadius(12)
                case .failure:
                    Color.gray.frame(height: 200).overlay(Text("Failed to load"))
                @unknown default:
                    EmptyView()
                }
            }

            if let caption = story.caption {
                Text(caption)
                    .font(.subheadline)
            }

            HStack {
                Button {
                    onComments()
                } label: {
                    Label("Comments", systemImage: "text.bubble")
                        .font(.subheadline.bold())
                }
                .buttonStyle(.bordered)

                Spacer()
            }

            TimelineView(.periodic(from: .now, by: 60)) { _ in
                Text("Expires in \(remainingText(from: story.expiresAt))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .snapCard()
    }

    private func remainingText(from iso: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let expiry = formatter.date(from: iso) ?? ISO8601DateFormatter().date(from: iso) ?? Date()
        let seconds = max(0, Int(expiry.timeIntervalSinceNow))
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }
}

private struct StoryCommentsSheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss
    let story: Story

    @State private var comments: [StoryComment] = []
    @State private var text = ""
    @State private var isSending = false
    @State private var errorText: String? = nil

    var body: some View {
        NavigationView {
            ZStack {
                ThemeBackground()
                VStack(spacing: 0) {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            if comments.isEmpty {
                                Text("No comments yet. Be the first to say something.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.top, 12)
                            } else {
                                ForEach(comments) { comment in
                                    HStack(alignment: .top, spacing: 10) {
                                        Circle()
                                            .fill(Theme.accent.opacity(0.15))
                                            .frame(width: 36, height: 36)
                                            .overlay(
                                                Text(initials(for: comment.user.displayName))
                                                    .font(.caption.bold())
                                                    .foregroundStyle(Theme.accent)
                                            )

                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(comment.user.displayName)
                                                .font(.subheadline.bold())
                                            Text(comment.body)
                                                .font(.subheadline)
                                            Text(timeAgo(from: comment.createdAt))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                    }
                                    .snapCard()
                                }
                            }
                        }
                        .padding()
                    }

                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            TextField("Add a comment...", text: $text)
                                .textFieldStyle(.roundedBorder)
                                .submitLabel(.send)
                                .onSubmit { Task { await send() } }
                            Button("Send") {
                                Task { await send() }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty || isSending)
                        }
                        if let errorText {
                            Text(errorText)
                                .font(.caption)
                                .foregroundStyle(.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 12)
                    .background(Theme.card)
                }
            }
            .navigationTitle("Comments")
            .toolbar {
                Button("Close") { dismiss() }
            }
        }
        .task { await load() }
    }

    private func load() async {
        do {
            comments = try await appState.api.fetchStoryComments(storyId: story.id)
            errorText = nil
        } catch {
            comments = []
            errorText = "Could not load comments."
        }
    }

    private func send() async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isSending = true
        errorText = nil
        do {
            let comment = try await appState.api.addStoryComment(storyId: story.id, text: trimmed)
            comments.append(comment)
            text = ""
            await load()
        } catch {
            errorText = "Could not post comment. Make sure the backend is running."
        }
        isSending = false
    }

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ")
        let first = parts.first?.first.map(String.init) ?? ""
        let second = parts.dropFirst().first?.first.map(String.init) ?? ""
        let result = (first + second).uppercased()
        return result.isEmpty ? "SL" : result
    }

    private func timeAgo(from iso: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = formatter.date(from: iso) ?? ISO8601DateFormatter().date(from: iso) ?? Date()
        let seconds = Int(Date().timeIntervalSince(date))
        if seconds < 60 { return "Just now" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes)m ago" }
        let hours = minutes / 60
        return "\(hours)h ago"
    }
}
