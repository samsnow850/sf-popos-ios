//
//  AdminUpdateCheckInsView.swift
//  SF POPOS
//
//  Admin review dashboard for post-update check-in sentiment and user details.
//

import Charts
import FirebaseFirestore
import SwiftUI
import UIKit

private enum UpdateCheckInFilter: String, CaseIterable, Identifiable {
    case all
    case positive
    case neutral
    case negative

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "All"
        case .positive: "Positive"
        case .neutral: "Neutral"
        case .negative: "Negative"
        }
    }

    func matches(_ response: UpdateCheckInRecord) -> Bool {
        self == .all || response.sentiment.rawValue == rawValue
    }
}

private enum UpdateCheckInSortOption: String, CaseIterable, Identifiable {
    case newest = "Newest first"
    case oldest = "Oldest first"
    case positiveFirst = "Positive first"
    case negativeFirst = "Negative first"

    var id: String { rawValue }

    var title: String { rawValue }
}

private struct UpdateCheckInSlice: Identifiable {
    let sentiment: UpdateCheckInSentiment
    let count: Int

    var id: String { sentiment.rawValue }
}

struct AdminUpdateCheckInsView: View {
    @State private var responses: [UpdateCheckInRecord] = []
    @State private var hasLoaded = false
    @State private var errorMessage: String?
    @State private var selectedVersion = "All Versions"
    @State private var filter = UpdateCheckInFilter.all
    @State private var sortOption = UpdateCheckInSortOption.newest
    @State private var searchText = ""

    private var versions: [String] {
        Array(Set(responses.map(\.appVersion)))
            .sorted { $0.localizedStandardCompare($1) == .orderedDescending }
    }

    private var versionResponses: [UpdateCheckInRecord] {
        selectedVersion == "All Versions"
            ? responses
            : responses.filter { $0.appVersion == selectedVersion }
    }

    private var visibleResponses: [UpdateCheckInRecord] {
        let filtered = versionResponses.filter { response in
            guard filter.matches(response) else { return false }
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty else { return true }
            return [
                response.userLabel,
                response.email ?? "",
                response.uid,
                response.appVersion,
                response.sentiment.adminLabel
            ].contains { $0.localizedCaseInsensitiveContains(query) }
        }

        return filtered.sorted { a, b in
            switch sortOption {
            case .newest:
                return (a.createdAt ?? .distantPast) > (b.createdAt ?? .distantPast)
            case .oldest:
                return (a.createdAt ?? .distantPast) < (b.createdAt ?? .distantPast)
            case .positiveFirst:
                let rank: (UpdateCheckInSentiment) -> Int = {
                    switch $0 { case .positive: 3 case .neutral: 2 case .negative: 1 }
                }
                if rank(a.sentiment) != rank(b.sentiment) {
                    return rank(a.sentiment) > rank(b.sentiment)
                }
                return (a.createdAt ?? .distantPast) > (b.createdAt ?? .distantPast)
            case .negativeFirst:
                let rank: (UpdateCheckInSentiment) -> Int = {
                    switch $0 { case .negative: 3 case .neutral: 2 case .positive: 1 }
                }
                if rank(a.sentiment) != rank(b.sentiment) {
                    return rank(a.sentiment) > rank(b.sentiment)
                }
                return (a.createdAt ?? .distantPast) > (b.createdAt ?? .distantPast)
            }
        }
    }

    private var slices: [UpdateCheckInSlice] {
        UpdateCheckInSentiment.allCases.map { sentiment in
            UpdateCheckInSlice(
                sentiment: sentiment,
                count: versionResponses.filter { $0.sentiment == sentiment }.count
            )
        }
        .filter { $0.count > 0 }
    }

