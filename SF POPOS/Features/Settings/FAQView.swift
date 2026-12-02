//
//  FAQView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import FirebaseAnalytics
import SwiftUI
import UIKit

// FAQ View with all questions and answers
struct FAQView: View {
    @State private var supportTopic: SupportEmailTopic?
    @State private var expandedItems: Set<String> = []
    @State private var faqSearchText = ""
    
    private var faqSearchQuery: String {
        faqSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    // All FAQ items with localization keys
    private var allFAQItems: [(key: String, question: String, answer: String, linkText: String?, supportTopic: SupportEmailTopic?, suffix: String)] {
        [
            ("free", "faq.question.free".localized, "faq.answer.free".localized, nil, nil, ""),
            ("different", "faq.question.different".localized, "faq.answer.different".localized, nil, nil, ""),
            ("more_popos", "faq.question.more_popos".localized, "faq.answer.more_popos".localized, nil, nil, ""),
            ("account", "faq.question.account".localized, "faq.answer.account".localized, nil, nil, ""),
            ("add_favorites", "faq.question.add_favorites".localized, "faq.answer.add_favorites".localized, nil, nil, ""),
            ("visited", "faq.question.visited".localized, "faq.answer.visited".localized, nil, nil, ""),
            ("map_vs_list", "faq.question.map_vs_list".localized, "faq.answer.map_vs_list".localized, nil, nil, ""),
            ("ratings", "faq.question.ratings".localized, "faq.answer.ratings".localized, nil, nil, ""),
            ("share", "faq.question.share".localized, "faq.answer.share".localized, nil, nil, ""),
            ("internet_required", "faq.question.internet_required".localized, "faq.answer.internet_required".localized, nil, nil, ""),
            ("offline", "faq.question.offline".localized, "faq.answer.offline".localized, nil, nil, ""),
            ("location_permission", "faq.question.location_permission".localized, "faq.answer.location_permission".localized, nil, nil, ""),
            ("map_visibility", "faq.question.map_visibility".localized, "faq.answer.map_visibility".localized, nil, nil, ""),
            ("map_location", "faq.question.map_location".localized, "faq.answer.map_location".localized, nil, nil, ""),
            ("widgets", "faq.question.widgets".localized, "faq.answer.widgets".localized, nil, nil, ""),
            ("apple_watch", "faq.question.apple_watch".localized, "faq.answer.apple_watch".localized, nil, nil, ""),
            ("language", "faq.question.language".localized, "faq.answer.language".localized, nil, nil, ""),
            ("notifications", "faq.question.notifications".localized, "faq.answer.notifications".localized, nil, nil, ""),
            ("report_incorrect", "faq.question.report_incorrect".localized, "faq.answer.report_incorrect".localized, nil, nil, ""),
            ("bug", "faq.question.bug".localized, "faq.answer.bug".localized, "faq.answer.email.link".localized, .bug, "faq.answer.bug.suffix".localized),
            ("send_feedback", "faq.question.send_feedback".localized, "faq.answer.send_feedback".localized, "faq.answer.email.link".localized, .feedback, "faq.answer.send_feedback.suffix".localized),
            ("suggest_features", "faq.question.suggest_features".localized, "faq.answer.suggest_features".localized, "faq.answer.email.link".localized, .featureIdea, "faq.answer.suggest_features.suffix".localized),
            ("contact_developer", "faq.question.contact_developer".localized, "faq.answer.contact_developer".localized, "faq.answer.email.link".localized, .general, "faq.answer.contact_developer.suffix".localized),
            ("slow", "faq.question.slow".localized, "faq.answer.slow".localized, nil, nil, ""),
            ("reset_app", "faq.question.reset_app".localized, "faq.answer.reset_app".localized, nil, nil, ""),
            ("update_frequency", "faq.question.update_frequency".localized, "faq.answer.update_frequency".localized, nil, nil, "")
        ]
    }
    
    /// FAQ entries matching the search query (questions, answers, and link labels).
    private var displayedFAQItems: [(key: String, question: String, answer: String, linkText: String?, supportTopic: SupportEmailTopic?, suffix: String)] {
        guard !faqSearchQuery.isEmpty else { return allFAQItems }
        return allFAQItems.filter { item in
            item.question.localizedCaseInsensitiveContains(faqSearchQuery) ||
            item.answer.localizedCaseInsensitiveContains(faqSearchQuery) ||
            (item.linkText?.localizedCaseInsensitiveContains(faqSearchQuery) ?? false) ||
            item.suffix.localizedCaseInsensitiveContains(faqSearchQuery)
        }
    }
    
    var body: some View {
        List {
            Section {
                if displayedFAQItems.isEmpty && !faqSearchQuery.isEmpty {
                    ContentUnavailableView.search(text: faqSearchText)
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(Array(displayedFAQItems.enumerated()), id: \.element.key) { _, item in
                        DisclosureGroup(
                            isExpanded: Binding(
                                get: { expandedItems.contains(item.key) },
                                set: { isExpanded in
                                    if isExpanded {
                                        expandedItems.insert(item.key)
                                    } else {
                                        expandedItems.remove(item.key)
                                    }
                                }
                            )
                        ) {
                            FAQItem(
                                question: item.question,
                                answer: item.answer,
                                linkText: item.linkText,
                                suffix: item.suffix,
                                onLinkTap: item.supportTopic.map { topic in { supportTopic = topic } }
                            )
                            .padding(.vertical, 4)
                        } label: {
                            Text(item.question)
                                .font(.headline)
                                .foregroundColor(.primary)
                        }
                    }
                }
            }
        }
        .hideTabBarWhenVisible()
        .analyticsScreen(name: "faq", class: "FAQView")
        .navigationTitle("nav.faq".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("nav.faq".localized)
                    .font(.body.weight(.regular))
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .searchable(text: $faqSearchText, prompt: "faq.search.prompt".localized)
        .supportEmailComposer(topic: $supportTopic)
    }
}

/// Opens `http`/`https` in `SFSafariViewController` via `.inAppSafariSheet`. Other schemes use the system handler (e.g. Mail for `mailto:`).
func openURL(_ url: URL, selectedURL: Binding<URL?>) {
    let scheme = url.scheme?.lowercased() ?? ""
    if scheme == "http" || scheme == "https" {
        selectedURL.wrappedValue = url
    } else {
        UIApplication.shared.open(url)
    }
}

// FAQ Item Component (answer only, question is in DisclosureGroup label)
struct FAQItem: View {
    let question: String
    let answer: String
    var linkText: String? = nil
    var suffix: String = ""
    var onLinkTap: (() -> Void)? = nil

    var body: some View {
        if let linkText, let onLinkTap {
            (Text(answer) + Text(linkText).foregroundColor(.primary).underline() + Text(suffix))
                .font(.body)
                .foregroundColor(.secondary)
                .onTapGesture(perform: onLinkTap)
                .accessibilityAddTraits(.isLink)
        } else {
            Text(answer)
                .font(.body)
                .foregroundColor(.secondary)
        }
    }
}
