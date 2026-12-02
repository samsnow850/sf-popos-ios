//
//  PlaceContributionListView.swift
//  SF POPOS
//

import SwiftUI

private enum ContributionStatusFilter: String, CaseIterable, Identifiable {
    case all
    case pending
    case approved
    case denied

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "contribute.admin.filter.status.all".localized
        case .pending: return "contribute.status.pending".localized
        case .approved: return "contribute.status.approved".localized
        case .denied: return "contribute.status.denied".localized
        }
    }
}

private enum ContributionContentFilter: String, CaseIterable, Identifiable {
    case any
    case hasPhotos
    case hasHours
    case hasAbout
    case hasAmenities

    var id: String { rawValue }

    var label: String {
        switch self {
        case .any: return "contribute.admin.filter.content.any".localized
        case .hasPhotos: return "contribute.admin.filter.content.photos".localized
        case .hasHours: return "contribute.admin.filter.content.hours".localized
        case .hasAbout: return "contribute.admin.filter.content.about".localized
        case .hasAmenities: return "contribute.admin.filter.content.amenities".localized
        }
    }
}

struct PlaceContributionListView: View {
    @State private var contributions: [PlaceContributionSubmission] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var sortOrder: SortOrder = .newest
    @State private var statusFilter: ContributionStatusFilter = .all
    @State private var contentFilter: ContributionContentFilter = .any
    @State private var filterByContributor: String?
    @State private var searchText = ""

    private var uniqueContributors: [String] {
        var set = Set<String>()
        for item in contributions {
            if let email = item.contributorEmail, !email.isEmpty {
                set.insert(email)
            } else {
                set.insert(item.contributorUserId)
            }
        }
        return set.sorted()
    }

    private var filteredContributions: [PlaceContributionSubmission] {
        var items = contributions

        switch statusFilter {
        case .all: break
        case .pending: items = items.filter { $0.status == .pending }
        case .approved: items = items.filter { $0.status == .approved }
        case .denied: items = items.filter { $0.status == .denied }
        }

        if let filterByContributor {
            items = items.filter {
                ($0.contributorEmail ?? $0.contributorUserId) == filterByContributor
            }
        }

        switch contentFilter {
        case .any: break
        case .hasPhotos: items = items.filter { !$0.photoStoragePaths.isEmpty }
        case .hasHours: items = items.filter { !($0.suggestedHours?.isEmpty ?? true) }
        case .hasAbout: items = items.filter { !($0.about?.isEmpty ?? true) }
        case .hasAmenities: items = items.filter { !$0.suggestedAmenities.isEmpty }
        }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !query.isEmpty {
            items = items.filter { item in
                item.locationName.lowercased().contains(query)
                    || (item.contributorEmail?.lowercased().contains(query) ?? false)
                    || item.contributorUserId.lowercased().contains(query)
                    || (item.about?.lowercased().contains(query) ?? false)
            }
        }

        items.sort { lhs, rhs in
            if statusFilter == .all {
                if lhs.status == .pending && rhs.status != .pending { return true }
                if lhs.status != .pending && rhs.status == .pending { return false }
            }
            switch sortOrder {
            case .newest: return lhs.submittedAt > rhs.submittedAt
            case .oldest: return lhs.submittedAt < rhs.submittedAt
            }
        }
        return items
    }

