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
    private var listener: ListenerRegistration?

    private init() {}

    func fetchOverrides(completion: ((Result<Void, Error>) -> Void)? = nil) {
        startListening()
        db.collection("locationOverrides").getDocuments { snapshot, error in
            if let error = error {
                DispatchQueue.main.async {
                    self.applyOfflineGuideIfNeeded()
                    completion?(.failure(error))
                }
                return
            }

            self.apply(documents: snapshot?.documents ?? [])
            DispatchQueue.main.async {
                completion?(.success(()))
            }
        }
    }

    /// Live updates so an open app picks up admin edits without a restart.
    func startListening() {
        guard listener == nil else { return }
        listener = db.collection("locationOverrides").addSnapshotListener { [weak self] snapshot, error in
            guard let self else { return }
            if error != nil { self.applyOfflineGuideIfNeeded(); return }
            self.apply(documents: snapshot?.documents ?? [])
        }
    }

    private func applyOfflineGuideIfNeeded() {
        guard LocationOverrides.byLocationName.isEmpty, let guide = OfflineGuideManifest.loadVerified() else { return }
        LocationOverrides.byLocationName = guide.fallbackOverrides()
        DispatchQueue.main.async { self.lastUpdated = Date() }
    }

    func applyOverride(
        locationName: String,
        permanentlyClosed: Bool? = nil,
        closedMessage: String? = nil,
        hoursOverride: String? = nil,
        clearHoursOverride: Bool = false,
        photosUnderReview: Bool? = nil,
        suppressImages: Bool? = nil,
        hidden: Bool? = nil,
        nameOverride: String? = nil,
        clearNameOverride: Bool = false,
        addressOverride: String? = nil,
        clearAddressOverride: Bool = false,
        descriptionOverride: String? = nil,
        clearDescriptionOverride: Bool = false,
        typeOverride: String? = nil,
        clearTypeOverride: Bool = false,
        amenitiesOverride: String? = nil,
        clearAmenitiesOverride: Bool = false,
        foodServiceOverride: String? = nil,
        clearFoodServiceOverride: Bool = false,
        restroomsOverride: String? = nil,
        clearRestroomsOverride: Bool = false,
        accessibilityOverride: String? = nil,
        clearAccessibilityOverride: Bool = false,
        latitudeOverride: Double? = nil,
        clearLatitudeOverride: Bool = false,
        longitudeOverride: Double? = nil,
        clearLongitudeOverride: Bool = false,
        discoveryTags: Set<POPOSDiscoveryTag>? = nil,
        accessNotesOverride: String? = nil,
        clearAccessNotesOverride: Bool = false,
        lastVerifiedAt: Date? = nil,
        verificationSource: POPOSVerificationSource? = nil,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        var existing = LocationOverrides.byLocationName[locationName] ?? LocationOverrideData()
        if let permanentlyClosed {
            existing.permanentlyClosed = permanentlyClosed
        }
        if let closedMessage {
            existing.closedMessage = closedMessage.nonEmpty
        }
        if clearHoursOverride {
            existing.hoursOverride = nil
        } else if let hoursOverride {
            existing.hoursOverride = hoursOverride.nonEmpty
        }
        if let photosUnderReview { existing.photosUnderReview = photosUnderReview }
        if let suppressImages {
            existing.suppressImages = suppressImages
        }
        if let hidden {
            existing.hidden = hidden
        }
        if clearNameOverride {
            existing.nameOverride = nil
        } else if let nameOverride {
            existing.nameOverride = nameOverride.nonEmpty
        }
        if clearAddressOverride {
            existing.addressOverride = nil
        } else if let addressOverride {
            existing.addressOverride = addressOverride.nonEmpty
        }
        if clearDescriptionOverride {
            existing.descriptionOverride = nil
        } else if let descriptionOverride {
            existing.descriptionOverride = descriptionOverride.nonEmpty
        }
        if clearTypeOverride {
            existing.typeOverride = nil
        } else if let typeOverride {
            existing.typeOverride = typeOverride.nonEmpty
        }
        if clearAmenitiesOverride {
            existing.amenitiesOverride = nil
        } else if let amenitiesOverride {
            existing.amenitiesOverride = amenitiesOverride.nonEmpty
        }
        if clearFoodServiceOverride {
            existing.foodServiceOverride = nil
        } else if let foodServiceOverride {
            existing.foodServiceOverride = foodServiceOverride.nonEmpty
        }
        if clearRestroomsOverride {
            existing.restroomsOverride = nil
        } else if let restroomsOverride {
            existing.restroomsOverride = restroomsOverride.nonEmpty
        }
        if clearAccessibilityOverride {
            existing.accessibilityOverride = nil
        } else if let accessibilityOverride {
            existing.accessibilityOverride = accessibilityOverride.nonEmpty
        }
        if clearLatitudeOverride {
            existing.latitudeOverride = nil
        } else if let latitudeOverride {
            existing.latitudeOverride = latitudeOverride
        }
        if clearLongitudeOverride {
            existing.longitudeOverride = nil
        } else if let longitudeOverride {
            existing.longitudeOverride = longitudeOverride
        }
        if let discoveryTags { existing.discoveryTags = discoveryTags }
        if clearAccessNotesOverride { existing.accessNotesOverride = nil }
        else if let accessNotesOverride { existing.accessNotesOverride = accessNotesOverride.nonEmpty }
        if let lastVerifiedAt { existing.lastVerifiedAt = lastVerifiedAt }
        if let verificationSource { existing.verificationSource = verificationSource }

        saveOverride(existing, locationName: locationName, completion: completion)
    }

    func saveOverride(
        _ override: LocationOverrideData,
        locationName: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        if override.isEmpty {
            deleteOverride(locationName: locationName, completion: completion)
            return
        }

        var data = override.firestoreFields()
        data["updatedAt"] = Timestamp(date: Date())
        if let uid = Auth.auth().currentUser?.uid {
            data["updatedBy"] = uid
        }

        db.collection("locationOverrides").document(locationName).setData(data) { error in
            if let error = error {
                completion(.failure(error))
                return
            }
            DispatchQueue.main.async {
                let previous = LocationOverrides.byLocationName[locationName]
                let wasHidden = previous?.hidden ?? false
                let outcome = wasHidden == override.hidden ? "Updated" : (override.hidden ? "Hidden" : "Shown")
                AdminAuditLog.record("place", outcome: outcome, targetID: locationName, title: "\(outcome) \(locationName)")
                LocationOverrides.byLocationName[locationName] = override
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
        removeHidden: Bool = false,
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
        if removeHidden {
            existing.hidden = false
        }

        saveOverride(existing, locationName: locationName, completion: completion)
    }

    /// Removes all live overrides for a location (undo admin changes in the app).
    func clearAllOverrides(locationName: String, completion: @escaping (Result<Void, Error>) -> Void) {
        deleteOverride(locationName: locationName, completion: completion)
    }

    private func deleteOverride(
        locationName: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        db.collection("locationOverrides").document(locationName).delete { error in
            if let error = error {
                completion(.failure(error))
                return
            }
            DispatchQueue.main.async {
                if LocationOverrides.byLocationName.removeValue(forKey: locationName) != nil {
                    AdminAuditLog.record("place", outcome: "Reset", targetID: locationName, title: "Reset \(locationName) to bundled defaults")
                }
                self.lastUpdated = Date()
                completion(.success(()))
            }
        }
    }

    private func apply(documents: [QueryDocumentSnapshot]) {
        var overrides: [String: LocationOverrideData] = [:]
        for document in documents {
            var data = document.data()
            if let timestamp = data["lastVerifiedAt"] as? Timestamp {
                data["lastVerifiedAt"] = timestamp.dateValue()
            }
            overrides[document.documentID] = LocationOverrideData.fromFirestore(data)
        }
        let work = {
            LocationOverrides.byLocationName = overrides
            self.lastUpdated = Date()
        }
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }
}
