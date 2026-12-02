import FirebaseAuth
import FirebaseFirestore
import SwiftUI
import UIKit

enum AdminAuditLog {
    static let collection = "adminAuditLog"

    static func record(
        _ category: String,
        outcome: String,
        targetID: String,
        title: String
    ) {
        guard let user = Auth.auth().currentUser else { return }
        var data: [String: Any] = [
            "category": category,
            "outcome": outcome,
            "title": title,
            "targetType": category == "photo" ? "place" : category,
            "targetId": targetID,
            "actorUid": user.uid,
            "platform": "ios",
            "createdAt": FieldValue.serverTimestamp()
        ]
        if category == "place" || category == "photo" {
            data["targetName"] = targetID
        }
        data["actorEmail"] = user.email
        data["actorName"] = user.displayName
        data["appVersion"] = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
        Firestore.firestore().collection(collection).document().setData(data) { error in
            if let error {
                NSLog("Admin audit write failed: %@", error.localizedDescription)
            }
        }
    }
}

private struct AdminAuditEntry: Identifiable {
    let id: String
    let title: String
    let actor: String
    let actorEmail: String
    let actorName: String
    let targetName: String
    let platform: String
    let appVersion: String
    let category: String
    let outcome: String
    let description: String
    let targetType: String
    let targetID: String
    let date: Date?

    init?(document: QueryDocumentSnapshot) {
        let fields = document.data()
        guard let title = fields["title"] as? String, let uid = fields["actorUid"] as? String else { return nil }
        id = document.documentID
        self.title = title
        actorEmail = fields["actorEmail"] as? String ?? ""
        actorName = fields["actorName"] as? String ?? ""
        actor = [actorEmail, actorName, uid].first { !$0.isEmpty } ?? uid
        targetName = fields["targetName"] as? String ?? ""
        platform = fields["platform"] as? String ?? ""
        appVersion = fields["appVersion"] as? String ?? ""
        category = fields["category"] as? String ?? "system"
        outcome = fields["outcome"] as? String ?? "Updated"
        description = fields["description"] as? String ?? ""
        targetType = fields["targetType"] as? String ?? ""
        targetID = fields["targetId"] as? String ?? ""
        date = (fields["createdAt"] as? Timestamp)?.dateValue()
    }

    var icon: String {
        switch category {
        case "place": "building.2"
        case "photo": "photo"
        case "report": "flag"
        case "contribution": "photo.badge.plus"
        case "check-in": "chart.pie"
        case "user": "person"
        default: "gearshape"
        }
    }
}

struct AdminAuditLogView: View {
    @ObservedObject private var auth = AuthManager.shared
    @State private var entries: [AdminAuditEntry] = []
    @State private var loading = true
    @State private var failure: String?
    @State private var search = ""
    @State private var actor: String?
    @State private var category: String?

