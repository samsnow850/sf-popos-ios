//
//  FAQView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import UIKit

// FAQ View with all questions and answers
struct FAQView: View {
    @State private var selectedURL: URL?
    @State private var expandedItems: Set<String> = []
    @State private var faqSearchText = ""
    
    private var faqSearchQuery: String {
        faqSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    // All FAQ items with localization keys
    private var allFAQItems: [(key: String, question: String, answer: String, linkText: String?, linkURL: String?, suffix: String)] {
        [
            ("app_size", "faq.question.app_size".localized, "faq.answer.app_size".localized, nil, nil, ""),
            ("more_popos", "faq.question.more_popos".localized, "faq.answer.more_popos".localized, nil, nil, ""),
            ("send_feedback", "faq.question.send_feedback".localized, "faq.answer.send_feedback".localized, "faq.answer.send_feedback.link".localized, "https://forms.gle/fUgtzfSYU6FgvaXA7", ""),
            ("bug", "faq.question.bug".localized, "faq.answer.bug".localized, "faq.answer.bug.link".localized, "https://forms.gle/HyfWz5Q8TRmjZhov8", "faq.answer.bug.suffix".localized),
            ("location_permission", "faq.question.location_permission".localized, "faq.answer.location_permission".localized, nil, nil, ""),
            ("offline", "faq.question.offline".localized, "faq.answer.offline".localized, nil, nil, ""),
            ("map_visibility", "faq.question.map_visibility".localized, "faq.answer.map_visibility".localized, nil, nil, ""),
            ("update_frequency", "faq.question.update_frequency".localized, "faq.answer.update_frequency".localized, nil, nil, ""),
            ("add_favorites", "faq.question.add_favorites".localized, "faq.answer.add_favorites".localized, nil, nil, ""),
            ("share", "faq.question.share".localized, "faq.answer.share".localized, nil, nil, ""),
            ("report_incorrect", "faq.question.report_incorrect".localized, "faq.answer.report_incorrect".localized, "faq.answer.report_incorrect.link".localized, "https://forms.gle/XUqSAsoTzUbN46pQ6", "faq.answer.report_incorrect.suffix".localized),
            ("map_vs_list", "faq.question.map_vs_list".localized, "faq.answer.map_vs_list".localized, nil, nil, ""),
            ("free", "faq.question.free".localized, "faq.answer.free".localized, nil, nil, ""),
            ("internet_required", "faq.question.internet_required".localized, "faq.answer.internet_required".localized, nil, nil, ""),
            ("contact_developer", "faq.question.contact_developer".localized, "faq.answer.contact_developer".localized, "faq.answer.contact_developer.link".localized, "https://snowstudios.app/contact", "faq.answer.contact_developer.suffix".localized),
            ("suggest_features", "faq.question.suggest_features".localized, "faq.answer.suggest_features".localized, "faq.answer.suggest_features.link".localized, "https://forms.gle/jMyv6ZqpVirTncB5A", "faq.answer.suggest_features.suffix".localized),
            ("different", "faq.question.different".localized, "faq.answer.different".localized, nil, nil, ""),
            ("slow", "faq.question.slow".localized, "faq.answer.slow".localized, nil, nil, ""),
            ("notifications", "faq.question.notifications".localized, "faq.answer.notifications".localized, nil, nil, ""),
            ("map_location", "faq.question.map_location".localized, "faq.answer.map_location".localized, nil, nil, ""),
            ("reset_app", "faq.question.reset_app".localized, "faq.answer.reset_app".localized, nil, nil, "")
        ]
    }
    
    /// FAQ entries matching the search query (questions, answers, and link labels).
    private var displayedFAQItems: [(key: String, question: String, answer: String, linkText: String?, linkURL: String?, suffix: String)] {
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
                                linkURL: item.linkURL,
                                suffix: item.suffix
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
        .navigationTitle("nav.faq".localized)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $faqSearchText, prompt: "faq.search.prompt".localized)
        .inAppSafariSheet(url: $selectedURL)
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
    var linkURL: String? = nil
    var suffix: String = ""
    @State private var selectedURL: URL?
    
    var body: some View {
        if let linkText = linkText, let linkURL = linkURL, let url = URL(string: linkURL) {
            (Text(answer) + Text(" ") + Text(linkText).foregroundColor(.blue).underline() + Text(suffix))
                .font(.body)
                .foregroundColor(.secondary)
                .onTapGesture {
                    // Open link when tapped anywhere on the text
                    openURL(url, selectedURL: $selectedURL)
                }
                .inAppSafariSheet(url: $selectedURL)
        } else {
            Text(answer)
                .font(.body)
                .foregroundColor(.secondary)
        }
    }
}
