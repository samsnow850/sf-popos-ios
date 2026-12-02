//
//  WatchSettingsView.swift
//  SF POPOS Watch Watch App
//

import SwiftUI

struct WatchSettingsPage: View {
    @EnvironmentObject private var store: WatchStore

    private var version: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 3) {
                        Label("watch.settings.sync".localized, systemImage: "arrow.triangle.2.circlepath")
                            .font(.footnote.weight(.semibold))
                        if let synced = store.lastSyncedAt {
                            Text(synced, style: .relative)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            + Text(" ")
                            + Text("watch.settings.ago".localized)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("watch.settings.not_synced".localized)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    NavigationLink("about_popos.title".localized) { WatchTextScreen(title: "about_popos.title".localized, text: "watch.about.text".localized) }
                    NavigationLink("watch.whats_new".localized) { WatchWhatsNewView() }
                    NavigationLink("button.privacy_policy".localized) {
                        WatchTextScreen(title: "button.privacy_policy".localized, text: "watch.privacy.text".localized)
                    }
                    NavigationLink("button.terms_conditions".localized) {
                        WatchTextScreen(title: "button.terms_conditions".localized, text: "watch.terms.text".localized)
                    }
                }

                Section {
                    Text("\("watch.settings.version".localized) \(version)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("tab.settings".localized)
        }
    }
}

struct WatchTextScreen: View {
    let title: String
    let text: String

    var body: some View {
        ScrollView {
            Text(text)
                .font(.footnote)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(title)
    }
}

struct WatchWhatsNewView: View {
    private let items = [
        "watch.new.1", "watch.new.2", "watch.new.3", "watch.new.4", "watch.new.5", "watch.new.6"
    ]

    var body: some View {
        List {
            Section("v3.5") {
                ForEach(items, id: \.self) { key in
                    Text(key.localized).font(.footnote)
                }
            }
        }
        .navigationTitle("watch.whats_new".localized)
    }
}
