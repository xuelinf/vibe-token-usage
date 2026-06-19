import SwiftUI

struct VibeRadarLogo: View {
    let size: CGFloat

    var body: some View {
        VibeAssetImage(name: "vibe-radar-logo") {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(VibeColors.softSurface)
        }
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .stroke(.white.opacity(0.72), lineWidth: max(1, size * 0.025))
            }
            .shadow(color: VibeColors.logoShadow, radius: size * 0.18, x: 0, y: size * 0.08)
            .accessibilityLabel("AI航行日记")
    }
}
