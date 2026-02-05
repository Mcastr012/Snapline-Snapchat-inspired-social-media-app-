import Foundation
import UIKit

enum APIError: Error {
    case invalidURL
    case invalidResponse
    case server(String)
}

final class APIClient {
    private let baseURL: String
    var token: String?

    init(baseURL: String) {
        self.baseURL = baseURL
    }

    private func makeRequest(_ path: String, method: String = "GET", body: Data? = nil, contentType: String = "application/json") throws -> URLRequest {
        guard let url = URL(string: baseURL + path) else { throw APIError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = method
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        return request
    }

    private func decode<T: Decodable>(_ data: Data, _ type: T.Type) throws -> T {
        return try JSONDecoder().decode(type, from: data)
    }

    func register(username: String, email: String, password: String, displayName: String) async throws -> AuthResponse {
        let payload = ["username": username, "email": email, "password": password, "displayName": displayName]
        let data = try JSONSerialization.data(withJSONObject: payload, options: [])
        let request = try makeRequest("/auth/register", method: "POST", body: data)
        let (respData, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse else { throw APIError.invalidResponse }
        if http.statusCode >= 400 {
            throw APIError.server(String(data: respData, encoding: .utf8) ?? "Server error")
        }
        return try decode(respData, AuthResponse.self)
    }

    func login(emailOrUsername: String, password: String) async throws -> AuthResponse {
        let payload = ["emailOrUsername": emailOrUsername, "password": password]
        let data = try JSONSerialization.data(withJSONObject: payload, options: [])
        let request = try makeRequest("/auth/login", method: "POST", body: data)
        let (respData, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse else { throw APIError.invalidResponse }
        if http.statusCode >= 400 {
            throw APIError.server(String(data: respData, encoding: .utf8) ?? "Server error")
        }
        return try decode(respData, AuthResponse.self)
    }

    func fetchMe() async throws -> User {
        let request = try makeRequest("/auth/me")
        let (respData, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, http.statusCode < 400 else { throw APIError.invalidResponse }
        let wrapper = try JSONDecoder().decode([String: User].self, from: respData)
        return wrapper["user"]!
    }

    func fetchFriends() async throws -> [User] {
        let request = try makeRequest("/friends")
        let (respData, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, http.statusCode < 400 else { throw APIError.invalidResponse }
        let wrapper = try JSONDecoder().decode([String: [User]].self, from: respData)
        return wrapper["friends"] ?? []
    }

    func fetchFriendRequests() async throws -> [FriendRequest] {
        let request = try makeRequest("/friends/requests")
        let (respData, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, http.statusCode < 400 else { throw APIError.invalidResponse }
        return try decode(respData, FriendRequestsResponse.self).requests
    }

    func acceptFriendRequest(userId: Int) async throws {
        let payload = ["userId": userId]
        let data = try JSONSerialization.data(withJSONObject: payload, options: [])
        let request = try makeRequest("/friends/accept", method: "POST", body: data)
        let (_, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, http.statusCode < 400 else { throw APIError.invalidResponse }
    }

    func declineFriendRequest(userId: Int) async throws {
        let payload = ["userId": userId]
        let data = try JSONSerialization.data(withJSONObject: payload, options: [])
        let request = try makeRequest("/friends/decline", method: "POST", body: data)
        let (_, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, http.statusCode < 400 else { throw APIError.invalidResponse }
    }

    func searchUsers(query: String) async throws -> [User] {
        let request = try makeRequest("/users/search?q=\(query)")
        let (respData, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, http.statusCode < 400 else { throw APIError.invalidResponse }
        let wrapper = try JSONDecoder().decode([String: [User]].self, from: respData)
        return wrapper["users"] ?? []
    }

    func sendFriendRequest(userId: Int) async throws {
        let payload = ["userId": userId]
        let data = try JSONSerialization.data(withJSONObject: payload, options: [])
        let request = try makeRequest("/friends/request", method: "POST", body: data)
        let (_, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse else { throw APIError.invalidResponse }
        if http.statusCode == 409 {
            return
        }
        guard http.statusCode < 400 else { throw APIError.invalidResponse }
    }

    func fetchStories() async throws -> [Story] {
        let request = try makeRequest("/stories/feed")
        let (respData, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, http.statusCode < 400 else { throw APIError.invalidResponse }
        return try decode(respData, StoriesResponse.self).stories
    }

    func uploadStory(image: UIImage, caption: String?, latitude: Double?, longitude: Double?) async throws -> Story {
        let boundary = "Boundary-\(UUID().uuidString)"
        let data = try makeMultipartImageBody(image: image, caption: caption, latitude: latitude, longitude: longitude, boundary: boundary)
        let request = try makeRequest("/stories", method: "POST", body: data, contentType: "multipart/form-data; boundary=\(boundary)")
        let (respData, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, http.statusCode < 400 else { throw APIError.invalidResponse }
        let wrapper = try JSONDecoder().decode([String: Story].self, from: respData)
        return wrapper["story"]!
    }

    func deleteStory(id: Int) async throws {
        let request = try makeRequest("/stories/\(id)", method: "DELETE")
        let (_, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, http.statusCode < 400 else { throw APIError.invalidResponse }
    }

    func fetchStoryComments(storyId: Int) async throws -> [StoryComment] {
        let request = try makeRequest("/stories/\(storyId)/comments")
        let (respData, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, http.statusCode < 400 else { throw APIError.invalidResponse }
        return try decode(respData, StoryCommentsResponse.self).comments
    }

    func addStoryComment(storyId: Int, text: String) async throws -> StoryComment {
        let payload = ["text": text]
        let data = try JSONSerialization.data(withJSONObject: payload, options: [])
        let request = try makeRequest("/stories/\(storyId)/comments", method: "POST", body: data)
        let (respData, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, http.statusCode < 400 else { throw APIError.invalidResponse }
        let wrapper = try JSONDecoder().decode([String: StoryComment].self, from: respData)
        return wrapper["comment"]!
    }

    func fetchChats() async throws -> [Chat] {
        let request = try makeRequest("/chats")
        let (respData, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, http.statusCode < 400 else { throw APIError.invalidResponse }
        return try decode(respData, ChatsResponse.self).chats
    }

    func fetchMessages(with userId: Int) async throws -> [Message] {
        let request = try makeRequest("/chats/\(userId)/messages")
        let (respData, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, http.statusCode < 400 else { throw APIError.invalidResponse }
        return try decode(respData, MessagesResponse.self).messages
    }

    func sendMessage(to userId: Int, text: String) async throws -> Message {
        let payload = ["text": text]
        let data = try JSONSerialization.data(withJSONObject: payload, options: [])
        let request = try makeRequest("/chats/\(userId)/messages", method: "POST", body: data)
        let (respData, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, http.statusCode < 400 else { throw APIError.invalidResponse }
        let wrapper = try JSONDecoder().decode([String: Message].self, from: respData)
        return wrapper["message"]!
    }

    func deleteMessage(id: Int) async throws {
        let request = try makeRequest("/messages/\(id)", method: "DELETE")
        let (_, resp) = try await URLSession.shared.data(for: request)
        guard let http = resp as? HTTPURLResponse, http.statusCode < 400 else { throw APIError.invalidResponse }
    }

    private func makeMultipartImageBody(image: UIImage, caption: String?, latitude: Double?, longitude: Double?, boundary: String) throws -> Data {
        guard let imageData = image.jpegData(compressionQuality: 0.85) else {
            throw APIError.invalidResponse
        }
        var body = Data()
        let lineBreak = "\r\n"

        body.append("--\(boundary)\(lineBreak)".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"media\"; filename=\"story.jpg\"\(lineBreak)".data(using: .utf8)!)
        body.append("Content-Type: image/jpeg\(lineBreak)\(lineBreak)".data(using: .utf8)!)
        body.append(imageData)
        body.append(lineBreak.data(using: .utf8)!)

        if let caption, !caption.isEmpty {
            body.append("--\(boundary)\(lineBreak)".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"caption\"\(lineBreak)\(lineBreak)".data(using: .utf8)!)
            body.append("\(caption)\(lineBreak)".data(using: .utf8)!)
        }

        if let latitude, let longitude {
            body.append("--\(boundary)\(lineBreak)".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"lat\"\(lineBreak)\(lineBreak)".data(using: .utf8)!)
            body.append("\(latitude)\(lineBreak)".data(using: .utf8)!)

            body.append("--\(boundary)\(lineBreak)".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"lon\"\(lineBreak)\(lineBreak)".data(using: .utf8)!)
            body.append("\(longitude)\(lineBreak)".data(using: .utf8)!)
        }

        body.append("--\(boundary)--\(lineBreak)".data(using: .utf8)!)
        return body
    }
}
