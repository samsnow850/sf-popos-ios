import Foundation

public struct LocationOverrideData: Sendable, Equatable {
    public var permanentlyClosed: Bool
    public var closedMessage: String?
    public var hoursOverride: String?
    public var photosUnderReview: Bool
    public var suppressImages: Bool
    public var hidden: Bool
    public var nameOverride: String?
    public var addressOverride: String?
    public var descriptionOverride: String?
    public var typeOverride: String?
    public var amenitiesOverride: String?
    public var foodServiceOverride: String?
    public var restroomsOverride: String?
    public var accessibilityOverride: String?
    public var latitudeOverride: Double?
    public var longitudeOverride: Double?
    public var discoveryTags: Set<POPOSDiscoveryTag>
    public var accessNotesOverride: String?
    public var lastVerifiedAt: Date?
    public var verificationSource: POPOSVerificationSource?

    public init(
        permanentlyClosed: Bool = false,
        closedMessage: String? = nil,
        hoursOverride: String? = nil,
        photosUnderReview: Bool = false,
        suppressImages: Bool = false,
        hidden: Bool = false,
        nameOverride: String? = nil,
        addressOverride: String? = nil,
        descriptionOverride: String? = nil,
        typeOverride: String? = nil,
        amenitiesOverride: String? = nil,
        foodServiceOverride: String? = nil,
        restroomsOverride: String? = nil,
        accessibilityOverride: String? = nil,
        latitudeOverride: Double? = nil,
        longitudeOverride: Double? = nil,
        discoveryTags: Set<POPOSDiscoveryTag> = [],
        accessNotesOverride: String? = nil,
        lastVerifiedAt: Date? = nil,
        verificationSource: POPOSVerificationSource? = nil
    ) {
        self.permanentlyClosed = permanentlyClosed
        self.closedMessage = closedMessage?.nonEmpty
        self.hoursOverride = hoursOverride?.nonEmpty
        self.photosUnderReview = photosUnderReview
        self.suppressImages = suppressImages
        self.hidden = hidden
        self.nameOverride = nameOverride?.nonEmpty
        self.addressOverride = addressOverride?.nonEmpty
        self.descriptionOverride = descriptionOverride?.nonEmpty
        self.typeOverride = typeOverride?.nonEmpty
        self.amenitiesOverride = amenitiesOverride?.nonEmpty
        self.foodServiceOverride = foodServiceOverride?.nonEmpty
        self.restroomsOverride = restroomsOverride?.nonEmpty
        self.accessibilityOverride = accessibilityOverride?.nonEmpty
        self.latitudeOverride = latitudeOverride
        self.longitudeOverride = longitudeOverride
        self.discoveryTags = discoveryTags
        self.accessNotesOverride = accessNotesOverride?.nonEmpty
        self.lastVerifiedAt = lastVerifiedAt
        self.verificationSource = verificationSource
    }

    /// True when this document has nothing left to tell clients.
    public var isEmpty: Bool {
        !permanentlyClosed
            && (closedMessage?.isEmpty ?? true)
            && (hoursOverride?.isEmpty ?? true)
            && !photosUnderReview
            && !suppressImages
            && !hidden
            && (nameOverride?.isEmpty ?? true)
            && (addressOverride?.isEmpty ?? true)
            && (descriptionOverride?.isEmpty ?? true)
            && (typeOverride?.isEmpty ?? true)
            && (amenitiesOverride?.isEmpty ?? true)
            && (foodServiceOverride?.isEmpty ?? true)
            && (restroomsOverride?.isEmpty ?? true)
            && (accessibilityOverride?.isEmpty ?? true)
            && latitudeOverride == nil
            && longitudeOverride == nil
            && discoveryTags.isEmpty
            && (accessNotesOverride?.isEmpty ?? true)
            && lastVerifiedAt == nil
            && verificationSource == nil
    }

    public var hasHoursOverride: Bool {
        !(hoursOverride?.isEmpty ?? true)
    }

    public var hasInfoOverride: Bool {
        !(nameOverride?.isEmpty ?? true)
            || !(addressOverride?.isEmpty ?? true)
            || !(descriptionOverride?.isEmpty ?? true)
            || !(typeOverride?.isEmpty ?? true)
            || !(amenitiesOverride?.isEmpty ?? true)
            || !(foodServiceOverride?.isEmpty ?? true)
            || !(restroomsOverride?.isEmpty ?? true)
            || !(accessibilityOverride?.isEmpty ?? true)
            || latitudeOverride != nil
            || longitudeOverride != nil
            || !discoveryTags.isEmpty
            || !(accessNotesOverride?.isEmpty ?? true)
    }

