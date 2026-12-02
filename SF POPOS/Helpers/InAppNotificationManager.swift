//
//  InAppNotificationManager.swift
//  SF POPOS
//
//  Firestore inbox for submission receipts, review outcomes and occasional reminders.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

enum InAppNotificationType: String {
    case contributionApproved
    case contributionDenied
    case contributionPartial
    case submissionReceived
    case reportResolved
    case reportDismissed
    case inactivityReminder
}

struct InAppNotificationItem: Identifiable {
    let id: String
    let type: InAppNotificationType
    let title: String
    let body: String
    let contributionId: String?
    let locationName: String?
    let createdAt: Date
    let read: Bool
    var details: String? = nil
    var submissionId: String? = nil
    var submissionKind: String? = nil
    var approvedParts: [String] = []
    var deniedParts: [String] = []

    static func fromFirestoreData(_ data: [String: Any], id: String) -> InAppNotificationItem? {
        guard let typeRaw = data["type"] as? String,
              let type = InAppNotificationType(rawValue: typeRaw),
              let title = data["title"] as? String,
              let body = data["body"] as? String,
              let createdAt = (data["createdAt"] as? Timestamp)?.dateValue() else {
            return nil
        }
        return InAppNotificationItem(
            id: id,
            type: type,
            title: title,
            body: body,
            contributionId: data["contributionId"] as? String,
            locationName: data["locationName"] as? String,
            createdAt: createdAt,
            read: data["read"] as? Bool ?? false,
            details: data["details"] as? String,
            submissionId: data["submissionId"] as? String,
            submissionKind: data["submissionKind"] as? String,
            approvedParts: data["approvedParts"] as? [String] ?? [],
            deniedParts: data["deniedParts"] as? [String] ?? []
        )
    }
}

@MainActor
final class InAppNotificationManager: ObservableObject {
    static let shared = InAppNotificationManager()

    @Published private(set) var notifications: [InAppNotificationItem] = []
    @Published private(set) var unreadCount: Int = 0

    private let db = Firestore.firestore()
    private var listener: ListenerRegistration?

    private init() {}

    func startListening(for userId: String) {
        stopListening()
        listener = db.collection("users").document(userId).collection("notifications")
            .order(by: "createdAt", descending: true)
            .limit(to: 50)
            .addSnapshotListener { [weak self] snapshot, _ in
                guard let self, Auth.auth().currentUser?.uid == userId else { return }
                let items = snapshot?.documents.compactMap {
                    InAppNotificationItem.fromFirestoreData($0.data(), id: $0.documentID)
                } ?? []
                Task { @MainActor in
                    guard Auth.auth().currentUser?.uid == userId else { return }
                    self.notifications = Self.removeLegacyDuplicates(items)
                    self.unreadCount = self.notifications.filter { !$0.read }.count
                }
            }
    }

    private static func removeLegacyDuplicates(_ items: [InAppNotificationItem]) -> [InAppNotificationItem] {
        let reviewed = Set(items.filter { $0.id.hasPrefix("review_contribution_") }.compactMap(\.contributionId))
        return items.filter { item in
            item.id.hasPrefix("review_") || item.id.hasPrefix("received_") || item.contributionId.map { !reviewed.contains($0) } ?? true
        }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
        notifications = []
        unreadCount = 0
    }

    func markRead(id: String, userId: String) async {
        try? await db.collection("users").document(userId)
            .collection("notifications").document(id)
            .updateData(["read": true])
    }

    func markAllRead(userId: String) async {
        let unread = notifications.filter { !$0.read }
        guard !unread.isEmpty else { return }
        let batch = db.batch()
        for item in unread {
            let ref = db.collection("users").document(userId)
                .collection("notifications").document(item.id)
            batch.updateData(["read": true], forDocument: ref)
        }
        try? await batch.commit()
    }

}
