import SwiftUI
import MapKit

struct MapScreen: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var locationManager = LocationManager()
    @State private var stories: [Story] = []
    @State private var selectedPin: StoryPin? = nil
    @State private var selectedFriend: FriendLocation? = nil
    @State private var searchText = ""
    @State private var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194),
        span: MKCoordinateSpan(latitudeDelta: 0.25, longitudeDelta: 0.25)
    )

    var body: some View {
        NavigationView {
            ZStack(alignment: .top) {
                Map(coordinateRegion: $region, interactionModes: .all, showsUserLocation: true, annotationItems: annotations) { item in
                    MapAnnotation(coordinate: item.coordinate) {
                        switch item.kind {
                        case .story(let pin):
                            Button {
                                selectedPin = pin
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(Theme.accent)
                                        .frame(width: 34, height: 34)
                                        .shadow(color: Theme.accent.opacity(0.35), radius: 6, x: 0, y: 3)
                                    Text("\(pin.stories.count)")
                                        .font(.caption.bold())
                                        .foregroundStyle(.white)
                                }
                            }
                        case .friend(let friend):
                            Button {
                                selectedFriend = friend
                                center(on: friend.coordinate)
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(Color.white)
                                        .frame(width: 30, height: 30)
                                        .overlay(
                                            Circle()
                                                .stroke(Theme.accent, lineWidth: 2)
                                        )
                                    Text(initials(for: friend.user.displayName))
                                        .font(.caption.bold())
                                        .foregroundStyle(Theme.accent)
                                }
                                .shadow(color: Color.black.opacity(0.15), radius: 4, x: 0, y: 2)
                            }
                        }
                    }
                }
                .ignoresSafeArea()

                VStack(spacing: 10) {
                    HStack {
                        Text("Snap Map")
                            .font(.largeTitle.bold())
                            .foregroundStyle(.white)

                        Spacer()

                        Button("Refresh") { Task { await loadStories() } }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.accentLight)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 6)

                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("Search friends on map", text: $searchText)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(.horizontal, 16)
                    .padding(.top, 0)

                    if !searchText.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            if filteredFriends.isEmpty {
                                Text("No friends with shared location")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(filteredFriends.prefix(5)) { friend in
                                    Button {
                                        selectedFriend = friend
                                        center(on: friend.coordinate)
                                    } label: {
                                        HStack {
                                            Circle()
                                                .fill(Theme.accent.opacity(0.15))
                                                .frame(width: 34, height: 34)
                                                .overlay(
                                                    Text(initials(for: friend.user.displayName))
                                                        .font(.caption.bold())
                                                        .foregroundStyle(Theme.accent)
                                                )
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(friend.user.displayName)
                                                    .font(.subheadline.bold())
                                                Text("@\(friend.user.username)")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                            Spacer()
                                            Text("Center")
                                                .font(.caption.bold())
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 6)
                                                .background(Theme.accent)
                                                .clipShape(Capsule())
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(12)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .padding(.horizontal, 16)
                    }

                    Spacer()
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear {
            locationManager.requestWhenInUse()
            updateRegion()
        }
        .onChange(of: locationManager.coordinate?.latitude) { _ in
            updateRegion()
        }
        .task { await loadStories() }
        .sheet(item: $selectedPin) { pin in
            PublicStoriesSheet(pin: pin)
        }
        .sheet(item: $selectedFriend) { friend in
            FriendStoriesSheet(friend: friend, stories: storiesForFriend(friend))
        }
    }

    private var pins: [StoryPin] {
        let base = locationManager.coordinate ?? region.center
        var bucket: [String: [Story]] = [:]

        for story in stories {
            let coord = coordinate(for: story, base: base)
            let key = "\(round(coord.latitude * 100) / 100)-\(round(coord.longitude * 100) / 100)"
            bucket[key, default: []].append(story)
        }

        return bucket.map { key, stories in
            let first = stories.first!
            let coord = coordinate(for: first, base: base)
            return StoryPin(id: key, coordinate: coord, stories: stories)
        }
    }

    private var friendLocations: [FriendLocation] {
        var latestByUser: [Int: Story] = [:]
        for story in stories {
            guard story.lat != nil, story.lon != nil else { continue }
            if let existing = latestByUser[story.userId] {
                if story.createdAt > existing.createdAt {
                    latestByUser[story.userId] = story
                }
            } else {
                latestByUser[story.userId] = story
            }
        }
        return latestByUser.values.map { story in
            FriendLocation(
                id: story.userId,
                user: User(
                    id: story.userId,
                    username: story.username,
                    email: "",
                    displayName: story.displayName,
                    avatarUrl: nil,
                    createdAt: story.createdAt
                ),
                coordinate: CLLocationCoordinate2D(latitude: story.lat!, longitude: story.lon!),
                lastStory: story
            )
        }
    }

    private var filteredFriends: [FriendLocation] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if query.isEmpty { return friendLocations }
        return friendLocations.filter {
            $0.user.displayName.lowercased().contains(query) || $0.user.username.lowercased().contains(query)
        }
    }

    private var annotations: [MapAnnotationItem] {
        var items: [MapAnnotationItem] = []
        items.append(contentsOf: pins.map { MapAnnotationItem(id: "story-\($0.id)", coordinate: $0.coordinate, kind: .story($0)) })
        items.append(contentsOf: friendLocations.map { MapAnnotationItem(id: "friend-\($0.id)", coordinate: $0.coordinate, kind: .friend($0)) })
        return items
    }

    private func coordinate(for story: Story, base: CLLocationCoordinate2D) -> CLLocationCoordinate2D {
        if let lat = story.lat, let lon = story.lon {
            return CLLocationCoordinate2D(latitude: lat, longitude: lon)
        }
        let offsetLat = Double((story.id % 100) - 50) / 1500.0
        let offsetLon = Double(((story.id * 7) % 100) - 50) / 1500.0
        return CLLocationCoordinate2D(latitude: base.latitude + offsetLat, longitude: base.longitude + offsetLon)
    }

    private func updateRegion() {
        if let coord = locationManager.coordinate {
            region.center = coord
        }
    }

    private func center(on coordinate: CLLocationCoordinate2D) {
        withAnimation {
            region.center = coordinate
        }
    }

    private func loadStories() async {
        do {
            stories = try await appState.api.fetchStories()
        } catch {
            stories = []
        }
    }

    private func storiesForFriend(_ friend: FriendLocation) -> [Story] {
        stories.filter { $0.userId == friend.user.id }
    }

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ")
        let first = parts.first?.first.map(String.init) ?? ""
        let second = parts.dropFirst().first?.first.map(String.init) ?? ""
        let result = (first + second).uppercased()
        return result.isEmpty ? "SL" : result
    }
}

