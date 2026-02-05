import SwiftUI

struct SplashView: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            ThemeBackground()
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(Theme.accent.opacity(0.25))
                        .frame(width: 180, height: 180)
                        .blur(radius: 28)
                        .scaleEffect(animate ? 1.08 : 0.92)
                        .opacity(animate ? 0.55 : 0.25)
                        .animation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true), value: animate)

                    LogoMark(size: 110)
                        .scaleEffect(animate ? 1.06 : 0.96)
                        .shadow(color: Theme.accent.opacity(0.35), radius: 18, x: 0, y: 8)
                        .animation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: animate)
                }

                Text("Snapline")
                    .font(.title.bold())
                    .foregroundStyle(Theme.accentDark)

                Text("Loading...")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear { animate = true }
    }
}

#Preview {
    SplashView()
}
