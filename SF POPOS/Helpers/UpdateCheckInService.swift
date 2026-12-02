//
//  UpdateCheckInService.swift
//  SF POPOS
//
//  Firestore submission and retrieval for post-update check-in responses.
//

import FirebaseAuth
import FirebaseFirestore
import Foundation

@MainActor
final class UpdateCheckInService {
    static let shared = UpdateCheckInService()

    private let db = Firestore.firestore()
    private let collectionName = "updateCheckIns"

    private init() {}

    @discardableResult
    func submit(sentiment: UpdateCheckInSentiment) async throws -> String {
        let version = UpdateCheckInPresentation.currentAppVersion
        let user = Auth.auth().currentUser
        let uid: String
        let documentID: String
        var email: String?
        var displayName: String?
        var profilePhotoURL: String?

        if let user {
            uid = user.uid
            documentID = "\(uid)_\(version)"
            if let userEmail = user.email, !userEmail.isEmpty {
                email = userEmail
            }
            if let name = AuthManager.shared.userProfile?.name ?? user.displayName, !name.isEmpty {
                displayName = name
            }
            if let photo = AuthManager.shared.userProfile?.profilePictureURL ?? user.photoURL?.absoluteString, !photo.isEmpty {
                profilePhotoURL = photo
            }
        } else {
            let anonId = UUID().uuidString
            uid = "anon_\(anonId)"
            documentID = "\(uid)_\(version)"
        }

        var data: [String: Any] = [
            "id": documentID,
            "sentiment": sentiment.rawValue,
            "appVersion": version,
            "buildNumber": UpdateCheckInPresentation.currentBuildNumber,
            "platform": "ios",
            "source": "post_whats_new",
            "uid": uid,
            "createdAt": FieldValue.serverTimestamp()
        ]

        if let email, !email.isEmpty { data["email"] = email }
        if let displayName, !displayName.isEmpty { data["displayName"] = displayName }
        if let profilePhotoURL, !profilePhotoURL.isEmpty { data["profilePhotoURL"] = profilePhotoURL }

        try await db.collection(collectionName).document(documentID).setData(data)
        return documentID
    }

    func listResponses() async throws -> [UpdateCheckInRecord] {
        let snapshot = try await db.collection(collectionName)
            .order(by: "createdAt", descending: true)
            .getDocuments()
        return snapshot.documents.compactMap {
            Self.parse(documentID: $0.documentID, data: $0.data())
        }
    }

    func deleteResponse(id: String) async throws {
        try await db.collection(collectionName).document(id).delete()
        AdminAuditLog.record("check-in", outcome: "Deleted", targetID: id, title: "Deleted update check-in")
    }

    private static func parse(documentID: String, data: [String: Any]) -> UpdateCheckInRecord? {
        guard let sentimentRaw = data["sentiment"] as? String,
              let sentiment = UpdateCheckInSentiment(rawValue: sentimentRaw),
              let appVersion = data["appVersion"] as? String,
              let buildNumber = data["buildNumber"] as? String,
              let platform = data["platform"] as? String,
              let source = data["source"] as? String,
              let uid = data["uid"] as? String else {
            return nil
        }
        return UpdateCheckInRecord(
            id: documentID,
            sentiment: sentiment,
            appVersion: appVersion,
            buildNumber: buildNumber,
            platform: platform,
            source: source,
            uid: uid,
            email: data["email"] as? String,
            displayName: data["displayName"] as? String,
            profilePhotoURL: data["profilePhotoURL"] as? String,
            createdAt: (data["createdAt"] as? Timestamp)?.dateValue()
        )
    }
}
