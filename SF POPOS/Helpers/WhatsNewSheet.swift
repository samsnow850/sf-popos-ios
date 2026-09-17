//
//  WhatsNewSheet.swift
//  SF POPOS
//

import SwiftUI

enum WhatsNewPresentation {
    /// Set to `false` to disable the post-update sheet for a release.
    static let isEnabled = true

    static let lastVersionShownKey = "lastWhatsNewVersionShown"

    static var currentAppVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0"
    }

    static var shouldShow: Bool {
        guard isEnabled else { return false }
        let last = UserDefaults.standard.string(forKey: lastVersionShownKey) ?? ""
        return last != currentAppVersion
    }

    static func markShown() {
        UserDefaults.standard.set(currentAppVersion, forKey: lastVersionShownKey)
    }

    static func resetForTesting() {
        UserDefaults.standard.removeObject(forKey: lastVersionShownKey)
    }

    static let highlights: [String] = [
        "Send a place from your Apple Watch to your iPhone",
        "Filter by photos on Apple Watch",
        "Create, rename, and delete collections from the Favorites tab",
        "Email support directly from the FAQ and Settings",
        "Redesigned the place details page with a cleaner layout and updated fonts",
        "Fixed the map not loading in collections",
        "Minor bug fixes"
    ]
}

private struct WhatsNewSheetHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct WhatsNewSheet: View {
    @State private var contentHeight: CGFloat = 280

    var body: some View {
        whatsNewContent
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: WhatsNewSheetHeightKey.self,
                        value: proxy.size.height
                    )
                }
            }
            .onPreferenceChange(WhatsNewSheetHeightKey.self) { contentHeight = $0 }
            .whatsNewSheetPresentation(height: contentHeight)
    }

    private var whatsNewContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("App updated")
                    .font(.title2.bold())
                Text("SF POPOS \(WhatsNewPresentation.currentAppVersion) — here's what's new:")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                ForEach(WhatsNewPresentation.highlights, id: \.self) { line in
                    HStack(alignment: .top, spacing: 8) {
                        Text("•")
                            .font(.body)
                            .foregroundStyle(.secondary)
                        Text(line)
                            .font(.body)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        // Enough room to clear the drag indicator without making the sheet feel empty.
        .padding(.top, 26)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private extension View {
    /// Single fixed detent sized to content — not draggable between heights.
    @ViewBuilder
    func whatsNewSheetPresentation(height: CGFloat) -> some View {
        let detentHeight = max(height, 1)
        if #available(iOS 18.0, *) {
            presentationSizing(.fitted)
                .presentationDetents([.height(detentHeight)])
                .presentationDragIndicator(.visible)
                .presentationContentInteraction(.scrolls)
        } else {
            presentationDetents([.height(detentHeight)])
                .presentationDragIndicator(.visible)
        }
    }
}

#Preview {
    WhatsNewSheet()
}
