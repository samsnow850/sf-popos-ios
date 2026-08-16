//
//  WatchSettingsView.swift
//  SF POPOS Watch Watch App
//

import SwiftUI

// MARK: - Static Copy

private struct WatchFAQEntry: Identifiable {
    let id = UUID()
    let question: String
    let answer: String
}

/// Single source of truth for one historical changelog entry on the Watch.
/// Bullets are rendered as a tight unordered list inside the Changelog screen.
private struct WatchChangelogEntry: Identifiable {
    let id = UUID()
    let version: String
    let date: String
    let bullets: [String]
}

private enum WatchSettingsCopy {
    /// Frequently-asked questions for the Watch Settings → FAQ screen.
    /// Rendered with a divider between each Q & A so the structure is obvious on a small screen.
    static let faq: [WatchFAQEntry] = [
        WatchFAQEntry(
            question: "Does the Watch app need my iPhone?",
            answer: "The Watch app can run on its own. Favorites sync when your iPhone is nearby and paired."
        ),
        WatchFAQEntry(
            question: "Why does the app ask for location?",
            answer: "Location is optional. When allowed, it sorts by distance and shows how far each POPOS is."
        ),
        WatchFAQEntry(
            question: "Are hours always correct?",
            answer: "Hours follow building rules and can change. Use them as a guide and check on site."
        ),
        WatchFAQEntry(
            question: "Why do some locations show \"Photo Coming Soon\"?",
            answer: "We're still gathering imagery for newer POPOS. The location works the same — just no photo yet."
        ),
        WatchFAQEntry(
            question: "Where are Terms, Privacy, and account settings?",
            answer: "Open SF POPOS on your iPhone for the full legal text and account features."
        )
    ]

    /// Full changelog history mirrored from iOS, but the v1.8.0 entry only lists
    /// Watch-specific changes (per request — don't dump iOS-only bullets here).
    static let changelog: [WatchChangelogEntry] = [
        WatchChangelogEntry(
            version: "v1.8.2",
            date: "July 28, 2026",
            bullets: [
                "Redesigned Surprise Me loading on iPhone",
                "Crocker Galleria is open again"
            ]
        ),
        WatchChangelogEntry(
            version: "v1.8.1",
            date: "June 14, 2026",
            bullets: [
                "Report issues from iPhone location details",
                "Account and delete-account improvements on iPhone",
                "Favorites filter updates on iPhone",
                "iOS 17+ support on iPhone"
            ]
        ),
        WatchChangelogEntry(
            version: "v1.8.0",
            date: "May 7, 2026",
            bullets: [
                "Added 28 new POPOS locations",
                "Photo Coming Soon placeholders for locations without photos",
                "Compact Settings layout and full changelog in Settings",
                "FAQ, Privacy Policy, and hours overlay polish"
            ]
        ),
        WatchChangelogEntry(
            version: "v1.7.1",
            date: "April 28, 2026",
            bullets: [
                "Settings page added to the Watch app with FAQ, changelog, and legal",
                "Minor bug fixes and improvements"
            ]
        ),
        WatchChangelogEntry(
            version: "v1.7.0",
            date: "March 21, 2026",
            bullets: [
                "Sort and filter locations by amenities",
                "Updated amenity icons",
                "Minor bug fixes and improvements"
            ]
        ),
        WatchChangelogEntry(
            version: "v1.6.9",
            date: "February 20, 2026",
            bullets: [
                "Watch app stability improvements",
                "Other minor bug fixes"
            ]
        ),
        WatchChangelogEntry(
            version: "v1.6.8",
            date: "December 23, 2025",
            bullets: [
                "Added Daggett Park",
                "Smarter filters that exclude closed locations",
                "New filter for places that are open 24/7"
            ]
        ),
        WatchChangelogEntry(
            version: "v1.6.7",
            date: "December 15, 2025",
            bullets: [
                "Improved navigation flow on Watch",
                "Minor bugs and fixes"
            ]
        ),
        WatchChangelogEntry(
            version: "v1.6.6",
            date: "December 18, 2025",
            bullets: [
                "Refreshed list and detail UI",
                "Minor bugs and fixes"
            ]
        ),
        WatchChangelogEntry(
            version: "v1.6.5",
            date: "December 11, 2025",
            bullets: [
                "watchOS 11 support",
                "Bug fixes and improvements"
            ]
        ),
        WatchChangelogEntry(
            version: "v1.6.4",
            date: "November 25, 2025",
            bullets: [
                "First release of SF POPOS for Apple Watch",
                "Browse, favorite, and view location details right from your wrist"
            ]
        )
    ]

