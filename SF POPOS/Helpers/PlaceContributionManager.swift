//
//  PlaceContributionManager.swift
//  SF POPOS
//
//  User contributions of photos / hours / about for locations missing imagery.
//

import Foundation
import UIKit
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage
import POPOSShared

enum PlaceContributionStatus: String {
    case pending
    case approved
    case denied
}

struct PlaceContributionSubmission: Identifiable {
    let id: String
    let locationName: String
    let locationId: String?
    let locationAddressSnapshot: String
    let locationHoursSnapshot: String
    let suggestedHours: String?
    let suggestedAmenities: [String]
    let about: String?
    let photoStoragePaths: [String]
    let contributorUserId: String
    let contributorEmail: String?
    let deviceInfo: LocationReportDeviceInfo
    let status: PlaceContributionStatus
    let submittedAt: Date
    let resolvedAt: Date?
    let resolvedBy: String?
    let adminNotes: String?

    enum Limits {
        static let notesCharacters = 2000
        static let hoursCharacters = 2000
        static let snapshotCharacters = 2000
        static let nameCharacters = 200
        static let maxPhotos = 5
        static let maxAmenities = 10
    }

    init(
        id: String = UUID().uuidString,
        locationName: String,
        locationId: String? = nil,
        locationAddressSnapshot: String,
        locationHoursSnapshot: String,
        suggestedHours: String? = nil,
        suggestedAmenities: [String] = [],
        about: String? = nil,
        photoStoragePaths: [String] = [],
        contributorUserId: String,
        contributorEmail: String? = nil,
        deviceInfo: LocationReportDeviceInfo = .current(),
        status: PlaceContributionStatus = .pending,
        submittedAt: Date = Date(),
        resolvedAt: Date? = nil,
        resolvedBy: String? = nil,
        adminNotes: String? = nil
    ) {
        self.id = id
        self.locationName = locationName
        self.locationId = locationId
        self.locationAddressSnapshot = locationAddressSnapshot
        self.locationHoursSnapshot = locationHoursSnapshot
        self.suggestedHours = suggestedHours
        self.suggestedAmenities = suggestedAmenities
        self.about = about
        self.photoStoragePaths = photoStoragePaths
        self.contributorUserId = contributorUserId
        self.contributorEmail = contributorEmail
        self.deviceInfo = deviceInfo
        self.status = status
        self.submittedAt = submittedAt
        self.resolvedAt = resolvedAt
        self.resolvedBy = resolvedBy
        self.adminNotes = adminNotes
    }

    /// Create payload. Resolution fields are omitted so only an admin can set them later.
    func toFirestoreCreateData() -> [String: Any] {
        var data: [String: Any] = [
            "id": id,
            "locationName": String(locationName.prefix(Limits.nameCharacters)),
            "locationAddressSnapshot": String(locationAddressSnapshot.prefix(Limits.snapshotCharacters)),
            "locationHoursSnapshot": String(locationHoursSnapshot.prefix(Limits.snapshotCharacters)),
            "photoStoragePaths": photoStoragePaths,
            "contributorUserId": contributorUserId,
            "deviceInfo": deviceInfo.toFirestoreData(),
            "status": PlaceContributionStatus.pending.rawValue,
            "submittedAt": FieldValue.serverTimestamp()
        ]
        if let locationId, !locationId.isEmpty {
            data["locationId"] = locationId
        }
        if let suggestedHours, !suggestedHours.isEmpty {
            data["suggestedHours"] = String(suggestedHours.prefix(Limits.hoursCharacters))
        }
        let amenities = suggestedAmenities
            .filter { ContributionAmenityOption.allKeys.contains($0) }
            .prefix(Limits.maxAmenities)
        if !amenities.isEmpty {
            data["suggestedAmenities"] = Array(amenities)
        }
        if let about, !about.isEmpty {
            data["about"] = String(about.prefix(Limits.notesCharacters))
        }
        if let contributorEmail, !contributorEmail.isEmpty {
            data["contributorEmail"] = contributorEmail
        }
        return data
    }

