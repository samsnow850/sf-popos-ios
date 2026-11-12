//
//  FeedbackListView.swift
//  SF POPOS
//
//  Created for admin feedback viewing
//

import SwiftUI

enum SortOrder: String, CaseIterable {
    case newest = "newest"
    case oldest = "oldest"
    
    var localized: String {
        switch self {
        case .newest:
            return "feedback.list.sort.newest".localized
        case .oldest:
            return "feedback.list.sort.oldest".localized
        }
    }
}

struct FeedbackListView: View {
    @ObservedObject private var feedbackManager = FeedbackManager.shared
    @State private var allFeedbacks: [FeedbackSubmission] = []
    @State private var filteredFeedbacks: [FeedbackSubmission] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var searchText = ""
    @State private var sortOrder: SortOrder = .newest
    /// When non-nil, only show feedback from this email (user's or contact email).
    @State private var filterByEmail: String? = nil
    
    /// Unique emails from all feedback (account email + contact email), sorted.
    private var uniqueEmails: [String] {
        var set = Set<String>()
        for f in allFeedbacks {
            if let e = f.email, !e.isEmpty { set.insert(e) }
            if let c = f.contactEmail, !c.isEmpty { set.insert(c) }
        }
        return set.sorted()
    }
    
    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let errorMessage = errorMessage {
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)
                            .foregroundColor(.orange)
                        Text("feedback.list.error".localized)
                            .font(.headline)
                        Text(errorMessage)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                        Button("button.retry".localized) {
                            loadFeedback()
                        }
                        .buttonStyle(.borderedProminent)
                        .foregroundStyle(Color(uiColor: .systemBackground))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if filteredFeedbacks.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "tray")
                            .font(.largeTitle)
                            .foregroundColor(.secondary)
                        Text(searchText.isEmpty ? "feedback.list.empty".localized : "feedback.list.no_results".localized)
                            .font(.headline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(filteredFeedbacks, id: \.id) { feedback in
                            NavigationLink(destination: FeedbackDetailView(feedback: feedback)) {
                                FeedbackRowView(feedback: feedback)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    deleteFeedback(feedback)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("feedback.list.title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .hideTabBarWhenVisible()
            .searchable(text: $searchText, prompt: "feedback.list.search.placeholder".localized)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Picker("feedback.list.sort.title".localized, selection: $sortOrder) {
                            ForEach(SortOrder.allCases, id: \.self) { order in
                                Text(order.localized).tag(order)
                            }
                        }
                        Menu {
                            Button {
                                filterByEmail = nil
                                filterFeedbacks()
                            } label: {
                                HStack {
                                    Text("feedback.list.filter_all".localized)
                                    if filterByEmail == nil { Image(systemName: "checkmark") }
                                }
                            }
                            if !uniqueEmails.isEmpty {
                                Divider()
                                ForEach(uniqueEmails, id: \.self) { email in
                                    Button {
                                        filterByEmail = email
                                        filterFeedbacks()
                                    } label: {
                                        HStack {
                                            Text(email)
                                            if filterByEmail == email { Image(systemName: "checkmark") }
                                        }
                                    }
                                }
                            }
                        } label: {
                            Label("feedback.list.filter_by_email".localized, systemImage: "envelope")
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                    }
                }
            }
            .refreshable {
                loadFeedback()
            }
            .onAppear {
                loadFeedback()
            }
            .onChange(of: searchText) { _, _ in
                filterFeedbacks()
            }
            .onChange(of: sortOrder) { _, _ in
                filterFeedbacks()
            }
            .onChange(of: filterByEmail) { _, _ in
                filterFeedbacks()
            }
        }
    }
    
    private func deleteFeedback(_ feedback: FeedbackSubmission) {
        feedbackManager.deleteFeedback(id: feedback.id) { result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    allFeedbacks.removeAll { $0.id == feedback.id }
                    filterFeedbacks()
                case .failure:
                    break
                }
            }
        }
    }
    
    private func loadFeedback() {
        isLoading = true
        errorMessage = nil
        
        feedbackManager.fetchAllFeedback { result in
            DispatchQueue.main.async {
                isLoading = false
                
                switch result {
                case .success(let fetchedFeedbacks):
                    allFeedbacks = fetchedFeedbacks
                    filterFeedbacks()
                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
    
    private func filterFeedbacks() {
        var filtered = allFeedbacks
        
        // Filter by selected email (user or contact email)
        if let email = filterByEmail, !email.isEmpty {
            filtered = filtered.filter { feedback in
                feedback.email == email || feedback.contactEmail == email
            }
        }
        
        // Apply search filter
        if !searchText.isEmpty {
            let searchLower = searchText.lowercased()
            filtered = filtered.filter { feedback in
                // Search in email
                if let email = feedback.email, email.lowercased().contains(searchLower) {
                    return true
                }
                // Search in contact email
                if let contactEmail = feedback.contactEmail, contactEmail.lowercased().contains(searchLower) {
                    return true
                }
                // Search in user ID
                if let userId = feedback.userId, userId.lowercased().contains(searchLower) {
                    return true
                }
                // Search in feedback content
                if let whatCouldBeBetter = feedback.whatCouldBeBetter, whatCouldBeBetter.lowercased().contains(searchLower) {
                    return true
                }
                if let featureToComeBack = feedback.featureToComeBack, featureToComeBack.lowercased().contains(searchLower) {
                    return true
                }
                return false
            }
        }
        
        // Apply sort
        filtered.sort { first, second in
            switch sortOrder {
            case .newest:
                return first.submittedAt > second.submittedAt
            case .oldest:
                return first.submittedAt < second.submittedAt
            }
        }
        
        filteredFeedbacks = filtered
    }
}

struct FeedbackRowView: View {
    let feedback: FeedbackSubmission
    @State private var showOpenEmailAlert = false
    @State private var emailToOpen: String?
    
    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }
    
    /// Email to show for "follow-up" (prefer contact email if they opted in, else account email).
    private var displayEmail: String? {
        if let c = feedback.contactEmail, !c.isEmpty { return c }
        return feedback.email
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(dateFormatter.string(from: feedback.submittedAt))
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                HStack(spacing: 4) {
                    ForEach(1...5, id: \.self) { rating in
                        Image(systemName: rating <= feedback.satisfactionRating ? "star.fill" : "star")
                            .foregroundColor(rating <= feedback.satisfactionRating ? .yellow : .gray)
                            .font(.caption)
                    }
                }
            }
            
            if let email = displayEmail {
                Button {
                    emailToOpen = email
                    showOpenEmailAlert = true
                } label: {
                    Text(email)
                        .font(.subheadline)
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.leading)
                }
                .buttonStyle(.plain)
                .neutralAlerts { host in
                    host
                        .alert("feedback.list.open_email_confirm".localized, isPresented: $showOpenEmailAlert) {
                            Button("feedback.list.open_email".localized) {
                                openInMail(email: emailToOpen ?? "")
                            }
                            Button("Cancel", role: .cancel) {
                                emailToOpen = nil
                            }
                        }
                }
            } else {
                Text("feedback.list.no_email".localized)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            if !feedback.deletionReasons.isEmpty {
                Text(feedback.deletionReasons.prefix(2).map { $0.localized }.joined(separator: ", "))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 4)
    }
    
    private func openInMail(email: String) {
        guard !email.isEmpty else { return }
        let subject = "Feedback for SF Popos app".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Feedback%20for%20SF%20Popos%20app"
        let mailto = "mailto:\(email)?subject=\(subject)"
        if let url = URL(string: mailto) {
            UIApplication.shared.open(url)
        }
        emailToOpen = nil
    }
}
