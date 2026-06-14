import SwiftUI

// Lightweight "Image Coming Soon" card used in place of the photo for POPOS
// locations that don't yet have bundled imagery. Designed to match the existing
// 12pt rounded card aesthetic so it slots in cleanly on the home, favorites, and detail views.
public struct LocationImagePlaceholderView: View {
    public var iconSize: CGFloat = 38
    public var showSubtitle: Bool = true

    public init(iconSize: CGFloat = 38, showSubtitle: Bool = true) {
        self.iconSize = iconSize
        self.showSubtitle = showSubtitle
    }

    public var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.gray.opacity(0.35), Color.gray.opacity(0.2)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 8) {
                Image(systemName: "photo.fill")
                    .font(.system(size: iconSize, weight: .light))
                    .foregroundStyle(.secondary)

                Text("popos.image.coming_soon".localized)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.secondary)

                if showSubtitle {
                    Text("popos.image.coming_soon.subtitle".localized)
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
            }
        }
    }
}
