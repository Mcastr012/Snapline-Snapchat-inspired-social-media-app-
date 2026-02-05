import Foundation

struct User: Codable, Identifiable, Hashable {
    let id: Int
    let username: String
    let email: String
    let displayName: String
    let avatarUrl: String?
    let createdAt: String
}

struct Story: Codable, Identifiable {
    let id: Int
    let userId: Int
    let username: String
    let displayName: String
    let mediaUrl: String
    let mediaType: String
    let caption: String?
    let createdAt: String
    let expiresAt: String
    let lat: Double?
    let lon: Double?
}

struct StoryComment: Codable, Identifiable {
    let id: Int
    let storyId: Int
    let body: String
    let createdAt: String
    let user: User
}

struct Message: Codable, Identifiable {
    let id: Int
    let senderId: Int
    let receiverId: Int
    let body: String
    let createdAt: String
}

struct Chat: Codable, Identifiable {
    var id: Int { user.id }
    let user: User
    let lastMessage: Message
}

struct AuthResponse: Codable {
    let token: String
    let user: User
}

struct FriendRequest: Codable, Identifiable {
    let id: Int
    let createdAt: String
    let user: User
}

struct StoriesResponse: Codable {
    let stories: [Story]
}

struct FriendRequestsResponse: Codable {
    let requests: [FriendRequest]
}

struct StoryCommentsResponse: Codable {
    let comments: [StoryComment]
}

struct ChatsResponse: Codable {
    let chats: [Chat]
}

struct MessagesResponse: Codable {
    let messages: [Message]
}
