//
//  WatchSettingsView.swift
//  SF POPOS Watch Watch App
//

import SwiftUI

private enum WatchSettingsCopy {
    static let faq = """
    Does the Watch app need my iPhone?
    The Watch app can run on its own. Favorites sync when your iPhone is nearby and paired.

    Why does the app ask for location?
    Location is optional. When allowed, it sorts by distance and shows how far each POPOS is.

    Are hours always correct?
    Hours follow building rules and can change. Use them as a guide and check on site.

    Where are Terms, Privacy, and account settings?
    Open SF POPOS on your iPhone for the full legal text and account features.
    """

    /// Kept in sync with WhatsNewView on iOS (short summaries).
    static let changelog = """
    v1.7.1 — April 2026
    • Updated Settings page UI
    • Updated Account page
    • Updated profile picture support
    • Updated legal pages
    • Minor bug fixes and improvements
    • Apple Watch: Settings with FAQ, changelog, and legal

    v1.7.0 — March 2026
    • Sort and filter locations by amenities
    • Updated amenity icons
    • Share button moved to the top right
    • Minor bug fixes and improvements
    """

    static let terms = """
    SF POPOS is provided for general information and convenience only.

    Hours, access rules, and conditions at each space are set by property owners and the City of San Francisco. They can change without notice. Always follow on-site signage and staff direction.

    The app is not a substitute for your own judgment. You use location and map features at your own risk.

    THE APP IS PROVIDED “AS IS” WITHOUT WARRANTY OF ANY KIND. TO THE MAXIMUM EXTENT PERMITTED BY LAW, THE DEVELOPER IS NOT LIABLE FOR ANY DAMAGES ARISING FROM USE OF THE APP.
    """

    static let privacy = """
    On Apple Watch, this app runs mostly on-device. Location is used only to sort and show distances when you allow it; it is not sold.

    Favorites may sync with your iPhone through Apple’s Watch Connectivity when both devices are paired and reachable.

    For account or cloud features used on iPhone, see the privacy information in the main SF POPOS app on your phone.
    """

    static let acknowledgments = """
    Thanks to everyone who documents and maintains public spaces in San Francisco.

    Map and location features use Apple services on your devices. POPOS descriptions are compiled from public planning and design sources for educational use; verify details on site.
    """
}

struct WatchSettingsRootView: View {
    @Environment(\.dismiss) private var dismiss

    /// Same keys as iPhone (Xcode Marketing Version / Build).
    private var appMarketingVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "—"
    }

    private var appBuildNumber: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String) ?? "—"
    }

    var body: some View {
        NavigationStack {
            List {
                NavigationLink("FAQ") {
                    WatchSettingsTextScreen(title: "FAQ", text: WatchSettingsCopy.faq)
                }
                NavigationLink("Changelog") {
                    WatchSettingsTextScreen(title: "Changelog", text: WatchSettingsCopy.changelog)
                }
                NavigationLink("Terms of use") {
                    WatchSettingsTextScreen(title: "Terms of use", text: WatchSettingsCopy.terms)
                }
                NavigationLink("Privacy") {
                    WatchSettingsTextScreen(title: "Privacy", text: WatchSettingsCopy.privacy)
                }
                NavigationLink("Acknowledgments") {
                    WatchSettingsTextScreen(title: "Acknowledgments", text: WatchSettingsCopy.acknowledgments)
                }

                VStack(spacing: 10) {
                    Text("Version \(appMarketingVersion)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Build \(appBuildNumber)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    HStack(spacing: 4) {
                        Text("Made with")
                            .foregroundStyle(.secondary)
                        Image(systemName: "heart.fill")
                            .font(.caption2)
                            .foregroundStyle(.red)
                        Text("by Samuel Snow")
                            .foregroundStyle(.secondary)
                    }
                    .font(.caption2)
                }
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .padding(.vertical, 6)
                .listRowBackground(Color.clear)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityLabel("Done")
                }
            }
        }
    }
}

private struct WatchSettingsTextScreen: View {
    let title: String
    let text: String

    var body: some View {
        ScrollView {
            Text(text)
                .font(.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    WatchSettingsRootView()
}
