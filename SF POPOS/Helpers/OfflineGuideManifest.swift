import Foundation
import POPOSShared
import CryptoKit

struct OfflineGuideManifest: Codable {
    static let schemaVersion = 1
    let schemaVersion: Int
    let downloadedAt: Date
    let areas: [String]
    let locations: [OfflineGuideLocation]

    @MainActor static func writeCurrent(areas: Set<AreaFilter>) throws {
        let locations = LocationOverrides.publicCatalog().filter { areas.isEmpty || areas.contains(getAreaForLocation($0)) }.map(OfflineGuideLocation.init)
        let value = OfflineGuideManifest(schemaVersion: schemaVersion, downloadedAt: Date(), areas: areas.map(\.rawValue).sorted(), locations: locations)
        let directory = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("OfflineGuide", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(value)
        let guideURL = directory.appendingPathComponent("guide-v1.json")
        try data.write(to: guideURL, options: .atomic)
        let checksum = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        try Data(checksum.utf8).write(to: directory.appendingPathComponent("guide-v1.sha256"), options: .atomic)
    }

    static func loadVerified() -> OfflineGuideManifest? {
        guard let directory = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false).appendingPathComponent("OfflineGuide", isDirectory: true),
              let data = try? Data(contentsOf: directory.appendingPathComponent("guide-v1.json")),
              let expected = try? String(contentsOf: directory.appendingPathComponent("guide-v1.sha256"), encoding: .utf8) else { return nil }
        let actual = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        guard actual == expected, let value = try? JSONDecoder().decode(Self.self, from: data), value.schemaVersion == schemaVersion else { return nil }
        return value
    }

    static func clear() {
        guard let directory = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false).appendingPathComponent("OfflineGuide", isDirectory: true) else { return }
        try? FileManager.default.removeItem(at: directory)
    }

    func fallbackOverrides() -> [String: LocationOverrideData] {
        Dictionary(uniqueKeysWithValues: locations.map { location in
            (location.name, LocationOverrideData(
                hoursOverride: location.hours,
                photosUnderReview: location.photosUnderReview ?? false,
                nameOverride: location.displayName == location.name ? nil : location.displayName,
                addressOverride: location.address,
                latitudeOverride: location.latitude,
                longitudeOverride: location.longitude,
                discoveryTags: Set(location.discoveryTags.compactMap(POPOSDiscoveryTag.init(rawValue:))),
                accessNotesOverride: location.accessNotes,
                lastVerifiedAt: location.lastVerifiedAt,
                verificationSource: location.verificationSource
            ))
        })
    }
}

struct OfflineGuideLocation: Codable {
    let id, name, displayName, address, hours: String
    let latitude, longitude: Double?
    let discoveryTags: [String]
    let accessNotes: String?
    let lastVerifiedAt: Date?
    let verificationSource: POPOSVerificationSource?
    let photosUnderReview: Bool?
    let photoVersion: Int?
    let photoPaths: [String]
    @MainActor init(_ location: POPOSLocation) {
        id = location.id.uuidString; name = location.name; displayName = location.localizedName; address = location.address
        hours = LocationOverrides.effectiveHours(for: location); latitude = location.latitude; longitude = location.longitude
        let value = LocationOverrides.override(for: location.name); discoveryTags = POPOSDiscoveryEngine.tags(for: location).map(\.rawValue).sorted()
        accessNotes = value?.accessNotesOverride; lastVerifiedAt = value?.lastVerifiedAt; verificationSource = value?.verificationSource
        let photos = POPOSImageMetadataService.shared.catalog.imageSet(for: location)
        photosUnderReview = value?.photosUnderReview
        photoVersion = photos?.imageVersion; photoPaths = photos?.allStoragePaths ?? []
    }
}