struct StoryPin: Identifiable {
    let id: String
    let coordinate: CLLocationCoordinate2D
    let stories: [Story]
}

struct FriendLocation: Identifiable {
    let id: Int
    let user: User
    let coordinate: CLLocationCoordinate2D
    let lastStory: Story
}

struct MapAnnotationItem: Identifiable {
    let id: String
    let coordinate: CLLocationCoordinate2D
    let kind: AnnotationKind
}

enum AnnotationKind {
    case story(StoryPin)
    case friend(FriendLocation)
}

struct PublicStoriesSheet: View {
    let pin: StoryPin
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                ForEach(pin.stories) { story in
                    VStack(alignment: .leading, spacing: 8) {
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
                                    .frame(maxWidth: .infinity, minHeight: 160)
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFill()
                                    .frame(maxWidth: .infinity, minHeight: 160)
                                    .clipped()
                                    .cornerRadius(12)
                            case .failure:
                                Color.gray.frame(height: 160).overlay(Text("Failed to load"))
                            @unknown default:
                                EmptyView()
                            }
                        }
                    }
                    .snapCard()
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .padding(.vertical, 6)
                }
            }
            .listStyle(.plain)
            .navigationTitle("Public Stories")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

struct FriendStoriesSheet: View {
    let friend: FriendLocation
    let stories: [Story]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                ForEach(stories) { story in
                    VStack(alignment: .leading, spacing: 8) {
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
                                    .frame(maxWidth: .infinity, minHeight: 160)
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFill()
                                    .frame(maxWidth: .infinity, minHeight: 160)
                                    .clipped()
                                    .cornerRadius(12)
                            case .failure:
                                Color.gray.frame(height: 160).overlay(Text("Failed to load"))
                            @unknown default:
                                EmptyView()
                            }
                        }
                    }
                    .snapCard()
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .padding(.vertical, 6)
                }
            }
            .listStyle(.plain)
            .navigationTitle(friend.user.displayName)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

