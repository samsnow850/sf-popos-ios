//
//  LocationReportManager.swift
//  SF POPOS
//

import Foundation
import UIKit
import FirebaseFirestore
import FirebaseAuth

enum LocationReportIssueKey {
    static let allKeys: [String] = [
        "closedDuringVisit",
        "placeNoLongerExists",
        "imagesInaccurate",
        "imagesInappropriate",
        "imagesNotRelated",
        "hoursIncorrect",
        "addressIncorrect",
        "amenitiesIncorrect"
    ]
}

enum LocationReportStatus: String {
    case pending
    case resolved
    case dismissed
}

enum LocationReportType: String { case issue, confirmation }

struct LocationReportDeviceInfo: Codable {
    let platform: String
    let osVersion: String
    let appVersion: String
    let deviceModel: String

    static func current() -> LocationReportDeviceInfo {
        LocationReportDeviceInfo(
            platform: "iOS",
            osVersion: UIDevice.current.systemVersion,
            appVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown",
            deviceModel: UIDevice.current.model
        )
    }

    func toFirestoreData() -> [String: String] {
        [
            "platform": platform,
            "osVersion": osVersion,
            "appVersion": appVersion,
            "deviceModel": deviceModel
        ]
    }
}

struct LocationReportSubmission: Identifiable {
    let id: String
    let locationName: String
    let locationId: String?
    let locationAddressSnapshot: String
    let locationHoursSnapshot: String
    let issues: [String: Bool]
    let notes: String?
    let reporterUserId: String?
    let reporterEmail: String?
    let deviceInfo: LocationReportDeviceInfo
    let status: LocationReportStatus
    let submittedAt: Date
    let resolvedAt: Date?
    let resolvedBy: String?
    let adminNotes: String?
    let reportType: LocationReportType
    let observedOpen: Bool?

    var selectedIssueCount: Int {
        issues.values.filter { $0 }.count
    }

    init(
        id: String = UUID().uuidString,
        locationName: String,
        locationId: String? = nil,
        locationAddressSnapshot: String,
        locationHoursSnapshot: String,
        issues: [String: Bool],
        notes: String? = nil,
        reporterUserId: String? = nil,
        reporterEmail: String? = nil,
        deviceInfo: LocationReportDeviceInfo = .current(),
        status: LocationReportStatus = .pending,
        submittedAt: Date = Date(),
        resolvedAt: Date? = nil,
        resolvedBy: String? = nil,
        adminNotes: String? = nil,
        reportType: LocationReportType = .issue,
        observedOpen: Bool? = nil
    ) {
        self.id = id
        self.locationName = locationName
        self.locationId = locationId
        self.locationAddressSnapshot = locationAddressSnapshot
        self.locationHoursSnapshot = locationHoursSnapshot
        self.issues = issues
        self.notes = notes
        self.reporterUserId = reporterUserId
        self.reporterEmail = reporterEmail
        self.deviceInfo = deviceInfo
        self.status = status
        self.submittedAt = submittedAt
        self.resolvedAt = resolvedAt
        self.resolvedBy = resolvedBy
        self.adminNotes = adminNotes
        self.reportType = reportType
        self.observedOpen = observedOpen
    }

    /// Trim limits applied before writing, so an oversized value is shortened here instead of
    /// being rejected by the backend after the user has already tapped Submit. `firestore.rules`
    /// allows more headroom than this (5000 characters of free text) so that builds already on
    /// the App Store, which do not trim at all, keep working.
    enum Limits {
        static let notesCharacters = 2000
        static let snapshotCharacters = 500
        static let nameCharacters = 200
    }

    /// Payload for a new report. A new report is always `pending`, and the resolution fields
    /// (`resolvedAt`, `resolvedBy`, `adminNotes`) are deliberately omitted: `firestore.rules`
    /// rejects a create that carries them or that claims any other status, so only an admin can
    /// set them later via `updateReportStatus`.
    func toFirestoreCreateData() -> [String: Any] {
        // `submittedAt` is the server's clock, not the device's: `firestore.rules` requires it to
        // equal `request.time` so a client cannot backdate or postdate a report.
        var data: [String: Any] = [
            "id": id,
            "locationName": String(locationName.prefix(Limits.nameCharacters)),
            "locationAddressSnapshot": String(locationAddressSnapshot.prefix(Limits.snapshotCharacters)),
            "locationHoursSnapshot": String(locationHoursSnapshot.prefix(Limits.snapshotCharacters)),
            "issues": issues.filter { LocationReportIssueKey.allKeys.contains($0.key) },
            "deviceInfo": deviceInfo.toFirestoreData(),
            "status": LocationReportStatus.pending.rawValue,
            "submittedAt": FieldValue.serverTimestamp(),
            "reportType": reportType.rawValue
        ]
        if let locationId, !locationId.isEmpty {
            data["locationId"] = locationId
        }
        if let notes, !notes.isEmpty {
            data["notes"] = String(notes.prefix(Limits.notesCharacters))
        }
        if let reporterUserId, !reporterUserId.isEmpty {
            data["reporterUserId"] = reporterUserId
        }
        if let reporterEmail, !reporterEmail.isEmpty {
            data["reporterEmail"] = reporterEmail
        }
        if let observedOpen { data["observedOpen"] = observedOpen }
        return data
    }

