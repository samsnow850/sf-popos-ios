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

    private var reports: [LocationReportSubmission] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return allReports }
        return allReports.filter { report in
            report.locationName.lowercased().contains(query)
                || (report.notes?.lowercased().contains(query) ?? false)
                || (report.reporterEmail?.lowercased().contains(query) ?? false)
                || report.locationAddressSnapshot.lowercased().contains(query)
                || report.reportType.rawValue.lowercased().contains(query)
        }
    }

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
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
            } else if allReports.isEmpty {
                ContentUnavailableView {
                    Label("report.admin.list.empty".localized, systemImage: "tray")
                }
            } else {
                List {
                    ForEach(reports, id: \.id) { report in
                        NavigationLink(destination: LocationReportDetailView(reportId: report.id)) {
                            LocationReportRowView(report: report, dateFormatter: dateFormatter)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                deleteReport(report)
                            } label: {
                                Label("report.admin.delete_report".localized, systemImage: "trash")
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .tint(.primary)
        .modifier(SoftHeaderScrollEdgeModifier())
        .navigationTitle("report.admin.list.title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .hideTabBarWhenVisible()
        .toolbar(.hidden, for: .tabBar)
        .searchable(text: $searchText, prompt: "Search reports...")
        .overlay {
            if !allReports.isEmpty && reports.isEmpty {
                ContentUnavailableView {
                    Label("No matching reports", systemImage: "magnifyingglass")
                } description: {
                    Text("Try another search query.")
                } actions: {
                    Button("Clear Search") {
                        searchText = ""
                    }
                }
            }
        }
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
    let dateFormatter: DateFormatter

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
            Label(dateFormatter.string(from: report.submittedAt), systemImage: "calendar")
                .font(.subheadline)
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
        Text(text)
            .font(.caption2)
            .fontWeight(.semibold)
            .foregroundStyle(color)
    }
}
