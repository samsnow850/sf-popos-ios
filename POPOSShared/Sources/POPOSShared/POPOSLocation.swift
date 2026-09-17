import Foundation
import SwiftUI

public struct POPOSLocation: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let address: String
    public let description: String
    public let imageName: String // Base path for images (e.g., "popos/100 First/100 First")
    public let distance: String // Mock distance
    public let hours: String
    public let type: String? // Type from CSV (e.g., "Indoor Park", "Plaza", "Sky Terrace")
    public let latitude: Double?
    public let longitude: Double?
    public let fullDescription: String? // Full description from CSV
    public let amenities: String? // Special amenities
    public let foodService: String? // Food service info
    public let restrooms: String? // Restroom info
    public let accessibility: String? // Accessibility info
    public let rating: Double? // Rating (e.g., 4.4)
    public let reviewCount: Int? // Number of reviews (e.g., 46)

    public init(id: UUID? = nil, name: String, address: String, description: String, imageName: String, distance: String, hours: String, type: String? = nil, latitude: Double? = nil, longitude: Double? = nil, fullDescription: String? = nil, amenities: String? = nil, foodService: String? = nil, restrooms: String? = nil, accessibility: String? = nil, rating: Double? = nil, reviewCount: Int? = nil) {
        // Generate deterministic ID from name if not provided
        // This ensures IDs are consistent between app launches and with the widget
        if let id = id {
            self.id = id
        } else {
            self.id = Self.uuid(from: name)
        }
        self.name = name
        self.address = address
        self.description = description
        self.imageName = imageName
        self.distance = distance
        self.hours = hours
        self.type = type
        self.latitude = latitude
        self.longitude = longitude
        self.fullDescription = fullDescription
        self.amenities = amenities
        self.foodService = foodService
        self.restrooms = restrooms
        self.accessibility = accessibility
        self.rating = rating
        self.reviewCount = reviewCount
    }
    
    // Helper to generate deterministic UUID from string
    // Uses a stable hash function that's consistent across app launches
    private static func uuid(from string: String) -> UUID {
        // Use a stable hash function (DJB hash) that's consistent across runs
        let data = string.data(using: .utf8) ?? Data()
        var hash1: UInt64 = 5381
        var hash2: UInt64 = 5381
        
        // Process data in two passes for better distribution
        for (index, byte) in data.enumerated() {
            if index % 2 == 0 {
                hash1 = ((hash1 << 5) &+ hash1) &+ UInt64(byte)
            } else {
                hash2 = ((hash2 << 5) &+ hash2) &+ UInt64(byte)
            }
        }
        
        // Combine hashes and convert to UUID format: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
        let uuidString = String(format: "%08llx-%04llx-%04llx-%04llx-%012llx",
                                hash1 & 0xFFFFFFFF,                    // 8 hex digits
                                (hash1 >> 32) & 0xFFFF,               // 4 hex digits
                                ((hash2 & 0x0FFF) | 0x5000),          // Version 5 (4 hex digits)
                                ((hash2 >> 12) & 0x3FFF) | 0x8000,    // Variant (4 hex digits)
                                hash2 >> 16)                           // 12 hex digits
        return UUID(uuidString: uuidString) ?? UUID()
    }
    
    // Get all bundled image paths for this location
    public func getAllImagePaths() -> [String] {
        POPOSBundledImageLocator.allImageNames(forBaseImageName: imageName)
    }

    /// Copies this record with live admin patches. Identity fields (`id`, `name`, `imageName`)
    /// stay on the bundled values so favorites and Storage paths do not move.
    public func applying(_ override: LocationOverrideData) -> POPOSLocation {
        POPOSLocation(
            id: id,
            name: name,
            address: override.addressOverride ?? address,
            description: override.descriptionOverride ?? description,
            imageName: imageName,
            distance: distance,
            hours: override.hoursOverride ?? hours,
            type: override.typeOverride ?? type,
            latitude: override.latitudeOverride ?? latitude,
            longitude: override.longitudeOverride ?? longitude,
            fullDescription: fullDescription,
            amenities: override.amenitiesOverride ?? amenities,
            foodService: override.foodServiceOverride ?? foodService,
            restrooms: override.restroomsOverride ?? restrooms,
            accessibility: override.accessibilityOverride ?? accessibility,
            rating: rating,
            reviewCount: reviewCount
        )
    }
}