    static func fromFirestoreData(_ data: [String: Any]) -> PlaceContributionSubmission? {
        guard let id = data["id"] as? String,
              let locationName = data["locationName"] as? String,
              let locationAddressSnapshot = data["locationAddressSnapshot"] as? String,
              let locationHoursSnapshot = data["locationHoursSnapshot"] as? String,
              let photoStoragePaths = data["photoStoragePaths"] as? [String],
              let contributorUserId = data["contributorUserId"] as? String,
              let statusRaw = data["status"] as? String,
              let status = PlaceContributionStatus(rawValue: statusRaw),
              let submittedAtTimestamp = data["submittedAt"] as? Timestamp else {
            return nil
        }

        let deviceRaw = data["deviceInfo"] as? [String: Any] ?? [:]
        let deviceInfo = LocationReportDeviceInfo(
            platform: deviceRaw["platform"] as? String ?? "unknown",
            osVersion: deviceRaw["osVersion"] as? String ?? "unknown",
            appVersion: deviceRaw["appVersion"] as? String ?? "unknown",
            deviceModel: deviceRaw["deviceModel"] as? String ?? "unknown"
        )

        let amenities = (data["suggestedAmenities"] as? [String]) ?? []

        return PlaceContributionSubmission(
            id: id,
            locationName: locationName,
            locationId: data["locationId"] as? String,
            locationAddressSnapshot: locationAddressSnapshot,
            locationHoursSnapshot: locationHoursSnapshot,
            suggestedHours: data["suggestedHours"] as? String,
            suggestedAmenities: amenities,
            about: data["about"] as? String,
            photoStoragePaths: photoStoragePaths,
            contributorUserId: contributorUserId,
            contributorEmail: data["contributorEmail"] as? String,
            deviceInfo: deviceInfo,
            status: status,
            submittedAt: submittedAtTimestamp.dateValue(),
            resolvedAt: (data["resolvedAt"] as? Timestamp)?.dateValue(),
            resolvedBy: data["resolvedBy"] as? String,
            adminNotes: data["adminNotes"] as? String
        )
    }

    static func storagePath(uid: String, contributionId: String, index: Int) -> String {
        "contributionUploads/\(uid)/\(contributionId)/\(index).jpg"
    }
}

@MainActor
final class PlaceContributionManager: ObservableObject {
    static let shared = PlaceContributionManager()

    private let db = Firestore.firestore()
    private let storage = Storage.storage()

    private init() {}

    /// Uploads photos to Storage, then creates the pending Firestore contribution document.
    func submitContribution(
        location: POPOSLocation,
        images: [UIImage],
        suggestedHours: String?,
        suggestedAmenities: [String],
        about: String?
    ) async throws {
        guard let user = Auth.auth().currentUser else {
            throw PlaceContributionError.notSignedIn
        }
        let trimmedImages = Array(images.prefix(PlaceContributionSubmission.Limits.maxPhotos))
        let hours = suggestedHours?.trimmingCharacters(in: .whitespacesAndNewlines)
        let aboutText = about?.trimmingCharacters(in: .whitespacesAndNewlines)
        let amenities = suggestedAmenities.filter { ContributionAmenityOption.allKeys.contains($0) }

        guard !trimmedImages.isEmpty || (hours?.isEmpty == false) || !amenities.isEmpty || (aboutText?.isEmpty == false) else {
            throw PlaceContributionError.noChanges
        }

        let contributionId = UUID().uuidString
        var uploadedPaths: [String] = []

        do {
            for (index, image) in trimmedImages.enumerated() {
                let path = PlaceContributionSubmission.storagePath(
                    uid: user.uid,
                    contributionId: contributionId,
                    index: index
                )
                try await uploadJPEG(image, to: path)
                uploadedPaths.append(path)
            }

            let submission = PlaceContributionSubmission(
                id: contributionId,
                locationName: location.name,
                locationId: location.id.uuidString,
                locationAddressSnapshot: location.address,
                locationHoursSnapshot: LocationOverrides.effectiveHours(for: location),
                suggestedHours: (hours?.isEmpty == false) ? hours : nil,
                suggestedAmenities: amenities,
                about: (aboutText?.isEmpty == false) ? aboutText : nil,
                photoStoragePaths: uploadedPaths,
                contributorUserId: user.uid,
                contributorEmail: user.email
            )

            try await db.collection("placeContributions")
                .document(contributionId)
                .setData(submission.toFirestoreCreateData())
        } catch {
            await deleteStoragePaths(uploadedPaths)
            throw error
        }
    }

    func latestPendingID(locationName: String) async throws -> String? {
        let snapshot = try await db.collection("placeContributions")
            .whereField("locationName", isEqualTo: locationName)
            .whereField("status", isEqualTo: "pending")
            .getDocuments()
        return snapshot.documents.compactMap { PlaceContributionSubmission.fromFirestoreData($0.data()) }
            .max { $0.submittedAt < $1.submittedAt }?.id
    }

    func fetchAllContributions() async throws -> [PlaceContributionSubmission] {
        let snapshot = try await db.collection("placeContributions")
            .order(by: "submittedAt", descending: true)
            .getDocuments()
        return snapshot.documents.compactMap { PlaceContributionSubmission.fromFirestoreData($0.data()) }
    }

    func fetchContribution(id: String) async throws -> PlaceContributionSubmission? {
        let snapshot = try await db.collection("placeContributions").document(id).getDocument()
        guard snapshot.exists, let data = snapshot.data() else { return nil }
        return PlaceContributionSubmission.fromFirestoreData(data)
    }

