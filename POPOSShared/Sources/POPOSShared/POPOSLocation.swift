import Foundation
import SwiftUI

public struct POPOSLocation: Identifiable, Hashable {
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
    
    // Get all image paths for this location
    public func getAllImagePaths() -> [String] {
        // Extract base path (e.g., "popos/100 First/100 First" from "popos/100 First/100 First-1")
        let components = imageName.split(separator: "/")
        guard components.count >= 2 else { return [imageName] }
        
        let directory = components.dropLast().joined(separator: "/")
        let lastComponent = String(components.last!)
        
        // Extract base name (remove "-1" suffix if present)
        let baseName = lastComponent.replacingOccurrences(of: "-\\d+$", with: "", options: .regularExpression)
        let basePath = "\(directory)/\(baseName)"
        
        var images: [String] = []
        var index = 1
        
        // Helper function to check if image exists using multiple methods
        func imageExists(imagePath: String) -> Bool {
            let pathComponents = imagePath.split(separator: "/")
            let filename = String(pathComponents.last!)
            
            // Method 1: With full directory structure
            if pathComponents.count >= 2 {
                let dir = pathComponents.dropLast().joined(separator: "/")
                if Bundle.main.path(forResource: filename, ofType: "jpg", inDirectory: dir) != nil ||
                   Bundle.main.path(forResource: filename, ofType: "jpeg", inDirectory: dir) != nil {
                    return true
                }
            }
            
            // Method 2: Try with assets/ prefix
            if Bundle.main.path(forResource: "assets/\(imagePath)", ofType: "jpg") != nil ||
               Bundle.main.path(forResource: "assets/\(imagePath)", ofType: "jpeg") != nil {
                return true
            }
            
            // Method 3: Just the filename
            if Bundle.main.path(forResource: filename, ofType: "jpg") != nil ||
               Bundle.main.path(forResource: filename, ofType: "jpeg") != nil {
                return true
            }
            
            // Method 4: Full path as resource name
            if Bundle.main.path(forResource: imagePath, ofType: "jpg") != nil ||
               Bundle.main.path(forResource: imagePath, ofType: "jpeg") != nil {
                return true
            }
            
            return false
        }
        
        // Try to find all numbered images (up to 20)
        while index <= 20 {
            let imagePath = "\(basePath)-\(index)"
            if imageExists(imagePath: imagePath) {
                images.append(imagePath)
                index += 1
            } else {
                // If we can't find this one, stop looking
                break
            }
        }
        
        return images.isEmpty ? [imageName] : images
    }
}

// Extension for localized description
public extension POPOSLocation {
    // Localized description - falls back to original if translation not found
    var localizedDescription: String {
        // Create a key from the location name (sanitize for use as key)
        let key = "popos.\(name.replacingOccurrences(of: " ", with: "_").lowercased()).description"
        // Use LanguageManager to get the correct bundle for localization
        let bundle = LanguageManager.shared.bundle
        let localized = NSLocalizedString(key, bundle: bundle, comment: "")
        // If the localized string is the same as the key, it means no translation was found
        if localized == key {
            return description
        }
        return localized
    }
    
    // Localized name - falls back to original if translation not found
    var localizedName: String {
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
}