    static let terms = """
    SF POPOS is provided for general information and convenience only.

    Hours, access rules, and conditions at each space are set by property owners and the City of San Francisco. They can change without notice. Always follow on-site signage and staff direction.

    The app is not a substitute for your own judgment. You use location and map features at your own risk.

    THE APP IS PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND. TO THE MAXIMUM EXTENT PERMITTED BY LAW, THE DEVELOPER IS NOT LIABLE FOR ANY DAMAGES ARISING FROM USE OF THE APP.
    """

    static let privacyPolicy = """
    On Apple Watch, this app runs mostly on-device. Location is used only to sort and show distances when you allow it; it is not sold.

    Favorites may sync with your iPhone through Apple's Watch Connectivity when both devices are paired and reachable.

    For account or cloud features used on iPhone, see the privacy information in the main SF POPOS app on your phone.
    """

    static let acknowledgments = """
    Thanks to everyone who documents and maintains public spaces in San Francisco.

    Map and location features use Apple services on your devices. POPOS descriptions are compiled from public planning and design sources for educational use; verify details on site.
    """
}

// MARK: - Settings Root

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
                settingsRow(title: "FAQ") {
                    WatchFAQScreen()
                }
                settingsRow(title: "Changelog") {
                    WatchChangelogScreen()
                }
                settingsRow(title: "Terms of use") {
                    WatchSettingsTextScreen(title: "Terms of use", text: WatchSettingsCopy.terms)
                }
                settingsRow(title: "Privacy Policy") {
                    WatchSettingsTextScreen(title: "Privacy Policy", text: WatchSettingsCopy.privacyPolicy)
                }
                settingsRow(title: "Acknowledgments") {
                    WatchSettingsTextScreen(title: "Acknowledgments", text: WatchSettingsCopy.acknowledgments)
                }

                VStack(spacing: 4) {
                    Text("Version \(appMarketingVersion)  •  Build \(appBuildNumber)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    VStack(spacing: 2) {
                        Text("Made with")
                            .foregroundStyle(.secondary)
                        Image(systemName: "heart.fill")
                            .foregroundStyle(.red)
                        Text("by Samuel Snow")
                            .foregroundStyle(.secondary)
                    }
                    .font(.caption2)
                }
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .padding(.vertical, 4)
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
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

    /// Compact NavigationLink row — keeps the native chevron/highlight while
    /// trimming the default watchOS vertical padding so the menu reads denser.
    @ViewBuilder
    private func settingsRow<Destination: View>(
        title: String,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        NavigationLink(destination: destination) {
            Text(title)
                .font(.subheadline)
                .lineLimit(1)
        }
        .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12))
    }
}

// MARK: - FAQ Screen

private struct WatchFAQScreen: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(WatchSettingsCopy.faq.enumerated()), id: \.element.id) { index, entry in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(entry.question)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(.primary)

                        // Subtle hairline between Q and A within the same item.
                        Divider()
                            .opacity(0.5)

                        Text(entry.answer)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    if index < WatchSettingsCopy.faq.count - 1 {
                        // Heavier divider between questions for clear group separation.
                        Divider()
                            .padding(.vertical, 4)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
        }
        .navigationTitle("FAQ")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Changelog Screen

private struct WatchChangelogScreen: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(WatchSettingsCopy.changelog) { entry in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(entry.version)
                                .font(.caption)
                                .fontWeight(.semibold)
                                .foregroundStyle(.primary)
                            Spacer(minLength: 4)
                            Text(entry.date)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(entry.bullets, id: \.self) { bullet in
                                HStack(alignment: .top, spacing: 6) {
                                    Text("•")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    Text(bullet)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if entry.id != WatchSettingsCopy.changelog.last?.id {
                        Divider()
                            .padding(.vertical, 2)
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .navigationTitle("Changelog")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Plain Text Screen (Terms / Privacy / Acknowledgments)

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
