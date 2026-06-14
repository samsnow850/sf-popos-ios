import Foundation

public struct LocationOverrideData: Sendable, Equatable {
    public var permanentlyClosed: Bool
    public var closedMessage: String?
    public var hoursOverride: String?
    public var suppressImages: Bool

    public init(
        permanentlyClosed: Bool = false,
        closedMessage: String? = nil,
        hoursOverride: String? = nil,
        suppressImages: Bool = false
    ) {
        self.permanentlyClosed = permanentlyClosed
        self.closedMessage = closedMessage
        self.hoursOverride = hoursOverride
        self.suppressImages = suppressImages
    }
}

public enum LocationOverrides {
    public static var byLocationName: [String: LocationOverrideData] = [:]

    private static func bundledPermanentlyClosedNames() -> Set<String> {
        ["543 Howard", "Crocker Galleria"]
    }

    public static func override(for locationName: String) -> LocationOverrideData? {
        byLocationName[locationName]
    }

    public static func isPermanentlyClosed(_ location: POPOSLocation) -> Bool {
        if let override = byLocationName[location.name], override.permanentlyClosed {
            return true
        }
        return bundledPermanentlyClosedNames().contains(location.name)
    }

    public static func isPermanentlyClosed(name: String) -> Bool {
        if let override = byLocationName[name], override.permanentlyClosed {
            return true
        }
        return bundledPermanentlyClosedNames().contains(name)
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
}
