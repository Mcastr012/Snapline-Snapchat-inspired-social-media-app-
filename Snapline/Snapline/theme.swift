import SwiftUI

enum Theme {
    static let accent = Color(red: 0.12, green: 0.52, blue: 0.95)
    static let accentDark = Color(red: 0.06, green: 0.34, blue: 0.78)
    static let accentLight = Color(red: 0.78, green: 0.88, blue: 1.0)

    static let backgroundLight = LinearGradient(
        colors: [
            Color(red: 0.95, green: 0.98, blue: 1.0),
            Color(red: 0.86, green: 0.93, blue: 1.0)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let backgroundDark = LinearGradient(
        colors: [
            Color(red: 0.06, green: 0.10, blue: 0.16),
            Color(red: 0.03, green: 0.06, blue: 0.12)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let card = Color(.secondarySystemBackground)
    static let cardStroke = Color.primary.opacity(0.06)
    static let softShadow = Color.black.opacity(0.08)
    static let pill = Color(red: 0.86, green: 0.93, blue: 1.0)
    static let bubbleMe = Color(red: 0.84, green: 0.92, blue: 1.0)
}

struct ThemeBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        (scheme == .dark ? Theme.backgroundDark : Theme.backgroundLight)
            .ignoresSafeArea()
    }
}

struct CardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding()
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Theme.cardStroke, lineWidth: 1)
            )
            .shadow(color: Theme.softShadow, radius: 10, x: 0, y: 6)
    }
}

extension View {
    func snapCard() -> some View {
        modifier(CardModifier())
    }
}
