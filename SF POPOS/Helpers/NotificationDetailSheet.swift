import SwiftUI
import FirebaseAuth
import FirebaseFirestore

@MainActor
final class PushNotificationRouter: ObservableObject {
    struct Destination: Identifiable {
        let id: String
        let userId: String
    }
    static let shared = PushNotificationRouter()
    @Published var destination: Destination?
    private let key = "pendingPersonalPush"

    func open(userInfo: [AnyHashable: Any]) {
        guard let id = userInfo["notificationId"] as? String,
              let uid = userInfo["userId"] as? String else { return }
        UserDefaults.standard.set(["id": id, "uid": uid], forKey: key)
        restore()
    }

    func restore() {
        guard let data = UserDefaults.standard.dictionary(forKey: key) as? [String: String],
              let id = data["id"], let uid = data["uid"],
              Auth.auth().currentUser?.uid == uid else { return }
        destination = Destination(id: id, userId: uid)
        UserDefaults.standard.removeObject(forKey: key)
    }

    func clear() {
        destination = nil
        UserDefaults.standard.removeObject(forKey: key)
    }
}

/// Fetches only the current account's notification; works even when it is outside the inbox's latest 50.
struct PushNotificationDestinationSheet: View {
    let destination: PushNotificationRouter.Destination
    @State private var item: InAppNotificationItem?
    @State private var loading = true
    @State private var failed = false
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var auth = AuthManager.shared

    var body: some View {
        Group {
            if let item, auth.user?.uid == destination.userId {
                NotificationDetailSheet(item: item)
            } else {
                NavigationStack {
                    Group {
                        if loading { ProgressView() }
                        else {
                            ContentUnavailableView(failed ? "Unable to load notification" : "Notification unavailable",
                                systemImage: "bell.slash", description: Text("It may have been removed, or belong to another account."))
                        }
                    }
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) { Button("Close", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly) }
                    }
                }
            }
        }
        .task {
            guard Auth.auth().currentUser?.uid == destination.userId else { loading = false; return }
            do {
                let snapshot = try await Firestore.firestore().collection("users").document(destination.userId)
                    .collection("notifications").document(destination.id).getDocument()
                if let data = snapshot.data() { item = InAppNotificationItem.fromFirestoreData(data, id: snapshot.documentID) }
                if item != nil { await InAppNotificationManager.shared.markRead(id: destination.id, userId: destination.userId) }
            } catch { failed = true }
            loading = false
        }
        .onChange(of: auth.user?.uid) { _, uid in if uid != destination.userId { dismiss() } }
    }
}

struct NotificationDetailSheet: View {
    let item: InAppNotificationItem
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var auth = AuthManager.shared
    @State private var ownerId: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Image(systemName: item.type == .inactivityReminder ? "leaf" : "checkmark.bubble")
                        .font(.largeTitle).accessibilityHidden(true)
                    Text(item.title).font(.title2.bold())
                    if let name = item.locationName { Label(name, systemImage: "mappin.and.ellipse").font(.headline) }
                    Text(item.details ?? item.body).font(.body)
                    if !item.approvedParts.isEmpty { reviewParts("Accepted", parts: item.approvedParts) }
                    if !item.deniedParts.isEmpty { reviewParts("Not included", parts: item.deniedParts) }
                    if let kind = item.submissionKind {
                        LabeledContent("Submission", value: kind == "report" ? "Report" : "Contribution")
                    }
                    if let id = item.submissionId ?? item.contributionId {
                        LabeledContent("Reference", value: id).font(.caption).textSelection(.enabled)
                    }
                    Text(item.createdAt.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                }
                .padding(24).frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle("Notification details").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Close", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly) }
            }
        }
        .presentationDragIndicator(.visible)
        .onAppear { ownerId = auth.user?.uid }
        .onChange(of: auth.user?.uid) { _, uid in if uid != ownerId { dismiss() } }
    }

    private func reviewParts(_ title: String, parts: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(parts.map { $0 == "about" ? "Description" : $0.capitalized }.joined(separator: ", "))
                .foregroundStyle(.secondary)
        }
    }
}
