//
//  PlaceRatingsManager.swift
//  SF POPOS
//
//  Reads cached Google Places ratings from Firestore (`placeRatings/{locationId}`).
//

import Foundation
import FirebaseFirestore

struct PlaceReview: Identifiable, Equatable {
    let id = UUID()
    let authorName: String
    let authorUri: String?
    let authorPhotoUri: String?
    let rating: Double
    let text: String
    let relativeTime: String
}

struct PlaceRatingSnapshot: Equatable {
    let locationId: String
    let locationName: String
    let rating: Double
    let reviewCount: Int
    let googleMapsUri: String?
    let reviews: [PlaceReview]
    let fetchedAt: Date?
}

@MainActor
final class PlaceRatingsManager: ObservableObject {
    static let shared = PlaceRatingsManager()

    @Published private(set) var ratingsByLocationId: [String: PlaceRatingSnapshot] = [:]

    private let db = Firestore.firestore()
    private var listener: ListenerRegistration?

    private init() {}

    func startListening() {
        guard listener == nil else { return }
        listener = db.collection("placeRatings").addSnapshotListener { [weak self] snapshot, error in
            guard let self else { return }
            if let error {
                print("PlaceRatingsManager listen error: \(error.localizedDescription)")
                return
            }
            guard let snapshot else { return }
            let decoded = snapshot.documents.compactMap { document in
                Self.decode(documentID: document.documentID, data: document.data())
            }
            Task { @MainActor in
                self.ratingsByLocationId = Dictionary(
                    uniqueKeysWithValues: decoded.map { ($0.locationId.lowercased(), $0) }
                )
            }
        }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
    }

    func snapshot(for locationId: UUID) -> PlaceRatingSnapshot? {
        ratingsByLocationId[locationId.uuidString.lowercased()]
            ?? ratingsByLocationId.values.first { $0.locationId.lowercased() == locationId.uuidString.lowercased() }
    }

    func snapshot(forName locationName: String) -> PlaceRatingSnapshot? {
        ratingsByLocationId.values.first { $0.locationName == locationName }
    }

    private static func intValue(_ value: Any?) -> Int {
        if let value = value as? Int { return value }
        if let value = value as? Int64 { return Int(value) }
        if let value = value as? NSNumber { return value.intValue }
        return 0
    }

    private static func doubleValue(_ value: Any?) -> Double {
        if let value = value as? Double { return value }
        if let value = value as? NSNumber { return value.doubleValue }
        return 0
    }

    private static func decode(documentID: String, data: [String: Any]) -> PlaceRatingSnapshot? {
        let locationId = data["locationId"] as? String ?? documentID
        guard let locationName = data["locationName"] as? String else { return nil }

        let rating = doubleValue(data["rating"])
        let reviewCount = intValue(data["reviewCount"])
        let googleMapsUri = data["googleMapsUri"] as? String
        let fetchedAt = (data["fetchedAt"] as? Timestamp)?.dateValue()

        let reviewsRaw = data["reviews"] as? [[String: Any]] ?? []
        let reviews = reviewsRaw.compactMap { row -> PlaceReview? in
            guard let authorName = row["authorName"] as? String else { return nil }
            return PlaceReview(
                authorName: authorName,
                authorUri: row["authorUri"] as? String,
                authorPhotoUri: row["authorPhotoUri"] as? String,
                rating: doubleValue(row["rating"]),
                text: row["text"] as? String ?? "",
                relativeTime: row["relativeTime"] as? String ?? ""
            )
        }

        return PlaceRatingSnapshot(
            locationId: locationId,
            locationName: locationName,
            rating: rating,
            reviewCount: reviewCount,
            googleMapsUri: googleMapsUri,
            reviews: reviews,
            fetchedAt: fetchedAt
        )
    }
}