    private var filtered: [AdminAuditEntry] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return entries.filter { entry in
            (actor == nil || entry.actor == actor)
                && (category == nil || entry.category == category)
                && (query.isEmpty || [entry.title, entry.description, entry.actor, entry.targetID, entry.outcome]
                    .contains { $0.localizedCaseInsensitiveContains(query) })
        }
    }

    private var categories: [String?] {
        [nil] + Set(entries.map(\.category)).sorted().map(Optional.some)
    }

    private func categoryTitle(_ value: String?) -> String {
        let count = value.map { category in entries.filter { $0.category == category }.count } ?? entries.count
        return "\(value?.capitalized ?? "All") (\(count))"
    }

    private var grouped: [(day: Date?, entries: [AdminAuditEntry])] {
        Dictionary(grouping: filtered) { $0.date.map { Calendar.current.startOfDay(for: $0) } }
            .sorted { ($0.key ?? .distantPast) > ($1.key ?? .distantPast) }
            .map { ($0.key, $0.value) }
    }

    var body: some View {
        List {
            if !entries.isEmpty {
                AdminStatusFilters(options: categories, selection: $category, title: categoryTitle)
            }
            if loading {
                ProgressView()
            } else if let failure {
                ContentUnavailableView {
                    Label("Couldn’t load the audit log", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(failure)
                } actions: {
                    Button("Retry") { Task { await load() } }
                }
            } else if filtered.isEmpty {
                ContentUnavailableView(entries.isEmpty ? "Nothing logged yet" : "No events match", systemImage: "clock.arrow.circlepath")
            } else {
                ForEach(grouped, id: \.day) { group in
                    Section {
                        ForEach(group.entries) { entry in
                            row(entry)
                        }
                    } header: {
                        Text(group.day?.formatted(date: .abbreviated, time: .omitted) ?? "Unknown date")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Audit Log")
        .navigationBarTitleDisplayMode(.inline)
        .hideTabBarWhenVisible()
        .searchable(text: $search, prompt: "Search audit events")
        .refreshable { await load() }
        .task(id: auth.isAdmin) { await load() }
        .toolbar {
            Menu {
                Picker("Who", selection: $actor) {
                    Text("Everyone").tag(nil as String?)
                    ForEach(Set(entries.map(\.actor)).sorted(), id: \.self) { value in
                        Text(value).tag(Optional(value))
                    }
                }
                Button("Clear filters") {
                    actor = nil
                    category = nil
                }
            } label: {
                Label("Filters", systemImage: actor == nil && category == nil
                      ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
            }

            ShareLink(item: exportText) { Label("Export", systemImage: "square.and.arrow.up") }
                .disabled(filtered.isEmpty)
        }
    }

    private var exportText: String {
        let header = "Time (UTC),Actor,Actor email,Type,Result,Event,Details,Target,Record ID,Platform,App version"
        let rows = filtered.map { entry in
            [entry.date?.ISO8601Format() ?? "", entry.actorName, entry.actorEmail,
             entry.category.capitalized, entry.outcome, entry.title, entry.description,
             entry.targetName, entry.targetID.isEmpty ? entry.id : entry.targetID,
             entry.platform, entry.appVersion].map(csvCell).joined(separator: ",")
        }
        return ([header] + rows).joined(separator: "\r\n")
    }

    private func csvCell(_ value: String) -> String {
        let text = value.first.map { "=+-@\t\r".contains($0) } == true ? "'" + value : value
        return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    @ViewBuilder
    private func row(_ entry: AdminAuditEntry) -> some View {
        Group {
            if entry.targetID.isEmpty || (entry.outcome == "Deleted" && entry.targetType != "place") {
                rowLabel(entry)
            } else {
                switch entry.targetType {
                case "place":
                    NavigationLink { AdminPlaceEditorView(locationName: entry.targetID) } label: { rowLabel(entry) }
                case "report":
                    NavigationLink { LocationReportDetailView(reportId: entry.targetID) } label: { rowLabel(entry) }
                case "contribution":
                    NavigationLink { PlaceContributionDetailView(contributionId: entry.targetID) } label: { rowLabel(entry) }
                default:
                    rowLabel(entry)
                }
            }
        }
        .contextMenu {
            if !entry.targetID.isEmpty {
                Button("Copy record ID", systemImage: "doc.on.doc") { UIPasteboard.general.string = entry.targetID }
            }
        }
    }

    private func rowLabel(_ entry: AdminAuditEntry) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 5) {
                Text(entry.title).font(.body.weight(.semibold))
                Text([entry.actor, entry.description].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack {
                    AdminStatusBadge(title: entry.outcome, tint: entry.outcome == "Deleted" ? .red : .secondary)
                    if let date = entry.date {
                        Text(date, style: .relative)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } icon: {
            Image(systemName: entry.icon)
        }
    }

    private func load() async {
        guard auth.isAdmin else {
            entries = []
            loading = false
            return
        }
        failure = nil
        defer { loading = false }
        do {
            let snapshot = try await Firestore.firestore().collection(AdminAuditLog.collection)
                .order(by: "createdAt", descending: true).limit(to: 400).getDocuments()
            guard !Task.isCancelled, auth.isAdmin else { return }
            entries = snapshot.documents.compactMap(AdminAuditEntry.init)
        } catch {
            guard !Task.isCancelled, auth.isAdmin else { return }
            failure = error.localizedDescription
        }
    }
}