    static func fromFirestoreData(_ data: [String: Any]) -> LocationReportSubmission? {
        guard let id = data["id"] as? String,
              let locationName = data["locationName"] as? String,
              let locationAddressSnapshot = data["locationAddressSnapshot"] as? String,
              let locationHoursSnapshot = data["locationHoursSnapshot"] as? String,
              let issuesRaw = data["issues"] as? [String: Any],
              let statusRaw = data["status"] as? String,
              let status = LocationReportStatus(rawValue: statusRaw),
              let submittedAtTimestamp = data["submittedAt"] as? Timestamp else {
            return nil
        }

        var issues: [String: Bool] = [:]
        for (key, value) in issuesRaw {
            if let boolValue = value as? Bool {
                issues[key] = boolValue
            }
        }

        let deviceRaw = data["deviceInfo"] as? [String: Any] ?? [:]
        let deviceInfo = LocationReportDeviceInfo(
            platform: deviceRaw["platform"] as? String ?? "unknown",
            osVersion: deviceRaw["osVersion"] as? String ?? "unknown",
            appVersion: deviceRaw["appVersion"] as? String ?? "unknown",
            deviceModel: deviceRaw["deviceModel"] as? String ?? "unknown"
        )

        return LocationReportSubmission(
            id: id,
            locationName: locationName,
            locationId: data["locationId"] as? String,
            locationAddressSnapshot: locationAddressSnapshot,
            locationHoursSnapshot: locationHoursSnapshot,
            issues: issues,
            notes: data["notes"] as? String,
            reporterUserId: data["reporterUserId"] as? String,
            reporterEmail: data["reporterEmail"] as? String,
            deviceInfo: deviceInfo,
            status: status,
            submittedAt: submittedAtTimestamp.dateValue(),
            resolvedAt: (data["resolvedAt"] as? Timestamp)?.dateValue(),
            resolvedBy: data["resolvedBy"] as? String,
            adminNotes: data["adminNotes"] as? String,
            reportType: (data["reportType"] as? String).flatMap(LocationReportType.init(rawValue:)) ?? .issue,
            observedOpen: data["observedOpen"] as? Bool
        )
    }
}

class LocationReportManager: ObservableObject {
    static let shared = LocationReportManager()

    private let db = Firestore.firestore()

    private init() {}

    /// Submits a report. Reporting is open to signed-out users, so this does not require an
    /// account; `firestore.rules` constrains what a report may contain instead.
    func submitReport(_ report: LocationReportSubmission, completion: @escaping (Result<Void, Error>) -> Void) {
        db.collection("locationReports")
            .document(report.id)
            .setData(report.toFirestoreCreateData()) { error in
                if let error = error {
                    completion(.failure(error))
                } else {
                    completion(.success(()))
                }
            }
    }

    func submitConfirmation(for location: POPOSLocation, completion: @escaping (Result<Void, Error>) -> Void) {
        let user = AuthManager.shared.user
        submitReport(LocationReportSubmission(
            locationName: location.name,
            locationId: location.id.uuidString,
            locationAddressSnapshot: location.address,
            locationHoursSnapshot: LocationOverrides.effectiveHours(for: location),
            issues: [:],
            reporterUserId: user?.uid,
            reporterEmail: user?.email,
            reportType: .confirmation,
            observedOpen: isLocationOpenNow(location)
        ), completion: completion)
    }

    func latestPendingID(locationName: String) async throws -> String? {
        let snapshot = try await db.collection("locationReports")
            .whereField("locationName", isEqualTo: locationName)
            .whereField("status", isEqualTo: "pending")
            .getDocuments()
        return snapshot.documents.compactMap { LocationReportSubmission.fromFirestoreData($0.data()) }
            .max { $0.submittedAt < $1.submittedAt }?.id
    }

    func fetchAllReports(completion: @escaping (Result<[LocationReportSubmission], Error>) -> Void) {
        db.collection("locationReports")
            .order(by: "submittedAt", descending: true)
            .getDocuments { snapshot, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }
                let reports = snapshot?.documents.compactMap { doc -> LocationReportSubmission? in
                    LocationReportSubmission.fromFirestoreData(doc.data())
                } ?? []
                completion(.success(reports))
            }
    }

    func fetchReport(id: String, completion: @escaping (Result<LocationReportSubmission?, Error>) -> Void) {
        db.collection("locationReports").document(id).getDocument { snapshot, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            guard let snapshot, snapshot.exists, let data = snapshot.data() else {
                completion(.success(nil))
                return
            }
            completion(.success(LocationReportSubmission.fromFirestoreData(data)))
        }
    }

    func saveAdminNotes(id: String, notes: String, completion: @escaping (Result<Void, Error>) -> Void) {
        db.collection("locationReports").document(id).updateData(["adminNotes": notes]) { error in
            if let error {
                completion(.failure(error))
            } else {
                AdminAuditLog.record("report", outcome: "Notes updated", targetID: id, title: "Updated report notes")
                completion(.success(()))
            }
        }
    }

    func updateReportStatus(
        id: String,
        status: LocationReportStatus,
        adminNotes: String? = nil,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        var data: [String: Any] = [
            "status": status.rawValue
        ]
        if status == .resolved || status == .dismissed {
            data["resolvedAt"] = Timestamp(date: Date())
            if let uid = Auth.auth().currentUser?.uid {
                data["resolvedBy"] = uid
            }
        }
        if status == .pending {
            data["resolvedAt"] = FieldValue.delete()
            data["resolvedBy"] = FieldValue.delete()
        }
        if let adminNotes {
            data["adminNotes"] = adminNotes
        }

        db.collection("locationReports").document(id).updateData(data) { error in
            if let error = error {
                completion(.failure(error))
            } else {
                AdminAuditLog.record("report", outcome: status.rawValue.capitalized, targetID: id, title: "Updated location report")
                completion(.success(()))
            }
        }
    }

    func deleteReport(id: String, completion: @escaping (Result<Void, Error>) -> Void) {
        db.collection("locationReports").document(id).delete { error in
            if let error = error {
                completion(.failure(error))
            } else {
                AdminAuditLog.record("report", outcome: "Deleted", targetID: id, title: "Deleted location report")
                completion(.success(()))
            }
        }
    }
}
