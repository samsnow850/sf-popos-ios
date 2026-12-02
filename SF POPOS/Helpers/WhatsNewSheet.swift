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
        guard let last = UserDefaults.standard.string(forKey: lastVersionShownKey), !last.isEmpty else {
            // A fresh install has no previous release to compare with.
            markShown()
            return false
        }
        return last != currentAppVersion
    }

    static func markShown() {
        UserDefaults.standard.set(currentAppVersion, forKey: lastVersionShownKey)
    }

    static func resetForTesting() {
        UserDefaults.standard.removeObject(forKey: lastVersionShownKey)
    }

    static let releaseDate = "December 2, 2026"
    static let introduction = "Happy holidays! A little San Francisco fog never stopped us from getting festive."
    static let featureHeading = "New Features"
    static let feature = "Your Home Screen is getting a Christmas makeover. Open SF POPOS on iPhone or iPad from December 1 through 31 to see the new icon."
    static let closing = "As always, thanks for exploring San Francisco’s POPOS with us. Happy POPOS hunting!"
}

private struct WhatsNewSheetHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct WhatsNewSheet: View {
    @Environment(\.dismiss) private var dismiss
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
                HStack(alignment: .top) {
                    Text("App updated")
                        .font(.title2.bold())
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .background(Color(.tertiarySystemFill), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.primary)
                    .accessibilityLabel("button.close".localized)
                    .accessibilityIdentifier("whats-new-close")
                }
                Text(WhatsNewPresentation.releaseDate)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("SF POPOS \(WhatsNewPresentation.currentAppVersion) — here's what's new:")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }

            Text(WhatsNewPresentation.introduction)
                .fixedSize(horizontal: false, vertical: true)
            ChangelogSection(
                title: WhatsNewPresentation.featureHeading,
                items: [WhatsNewPresentation.feature]
            )
            Text(WhatsNewPresentation.closing)
                .fixedSize(horizontal: false, vertical: true)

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
