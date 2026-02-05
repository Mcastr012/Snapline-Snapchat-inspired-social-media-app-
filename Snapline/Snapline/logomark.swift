import SwiftUI

struct LogoMark: View {
    var size: CGFloat = 88

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Theme.accent, Theme.accentDark],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)
                .shadow(color: Theme.softShadow, radius: 12, x: 0, y: 8)

            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .stroke(Color.white.opacity(0.3), lineWidth: 1)
                .frame(width: size * 0.78, height: size * 0.78)

            Text("S")
                .font(.system(size: size * 0.52, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: Color.black.opacity(0.15), radius: 4, x: 0, y: 2)

            Circle()
                .fill(Color.white.opacity(0.18))
                .frame(width: size * 0.18, height: size * 0.18)
                .offset(x: size * 0.22, y: -size * 0.22)
        }
    }
}

#Preview {
    LogoMark()
        .padding()
        .background(Theme.backgroundLight)
}
