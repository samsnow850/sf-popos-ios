//
//  InAppNotificationManager.swift
//  SF POPOS
//
//  In-app (not remote push) notifications for contribution triage outcomes.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

enum InAppNotificationType: String {
    case contributionApproved
    case contributionDenied
    case contributionPartial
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
            read: data["read"] as? Bool ?? false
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
                guard let self else { return }
                let items = snapshot?.documents.compactMap {
                    InAppNotificationItem.fromFirestoreData($0.data(), id: $0.documentID)
                } ?? []
                Task { @MainActor in
                    self.notifications = items
                    self.unreadCount = items.filter { !$0.read }.count
                }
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

    /// Admin-only: write an outcome notification for a contributor.
    func notifyContributor(
        userId: String,
        type: InAppNotificationType,
        contributionId: String,
        locationName: String
    ) async throws {
        let (title, body) = Self.copy(for: type, locationName: locationName)
        let ref = db.collection("users").document(userId).collection("notifications").document()
        try await ref.setData([
            "id": ref.documentID,
            "type": type.rawValue,
            "title": title,
            "body": body,
            "contributionId": contributionId,
            "locationName": locationName,
            "createdAt": FieldValue.serverTimestamp(),
            "read": false
        ])
    }

    private static func copy(for type: InAppNotificationType, locationName: String) -> (String, String) {
        switch type {
        case .contributionApproved:
            return (
                "notification.contribution.approved.title".localized,
                "notification.contribution.approved.body".localized(with: locationName)
            )
        case .contributionDenied:
            return (
                "notification.contribution.denied.title".localized,
                "notification.contribution.denied.body".localized(with: locationName)
            )
        case .contributionPartial:
            return (
                "notification.contribution.partial.title".localized,
                "notification.contribution.partial.body".localized(with: locationName)
            )
        }
    }
}