    var body: some View {
        List {
            if let errorMessage {
                ContentUnavailableView(
                    "Could not load check-ins",
                    systemImage: "exclamationmark.triangle",
                    description: Text(errorMessage)
                )
                .listRowBackground(Color.clear)
            } else if hasLoaded && responses.isEmpty {
                ContentUnavailableView(
                    "No check-ins yet",
                    systemImage: "chart.pie",
                    description: Text("Post-update responses will appear here.")
                )
                .listRowBackground(Color.clear)
            } else if hasLoaded {
                Section("Sentiment Breakdown") {
                    analytics
                }

                Section {
                    Picker("Release Version", selection: $selectedVersion) {
                        Text("All Versions").tag("All Versions")
                        ForEach(versions, id: \.self) { version in
                            Text("Version \(version)").tag(version)
                        }
                    }
                }

                AdminStatusFilters(options: UpdateCheckInFilter.allCases, selection: $filter) { $0.title }

                Section {
                    if visibleResponses.isEmpty {
                        ContentUnavailableView(
                            "No matches",
                            systemImage: "line.3.horizontal.decrease.circle",
                            description: Text("Try another version, sentiment, or search.")
                        )
                        .listRowBackground(Color.clear)
                    } else {
                        ForEach(visibleResponses) { response in
                            NavigationLink {
                                AdminUpdateCheckInDetailView(response: response) {
                                    await load()
                                }
                            } label: {
                                UpdateCheckInResponseRow(response: response)
                            }
                        }
                        .onDelete(perform: deleteResponses)
                    }
                } header: {
                    HStack {
                        Text("Responses (\(visibleResponses.count))")
                        Spacer()
                        Menu {
                            Picker("Sort by", selection: $sortOption) {
                                ForEach(UpdateCheckInSortOption.allCases) { option in
                                    Text(option.title).tag(option)
                                }
                            }
                        } label: {
                            Label(sortOption.title, systemImage: "arrow.up.arrow.down")
                                .font(.caption.weight(.medium))
                        }
                    }
                }
            }
        }
        .overlay {
            if !hasLoaded {
                ProgressView("Loading check-ins…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.background)
            }
        }
        .navigationTitle("Update Check-ins")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "Search people or versions")
        .task { await load() }
        .refreshable { await load() }
        .onChange(of: versions) { _, newVersions in
            if selectedVersion != "All Versions", !newVersions.contains(selectedVersion) {
                selectedVersion = "All Versions"
            }
        }
    }