    func recordReviewDecision(id: String, part: String, approved: Bool) async throws {
        try await db.collection("placeContributions").document(id).updateData([
            approved ? "reviewApprovedParts" : "reviewDeniedParts": FieldValue.arrayUnion([part])
        ])
        let outcome = approved ? "Approved" : "Dismissed"
        AdminAuditLog.record("contribution", outcome: outcome, targetID: id, title: "\(outcome) suggested \(part)")
    }

    func saveAdminNotes(id: String, notes: String) async throws {
        try await db.collection("placeContributions").document(id).updateData(["adminNotes": notes])
        AdminAuditLog.record("contribution", outcome: "Notes updated", targetID: id, title: "Updated contribution notes")
    }

    func updateContributionStatus(
        id: String,
        status: PlaceContributionStatus,
        adminNotes: String? = nil,
        clearPhotoStoragePaths: Bool = false
    ) async throws {
        var data: [String: Any] = [
            "status": status.rawValue
        ]
        if status == .approved || status == .denied {
            data["resolvedAt"] = Timestamp(date: Date())
            if let uid = Auth.auth().currentUser?.uid {
                data["resolvedBy"] = uid
            }
        }
        if let adminNotes {
            data["adminNotes"] = adminNotes
        }
        if clearPhotoStoragePaths {
            data["photoStoragePaths"] = [String]()
        }
        try await db.collection("placeContributions").document(id).updateData(data)
        AdminAuditLog.record("contribution", outcome: status.rawValue.capitalized, targetID: id, title: "Updated contribution status")
    }

    /// Clears pending photo paths after they have been published (or discarded) without
    /// necessarily closing the contribution.
    func clearPhotoStoragePaths(id: String) async throws {
        try await db.collection("placeContributions").document(id).updateData([
            "photoStoragePaths": [String]()
        ])
    }

    func setPhotoStoragePaths(id: String, paths: [String]) async throws {
        try await db.collection("placeContributions").document(id).updateData([
            "photoStoragePaths": paths
        ])
    }

    func clearSuggestedHours(id: String) async throws {
        try await db.collection("placeContributions").document(id).updateData([
            "suggestedHours": FieldValue.delete()
        ])
    }

    func clearAbout(id: String) async throws {
        try await db.collection("placeContributions").document(id).updateData([
            "about": FieldValue.delete()
        ])
    }

    func clearSuggestedAmenities(id: String) async throws {
        try await db.collection("placeContributions").document(id).updateData([
            "suggestedAmenities": FieldValue.delete()
        ])
    }

    func deleteContribution(id: String, photoStoragePaths: [String]) async throws {
        await deleteStoragePaths(photoStoragePaths)
        try await db.collection("placeContributions").document(id).delete()
        AdminAuditLog.record("contribution", outcome: "Deleted", targetID: id, title: "Deleted place contribution")
    }

    func deletePendingPhotos(_ paths: [String]) async {
        await deleteStoragePaths(paths)
    }

    func downloadImages(from paths: [String]) async throws -> [UIImage] {
        var images: [UIImage] = []
        for path in paths {
            let data = try await storage.reference(withPath: path).data(maxSize: 12 * 1024 * 1024)
            guard let image = UIImage(data: data) else {
                throw PlaceContributionError.decodeFailed
            }
            images.append(image)
        }
        return images
    }

    // MARK: - Internals

    private func uploadJPEG(_ image: UIImage, to storagePath: String) async throws {
        let prepared = resized(image.normalizedForContribution(), maxEdge: 2_000)
        guard let data = prepared.jpegData(compressionQuality: 0.82) else {
            throw PlaceContributionError.encodeFailed
        }
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        _ = try await storage.reference(withPath: storagePath).putDataAsync(data, metadata: metadata)
    }

    private func deleteStoragePaths(_ paths: [String]) async {
        for path in paths {
            try? await storage.reference(withPath: path).delete()
        }
    }

    private func resized(_ image: UIImage, maxEdge: CGFloat) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        guard longest > maxEdge, longest > 0 else { return image }
        let scale = maxEdge / longest
        let newSize = CGSize(
            width: (image.size.width * scale).rounded(),
            height: (image.size.height * scale).rounded()
        )
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}

enum PlaceContributionError: LocalizedError {
    case notSignedIn
    case noPhotos
    case noChanges
    case encodeFailed
    case decodeFailed

    var errorDescription: String? {
        switch self {
        case .notSignedIn:
            return "contribute.error.sign_in".localized
        case .noPhotos:
            return "contribute.error.no_photos".localized
        case .noChanges:
            return "Please provide photos or suggest changes to hours, amenities, or description."
        case .encodeFailed, .decodeFailed:
            return "contribute.error.upload_failed".localized
        }
    }
}

private extension UIImage {
    func normalizedForContribution() -> UIImage {
        guard imageOrientation != .up else { return self }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