// Extension for localized description
public extension POPOSLocation {
    // Localized description - translation first in non-English languages (admin overrides are
    // written in English only), then live admin text, then bundled copy.
    var localizedDescription: String {
        // Create a key from the location name (sanitize for use as key)
        let key = "popos.\(name.replacingOccurrences(of: " ", with: "_").lowercased()).description"
        // Use LanguageManager to get the correct bundle for localization
        let bundle = LanguageManager.shared.bundle
        let localized = NSLocalizedString(key, bundle: bundle, comment: "")
        // If the localized string is the same as the key, it means no translation was found
        let translation = localized == key ? nil : localized
        let isEnglish = LanguageManager.shared.effectiveLanguage.hasPrefix("en")

        if !isEnglish, let translation {
            return translation
        }
        if let override = LocationOverrides.override(for: name)?.descriptionOverride {
            return override
        }
        return translation ?? description
    }
    
    // Localized name - live admin display name wins, then translation, then bundled name.
    var localizedName: String {
        if let override = LocationOverrides.override(for: name)?.nameOverride {
            return override
        }
        let key = "popos.\(name.replacingOccurrences(of: " ", with: "_").lowercased()).name"
        // Use LanguageManager to get the correct bundle for localization
        let bundle = LanguageManager.shared.bundle
        let localized = NSLocalizedString(key, bundle: bundle, comment: "")
        if localized == key {
            return name
        }
        return localized
    }
    
    // Localized amenities - localizes each amenity in the comma-separated list
    var localizedAmenities: String? {
        guard let amenities = amenities else { return nil }
        
        // Use LanguageManager to get the correct bundle for localization
        let bundle = LanguageManager.shared.bundle
        
        // Split by comma and localize each amenity
        let amenityList = amenities.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let localizedList = amenityList.map { amenity -> String in
            let key = "amenity.\(amenity.lowercased().replacingOccurrences(of: " ", with: "_"))"
            let localized = NSLocalizedString(key, bundle: bundle, comment: "")
            if localized == key {
                return amenity
            }
            return localized
        }
        
        return localizedList.joined(separator: ", ")
    }
    
    // Localized type - falls back to original if translation not found
    var localizedType: String? {
        guard let type = type else { return nil }
        let key = "amenity.\(type.lowercased().replacingOccurrences(of: " ", with: "_"))"
        // Use LanguageManager to get the correct bundle for localization
        let bundle = LanguageManager.shared.bundle
        let localized = NSLocalizedString(key, bundle: bundle, comment: "")
        if localized == key {
            return type
        }
        return localized
    }

    // Sentinel value used by POPOS records that do not yet ship with bundled photos.
    // The image card UI swaps in `LocationImagePlaceholderView` when this is set.
    static let placeholderImageName = "placeholder/coming_soon"

    // True if this location ships with an actual bundled image asset.
    var hasBundledImage: Bool {
        return !imageName.isEmpty && imageName != Self.placeholderImageName
    }

    /// Identifier used for this POPOS in Firebase Storage paths and in the `popoImages`
    /// Firestore collection, e.g. "100 First" → "100-first".
    var popoID: String {
        POPOSImageIdentity.popoID(forLocationName: name)
    }

    /// Cloud image metadata for this POPOS, when the catalog has been fetched.
    @MainActor
    var remoteImageSet: POPOSRemoteImageSet? {
        POPOSImageCatalogStore.imageSet(for: self)
    }
}
