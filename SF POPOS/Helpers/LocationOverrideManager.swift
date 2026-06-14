//
//  LocationOverrideManager.swift
//  SF POPOS
//

import Foundation
import FirebaseFirestore
import FirebaseAuth
import POPOSShared

class LocationOverrideManager: ObservableObject {
    static let shared = LocationOverrideManager()

    @Published private(set) var lastUpdated = Date()

    private let db = Firestore.firestore()

    private init() {}

    func fetchOverrides(completion: ((Result<Void, Error>) -> Void)? = nil) {
        db.collection("locationOverrides").getDocuments { snapshot, error in
            if let error = error {
                DispatchQueue.main.async {
                    completion?(.failure(error))
                }
                return
            }

            var overrides: [String: LocationOverrideData] = [:]
            for document in snapshot?.documents ?? [] {
                let data = document.data()
                let override = LocationOverrideData(
                    permanentlyClosed: data["permanentlyClosed"] as? Bool ?? false,
                    closedMessage: data["closedMessage"] as? String,
                    hoursOverride: data["hoursOverride"] as? String,
                    suppressImages: data["suppressImages"] as? Bool ?? false
                )
                overrides[document.documentID] = override
            }

            DispatchQueue.main.async {
                LocationOverrides.byLocationName = overrides
                self.lastUpdated = Date()
                completion?(.success(()))
            }
        }
    }

    func applyOverride(
        locationName: String,
        permanentlyClosed: Bool? = nil,
        closedMessage: String? = nil,
        hoursOverride: String? = nil,
        clearHoursOverride: Bool = false,
        suppressImages: Bool? = nil,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        var existing = LocationOverrides.byLocationName[locationName] ?? LocationOverrideData()
        if let permanentlyClosed {
            existing.permanentlyClosed = permanentlyClosed
        }
        if let closedMessage {
            existing.closedMessage = closedMessage
        }
        if clearHoursOverride {
            existing.hoursOverride = nil
        } else if let hoursOverride {
            existing.hoursOverride = hoursOverride
        }
        if let suppressImages {
            existing.suppressImages = suppressImages
        }

        var data: [String: Any] = [
            "updatedAt": Timestamp(date: Date())
        ]
        if let uid = Auth.auth().currentUser?.uid {
            data["updatedBy"] = uid
        }
        data["permanentlyClosed"] = existing.permanentlyClosed
        if let closedMessage = existing.closedMessage, !closedMessage.isEmpty {
            data["closedMessage"] = closedMessage
        }
        if let hoursOverride = existing.hoursOverride, !hoursOverride.isEmpty {
            data["hoursOverride"] = hoursOverride
        }
        data["suppressImages"] = existing.suppressImages

        db.collection("locationOverrides").document(locationName).setData(data, merge: true) { error in
            if let error = error {
                completion(.failure(error))
                return
            }
            DispatchQueue.main.async {
                LocationOverrides.byLocationName[locationName] = existing
                self.lastUpdated = Date()
                completion(.success(()))
            }
        }
    }

    func removeOverrideField(
        locationName: String,
        removePermanentlyClosed: Bool = false,
        removeHoursOverride: Bool = false,
        removeSuppressImages: Bool = false,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        var existing = LocationOverrides.byLocationName[locationName] ?? LocationOverrideData()
        if removePermanentlyClosed {
            existing.permanentlyClosed = false
            existing.closedMessage = nil
        }
        if removeHoursOverride {
            existing.hoursOverride = nil
        }
        if removeSuppressImages {
            existing.suppressImages = false
        }

        let isEmpty = !existing.permanentlyClosed
            && (existing.closedMessage?.isEmpty ?? true)
            && (existing.hoursOverride?.isEmpty ?? true)
            && !existing.suppressImages

        if isEmpty {
            db.collection("locationOverrides").document(locationName).delete { error in
                if let error = error {
                    completion(.failure(error))
                    return
                }
                DispatchQueue.main.async {
                    LocationOverrides.byLocationName.removeValue(forKey: locationName)
                    self.lastUpdated = Date()
                    completion(.success(()))
                }
            }
            return
        }

        applyOverride(
            locationName: locationName,
            permanentlyClosed: existing.permanentlyClosed,
            closedMessage: existing.closedMessage,
            hoursOverride: existing.hoursOverride,
            suppressImages: existing.suppressImages,
            completion: completion
        )
    }

    /// Removes all live overrides for a location (undo admin changes in the app).
    func clearAllOverrides(locationName: String, completion: @escaping (Result<Void, Error>) -> Void) {
        removeOverrideField(
            locationName: locationName,
            removePermanentlyClosed: true,
            removeHoursOverride: true,
            removeSuppressImages: true,
            completion: completion
        )
    }
}