    /// Body written to Firestore. Omitted keys disappear on a full-document `setData`.
    public func firestoreFields() -> [String: Any] {
        var data: [String: Any] = [
            "permanentlyClosed": permanentlyClosed,
            "suppressImages": suppressImages,
            "hidden": hidden
        ]
        if photosUnderReview { data["photosUnderReview"] = true }
        if let closedMessage { data["closedMessage"] = closedMessage }
        if let hoursOverride { data["hoursOverride"] = hoursOverride }
        if let nameOverride { data["nameOverride"] = nameOverride }
        if let addressOverride { data["addressOverride"] = addressOverride }
        if let descriptionOverride { data["descriptionOverride"] = descriptionOverride }
        if let typeOverride { data["typeOverride"] = typeOverride }
        if let amenitiesOverride { data["amenitiesOverride"] = amenitiesOverride }
        if let foodServiceOverride { data["foodServiceOverride"] = foodServiceOverride }
        if let restroomsOverride { data["restroomsOverride"] = restroomsOverride }
        if let accessibilityOverride { data["accessibilityOverride"] = accessibilityOverride }
        if let latitudeOverride { data["latitudeOverride"] = latitudeOverride }
        if let longitudeOverride { data["longitudeOverride"] = longitudeOverride }
        if !discoveryTags.isEmpty { data["discoveryTags"] = discoveryTags.map(\.rawValue).sorted() }
        if let accessNotesOverride { data["accessNotesOverride"] = accessNotesOverride }
        if let lastVerifiedAt { data["lastVerifiedAt"] = lastVerifiedAt }
        if let verificationSource { data["verificationSource"] = verificationSource.rawValue }
        return data
    }

    public static func fromFirestore(_ data: [String: Any]) -> LocationOverrideData {
        LocationOverrideData(
            permanentlyClosed: data["permanentlyClosed"] as? Bool ?? false,
            closedMessage: data["closedMessage"] as? String,
            hoursOverride: data["hoursOverride"] as? String,
            photosUnderReview: data["photosUnderReview"] as? Bool ?? false,
            suppressImages: data["suppressImages"] as? Bool ?? false,
            hidden: data["hidden"] as? Bool ?? false,
            nameOverride: data["nameOverride"] as? String,
            addressOverride: data["addressOverride"] as? String,
            descriptionOverride: data["descriptionOverride"] as? String,
            typeOverride: data["typeOverride"] as? String,
            amenitiesOverride: data["amenitiesOverride"] as? String,
            foodServiceOverride: data["foodServiceOverride"] as? String,
            restroomsOverride: data["restroomsOverride"] as? String,
            accessibilityOverride: data["accessibilityOverride"] as? String,
            latitudeOverride: Self.doubleValue(data["latitudeOverride"]),
            longitudeOverride: Self.doubleValue(data["longitudeOverride"]),
            discoveryTags: Set((data["discoveryTags"] as? [String] ?? []).compactMap(POPOSDiscoveryTag.init(rawValue:))),
            accessNotesOverride: data["accessNotesOverride"] as? String,
            lastVerifiedAt: data["lastVerifiedAt"] as? Date,
            verificationSource: (data["verificationSource"] as? String).flatMap(POPOSVerificationSource.init(rawValue:))
        )
    }

    private static func doubleValue(_ raw: Any?) -> Double? {
        switch raw {
        case let value as Double: return value
        case let value as Int: return Double(value)
        case let value as Int64: return Double(value)
        case let value as NSNumber: return value.doubleValue
        case let value as String: return Double(value)
        default: return nil
        }
    }
}

public enum LocationOverrides {
    public static var byLocationName: [String: LocationOverrideData] = [:]

    private static func bundledPermanentlyClosedNames() -> Set<String> {
        ["543 Howard"]
    }

    public static func override(for locationName: String) -> LocationOverrideData? {
        byLocationName[locationName]
    }

    public static func isPermanentlyClosed(_ location: POPOSLocation) -> Bool {
        isPermanentlyClosed(name: location.name)
    }

    public static func isPermanentlyClosed(name: String) -> Bool {
        if let override = byLocationName[name], override.permanentlyClosed {
            return true
        }
        return bundledPermanentlyClosedNames().contains(name)
    }

    public static func isHidden(_ location: POPOSLocation) -> Bool {
        isHidden(name: location.name)
    }

    public static func isHidden(name: String) -> Bool {
        byLocationName[name]?.hidden == true
    }

    public static func effectiveHours(for location: POPOSLocation) -> String {
        if let override = byLocationName[location.name],
           let hoursOverride = override.hoursOverride,
           !hoursOverride.isEmpty {
            return hoursOverride
        }
        return location.hours
    }

    public static func shouldSuppressImages(for location: POPOSLocation) -> Bool {
        byLocationName[location.name]?.suppressImages == true
    }

    public static func showsImages(for location: POPOSLocation) -> Bool {
        location.hasBundledImage && !shouldSuppressImages(for: location)
    }

    public static func customClosedMessage(for locationName: String) -> String? {
        guard let override = byLocationName[locationName],
              override.permanentlyClosed,
              let message = override.closedMessage,
              !message.isEmpty else {
            return nil
        }
        return message
    }

    /// Bundled catalog with live patches applied, excluding places an admin has hidden.
    public static func publicCatalog(
        from locations: [POPOSLocation] = LocationDataManager.shared.allLocations
    ) -> [POPOSLocation] {
        locations.compactMap { location in
            guard !isHidden(location) else { return nil }
            return resolved(location)
        }
    }

    /// Bundled catalog with live patches applied, including hidden places (admin lists).
    public static func resolvedCatalog(
        from locations: [POPOSLocation] = LocationDataManager.shared.allLocations
    ) -> [POPOSLocation] {
        locations.map { resolved($0) }
    }

    /// Applies live Firestore patches. `name`, `id`, and `imageName` stay as the bundled
    /// identity so favorites, Storage paths, and override document IDs remain stable.
    public static func resolved(_ location: POPOSLocation) -> POPOSLocation {
        guard let override = byLocationName[location.name], !override.isEmpty else {
            return location
        }
        return location.applying(override)
    }
}