    var body: some View {
        Group {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage {
                ContentUnavailableView {
                    Label("contribute.admin.list.error".localized, systemImage: "exclamationmark.triangle")
                } description: {
                    Text(errorMessage)
                } actions: {
                    Button("button.retry".localized) { loadContributions() }
                }
            } else {
                List {
                    AdminStatusFilters(options: ContributionStatusFilter.allCases, selection: $statusFilter) { filter in
                        let count = filter == .all ? contributions.count
                            : contributions.filter { $0.status.rawValue == filter.rawValue }.count
                        return "\(filter.label) (\(count))"
                    }
                    Picker("Filter by Content", selection: $contentFilter) {
                        ForEach(ContributionContentFilter.allCases) { filter in
                            Text(filter.label).tag(filter)
                        }
                    }
                    Section {
                        if filteredContributions.isEmpty {
                            ContentUnavailableView("No contributions match", systemImage: "tray")
                        }
                        ForEach(filteredContributions, id: \.id) { contribution in
                            NavigationLink(destination: PlaceContributionDetailView(contributionId: contribution.id)) {
                                PlaceContributionRowView(contribution: contribution)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button {
                                    deleteContribution(contribution)
                                } label: {
                                    Label("contribute.admin.delete".localized, systemImage: "trash")
                                }
                                .tint(.red)
                            }
                        }
                    } header: {
                        Text("\(filteredContributions.count) contributions").textCase(nil)
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .tint(.primary)
        .navigationTitle("contribute.admin.list.title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .hideTabBarWhenVisible()
        .toolbar(.hidden, for: .tabBar)
        .searchable(text: $searchText, prompt: "Search contributions...")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Picker("feedback.list.sort.title".localized, selection: $sortOrder) {
                        ForEach(SortOrder.allCases, id: \.self) { order in
                            Text(order.localized).tag(order)
                        }
                    }

                    Menu {
                        ForEach(ContributionStatusFilter.allCases) { filter in
                            Button {
                                statusFilter = filter
                            } label: {
                                HStack {
                                    Text(filter.label)
                                    if statusFilter == filter { Image(systemName: "checkmark") }
                                }
                            }
                        }
                    } label: {
                        Label("contribute.admin.filter.status".localized, systemImage: "flag")
                    }

                    Menu {
                        Button {
                            filterByContributor = nil
                        } label: {
                            HStack {
                                Text("contribute.admin.filter.person.all".localized)
                                if filterByContributor == nil { Image(systemName: "checkmark") }
                            }
                        }
                        if !uniqueContributors.isEmpty {
                            Divider()
                            ForEach(uniqueContributors, id: \.self) { person in
                                Button {
                                    filterByContributor = person
                                } label: {
                                    HStack {
                                        Text(person)
                                        if filterByContributor == person { Image(systemName: "checkmark") }
                                    }
                                }
                            }
                        }
                    } label: {
                        Label("contribute.admin.filter.person".localized, systemImage: "person")
                    }

                    Menu {
                        ForEach(ContributionContentFilter.allCases) { filter in
                            Button {
                                contentFilter = filter
                            } label: {
                                HStack {
                                    Text(filter.label)
                                    if contentFilter == filter { Image(systemName: "checkmark") }
                                }
                            }
                        }
                    } label: {
                        Label("contribute.admin.filter.content".localized, systemImage: "slider.horizontal.3")
                    }
                } label: {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                        .foregroundColor(.primary)
                }
                .tint(.primary)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: loadContributions) {
                    Image(systemName: "arrow.clockwise")
                        .foregroundColor(.primary)
                }
                .tint(.primary)
                .accessibilityLabel(Text("button.retry".localized))
            }
        }
        .onAppear {
            loadContributions()
        }
    }

    private func loadContributions() {
        isLoading = true
        errorMessage = nil
        Task {
            do {
                let items = try await PlaceContributionManager.shared.fetchAllContributions()
                await MainActor.run {
                    contributions = items
                    isLoading = false
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isLoading = false
                }
            }
        }
    }

    private func deleteContribution(_ contribution: PlaceContributionSubmission) {
        Task {
            do {
                try await PlaceContributionManager.shared.deleteContribution(
                    id: contribution.id,
                    photoStoragePaths: contribution.photoStoragePaths
                )
                await MainActor.run {
                    contributions.removeAll { $0.id == contribution.id }
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
}

private struct PlaceContributionRowView: View {
    let contribution: PlaceContributionSubmission

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(contribution.locationName)
                    .font(.headline)
                    .lineLimit(1)
                Spacer(minLength: 8)
                statusBadge(contribution.status)
            }
            Text([contribution.contributorEmail ?? "Signed-in user", contribution.locationAddressSnapshot]
                .filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Text(contribution.submittedAt, style: .relative)
                .font(.caption)
                .foregroundStyle(.secondary)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { contentBadges }
                VStack(alignment: .leading, spacing: 4) { contentBadges }
            }
        }
    }

    @ViewBuilder
    private var contentBadges: some View {
        if !contribution.photoStoragePaths.isEmpty {
            AdminStatusBadge(title: "contribute.admin.list.photo_count".localized(with: contribution.photoStoragePaths.count), tint: .blue)
        }
        if !(contribution.suggestedHours ?? "").isEmpty {
            AdminStatusBadge(title: "Hours", tint: .indigo)
        }
        if !(contribution.about ?? "").isEmpty {
            AdminStatusBadge(title: "Description", tint: .secondary)
        }
        if !contribution.suggestedAmenities.isEmpty {
            AdminStatusBadge(title: "Amenities", tint: .teal)
        }
    }

    @ViewBuilder
    private func statusBadge(_ status: PlaceContributionStatus) -> some View {
        let (text, color): (String, Color) = {
            switch status {
            case .pending: return ("contribute.status.pending".localized, .orange)
            case .approved: return ("contribute.status.approved".localized, .green)
            case .denied: return ("contribute.status.denied".localized, .secondary)
            }
        }()
        AdminStatusBadge(title: text, tint: color)
    }
}
