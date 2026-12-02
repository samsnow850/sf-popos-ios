import SwiftUI

// Lightweight "Image Coming Soon" card used in place of the photo for POPOS
// locations that don't yet have bundled imagery. Designed to match the existing
// 12pt rounded card aesthetic so it slots in cleanly on the home, favorites, and detail views.
//
// 3.5: the fill and text colors follow the app theme, so the placeholder matches dark mode
// instead of showing a bright gray block.
public struct LocationImagePlaceholderView: View {
    @Environment(\.colorScheme) private var colorScheme

    public var iconSize: CGFloat = 38
    public var showSubtitle: Bool = true
    /// Hide the "Photo Coming Soon" text for small thumbnails, leaving only the glyph.
    public var showTitle: Bool = true

    public init(iconSize: CGFloat = 38, showSubtitle: Bool = true, showTitle: Bool = true) {
        self.iconSize = iconSize
        self.showSubtitle = showSubtitle
        self.showTitle = showTitle
    }

    private var isDark: Bool { colorScheme == .dark }

    private var background: Color {
        isDark ? Color(red: 0x27 / 255, green: 0x2A / 255, blue: 0x30 / 255)
               : Color(red: 0xEA / 255, green: 0xEC / 255, blue: 0xEF / 255)
    }

    private var foreground: Color {
        isDark ? Color(red: 0x9C / 255, green: 0xA3 / 255, blue: 0xAF / 255)
               : Color(red: 0x6B / 255, green: 0x72 / 255, blue: 0x80 / 255)
    }

    public var body: some View {
        ZStack {
            background

            VStack(spacing: 8) {
                Image(systemName: "photo.fill")
                    .font(.system(size: iconSize, weight: .light))
                    .foregroundStyle(foreground)

                if showTitle {
                    Text("popos.image.coming_soon".localized)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(foreground)
                }

                if showSubtitle && showTitle {
                    Text("popos.image.coming_soon.subtitle".localized)
                        .font(.system(size: 12))
                        .foregroundStyle(foreground.opacity(0.85))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