    private var analytics: some View {
        VStack(spacing: 18) {
            ZStack {
                if slices.isEmpty {
                    Circle()
                        .stroke(Color.secondary.opacity(0.15), lineWidth: 28)
                        .padding(24)
                } else {
                    Chart(slices) { slice in
                        SectorMark(
                            angle: .value("Responses", slice.count),
                            innerRadius: .ratio(0.62),
                            angularInset: 2
                        )
                        .cornerRadius(4)
                        .foregroundStyle(slice.sentiment.color)
                    }
                    .chartLegend(.hidden)
                }

                VStack(spacing: 2) {
                    Text("\(versionResponses.count)")
                        .font(.title.bold())
                    Text("Responses")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(height: 210)

            HStack(spacing: 10) {
                ForEach(UpdateCheckInSentiment.allCases) { sentiment in
                    metric(for: sentiment)
                }
            }
        }
        .padding(.vertical, 8)
    }

    private func metric(for sentiment: UpdateCheckInSentiment) -> some View {
        let count = versionResponses.filter { $0.sentiment == sentiment }.count
        let percent = versionResponses.isEmpty
            ? 0
            : Int((Double(count) / Double(versionResponses.count) * 100).rounded())
        return VStack(spacing: 4) {
            Text(sentiment.emoji)
                .font(.title2)
            Text("\(count)")
                .font(.headline)
            Text("\(percent)%")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(sentiment.color.opacity(0.12))
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(sentiment.adminLabel), \(count), \(percent) percent")
    }

    private func load() async {
        errorMessage = nil
        do {
            responses = try await UpdateCheckInService.shared.listResponses()
        } catch {
            responses = []
            errorMessage = error.localizedDescription
        }
        hasLoaded = true
    }

    private func deleteResponses(at offsets: IndexSet) {
        let records = offsets.map { visibleResponses[$0] }
        Task {
            for record in records {
                try? await UpdateCheckInService.shared.deleteResponse(id: record.id)
            }
            await load()
        }
    }
}

private struct UpdateCheckInResponseRow: View {
    let response: UpdateCheckInRecord

    var body: some View {
        HStack(spacing: 12) {
            avatarView(photoURL: response.profilePhotoURL, size: 44)
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(response.userLabel)
                        .font(.headline)
                        .lineLimit(1)
                    Spacer()
                    if let createdAt = response.createdAt {
                        Text(createdAt, style: .relative)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                HStack(spacing: 6) {
                    Text(response.sentiment.emoji)
                    Text(response.sentiment.adminLabel)
                        .fontWeight(.semibold)
                        .foregroundStyle(response.sentiment.color)
                    Text("·")
                        .foregroundStyle(.secondary)
                    Text("v\(response.appVersion) (\(response.buildNumber))")
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)
            }
        }
        .padding(.vertical, 4)
    }

    private func avatarView(photoURL: String?, size: CGFloat) -> some View {
        Group {
            if let photoURL, let url = URL(string: photoURL) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        Image(systemName: "person.crop.circle.fill")
                            .resizable()
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

struct AdminUpdateCheckInDetailView: View {
    let response: UpdateCheckInRecord
    var onDeleted: (() async -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var userProfile: UserProfile?
    @State private var isLoadingProfile = false
    @State private var showDeleteConfirmation = false
    @State private var isDeleting = false

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    Text(response.sentiment.emoji)
                        .font(.system(size: 48))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(response.sentiment.adminLabel)
                            .font(.title2.bold())
                            .foregroundStyle(response.sentiment.color)
                        Text(response.userLabel)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)

                if let createdAt = response.createdAt {
                    LabeledContent(
                        "Submitted",
                        value: createdAt.formatted(date: .abbreviated, time: .shortened)
                    )
                }
                LabeledContent("Sentiment", value: response.sentiment.adminLabel)
                LabeledContent("Response", value: response.sentiment.title)
            }

            Section("Person") {
                HStack(spacing: 12) {
                    avatarView(photoURL: userProfile?.profilePictureURL ?? response.profilePhotoURL, size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(userProfile?.name ?? response.userLabel)
                            .font(.headline)
                        Text(response.isAnonymous ? "Guest / Anonymous User" : "Registered User")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                if let name = userProfile?.name ?? response.displayName, !name.isEmpty {
                    copyableRow("Name", name)
                }

                if let email = userProfile?.email ?? response.email, !email.isEmpty {
                    LabeledContent {
                        HStack(spacing: 8) {
                            Text(email)
                                .textSelection(.enabled)
                            Button {
                                openMail(email: email)
                            } label: {
                                Image(systemName: "envelope.fill")
                                    .font(.caption)
                            }
                            .buttonStyle(.borderless)
                        }
                    } label: {
                        Text("Email")
                    }
                    .contextMenu {
                        Button {
                            UIPasteboard.general.string = email
                        } label: {
                            Label("Copy Email", systemImage: "doc.on.doc")
                        }
                        Button {
                            openMail(email: email)
                        } label: {
                            Label("Send Email", systemImage: "envelope")
                        }
                    }
                } else {
                    copyableRow("Email", "—")
                }

                copyableRow("User ID", response.uid, monospaced: true)

                if let photoURL = userProfile?.profilePictureURL ?? response.profilePhotoURL {
                    copyableRow("Profile photo URL", photoURL, monospaced: true)
                }

                if let profile = userProfile {
                    if let createdAt = profile.createdAt {
                        LabeledContent("Member since", value: createdAt.formatted(date: .abbreviated, time: .shortened))
                    }
                    if !profile.signUpMethods.isEmpty {
                        LabeledContent("Sign-in method", value: profile.signUpMethods.joined(separator: ", "))
                    }
                    if let role = profile.role {
                        LabeledContent("Role", value: role)
                    }
                } else if isLoadingProfile {
                    HStack {
                        Text("Loading account details…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        ProgressView()
                    }
                }
            }

            Section("App") {
                LabeledContent("Version", value: response.appVersion)
                LabeledContent("Build", value: response.buildNumber)
                LabeledContent("Platform", value: response.platform.uppercased())
                LabeledContent("Source", value: response.source.replacingOccurrences(of: "_", with: " "))
                copyableRow("Check-in ID", response.id, monospaced: true)
            }
        }
        .navigationTitle("Check-in Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        UIPasteboard.general.string = fullDetails
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                    } label: {
                        Label("Copy all details", systemImage: "doc.on.doc")
                    }

                    if let email = userProfile?.email ?? response.email, !email.isEmpty {
                        Button {
                            openMail(email: email)
                        } label: {
                            Label("Email user", systemImage: "envelope")
                        }
                    }

                    Divider()

                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        Label("Delete check-in", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .confirmationDialog(
            "Delete Check-in?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete Check-in", role: .destructive) {
                Task {
                    isDeleting = true
                    try? await UpdateCheckInService.shared.deleteResponse(id: response.id)
                    await onDeleted?()
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will permanently remove this check-in submission from Firestore.")
        }
        .task {
            await fetchUserProfile()
        }
    }

    private func avatarView(photoURL: String?, size: CGFloat) -> some View {
        Group {
            if let photoURL, let url = URL(string: photoURL) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        Image(systemName: "person.crop.circle.fill")
                            .resizable()
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }

    private func fetchUserProfile() async {
        guard !response.isAnonymous, !response.uid.isEmpty else { return }
        isLoadingProfile = true
        defer { isLoadingProfile = false }
        do {
            let doc = try await Firestore.firestore().collection("users").document(response.uid).getDocument()
            guard doc.exists, let data = doc.data() else { return }
            let email = data["email"] as? String ?? ""
            userProfile = UserProfile(
                uid: response.uid,
                email: email,
                name: data["name"] as? String,
                profilePictureURL: data["profilePictureURL"] as? String,
                signUpMethods: AuthManager.signUpMethodsFromFirestore(data),
                createdAt: (data["createdAt"] as? Timestamp)?.dateValue(),
                role: data["role"] as? String
            )
        } catch {
            // Non-critical if user doc cannot be loaded
        }
    }

    private func copyableRow(_ title: String, _ value: String, monospaced: Bool = false) -> some View {
        LabeledContent {
            Text(value)
                .font(monospaced ? .caption.monospaced() : .body)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        } label: {
            Text(title)
        }
        .contextMenu {
            if value != "—" {
                Button {
                    UIPasteboard.general.string = value
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                } label: {
                    Label("Copy \(title)", systemImage: "doc.on.doc")
                }
            }
        }
    }

    private func openMail(email: String) {
        guard !email.isEmpty else { return }
        let subject = "SF POPOS App Update Check-in".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "SF%20POPOS"
        if let url = URL(string: "mailto:\(email)?subject=\(subject)") {
            UIApplication.shared.open(url)
        }
    }

    private var fullDetails: String {
        [
            "Sentiment: \(response.sentiment.adminLabel)",
            "Response: \(response.sentiment.title)",
            "Name: \(userProfile?.name ?? response.displayName ?? "—")",
            "Email: \(userProfile?.email ?? response.email ?? "—")",
            "User ID: \(response.uid)",
            "Version: \(response.appVersion)",
            "Build: \(response.buildNumber)",
            "Platform: \(response.platform)",
            "Source: \(response.source)",
            "Submitted: \(response.createdAt?.formatted(date: .abbreviated, time: .shortened) ?? "—")",
            "Check-in ID: \(response.id)"
        ].joined(separator: "\n")
    }
}
