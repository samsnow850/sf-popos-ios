//
//  LocationReportListView.swift
//  SF POPOS
//

import SwiftUI

struct LocationReportListView: View {
    @ObservedObject private var reportManager = LocationReportManager.shared
    @State private var allReports: [LocationReportSubmission] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    @State private var searchText = ""
    @State private var statusFilter: LocationReportStatus?

    private var statusOptions: [LocationReportStatus?] { [nil, .pending, .resolved, .dismissed] }

    private func statusTitle(_ status: LocationReportStatus?) -> String {
        let count = status.map { selected in allReports.filter { $0.status == selected }.count } ?? allReports.count
        let title = status.map { "report.status.\($0.rawValue)".localized } ?? "All"
        return "\(title) (\(count))"
    }

    private var reports: [LocationReportSubmission] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return allReports.filter { report in
            guard statusFilter == nil || report.status == statusFilter else { return false }
            return query.isEmpty || report.locationName.lowercased().contains(query)
                || (report.notes?.lowercased().contains(query) ?? false)
                || (report.reporterEmail?.lowercased().contains(query) ?? false)
                || report.locationAddressSnapshot.lowercased().contains(query)
                || report.reportType.rawValue.lowercased().contains(query)
        }
    }

    var body: some View {
        Group {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage = errorMessage {
                ContentUnavailableView {
                    Label("report.admin.list.error".localized, systemImage: "exclamationmark.triangle")
                } description: {
                    Text(errorMessage)
                } actions: {
                    Button("button.retry".localized) { loadReports() }
                }
            } else {
                List {
                    AdminStatusFilters(options: statusOptions, selection: $statusFilter, title: statusTitle)
                    Section {
                        if reports.isEmpty {
                            ContentUnavailableView("No reports match", systemImage: "tray")
                        }
                        ForEach(reports, id: \.id) { report in
                            NavigationLink(destination: LocationReportDetailView(reportId: report.id)) {
                                LocationReportRowView(report: report)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    deleteReport(report)
                                } label: {
                                    Label("report.admin.delete_report".localized, systemImage: "trash")
                                }
                            }
                        }
                    } header: {
                        Text("\(reports.count) reports").textCase(nil)
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .tint(.primary)
        .navigationTitle("report.admin.list.title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .hideTabBarWhenVisible()
        .toolbar(.hidden, for: .tabBar)
        .searchable(text: $searchText, prompt: "Search reports...")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: loadReports) {
                    Image(systemName: "arrow.clockwise")
                        .foregroundColor(.primary)
                }
                .tint(.primary)
                .accessibilityLabel(Text("button.retry".localized))
            }
        }
        .onAppear { loadReports() }
    }

    private func loadReports() {
        isLoading = true
        errorMessage = nil
        reportManager.fetchAllReports { result in
            DispatchQueue.main.async {
                isLoading = false
                switch result {
                case .success(let reports):
                    allReports = reports
                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func deleteReport(_ report: LocationReportSubmission) {
        reportManager.deleteReport(id: report.id) { result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    allReports.removeAll { $0.id == report.id }
                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
}

private struct LocationReportRowView: View {
    let report: LocationReportSubmission

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label(report.locationName, systemImage: "flag")
                    .foregroundStyle(.primary)
                    .font(.headline)
                    .lineLimit(1)
                Spacer(minLength: 8)
                statusBadge(report.status)
            }
            Text(report.notes.flatMap { $0.isEmpty ? nil : "“\($0)”" } ?? report.locationAddressSnapshot)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Text(report.submittedAt, style: .relative)
                .font(.caption)
                .foregroundStyle(.secondary)
            Label("report.admin.list.issue_count".localized(with: report.selectedIssueCount), systemImage: "list.bullet")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func statusBadge(_ status: LocationReportStatus) -> some View {
        let (text, color): (String, Color) = {
            switch status {
            case .pending: return ("report.status.pending".localized, .orange)
            case .resolved: return ("report.status.resolved".localized, .green)
            case .dismissed: return ("report.status.dismissed".localized, .secondary)
            }
        }()
        AdminStatusBadge(title: text, tint: color)
    }
}
