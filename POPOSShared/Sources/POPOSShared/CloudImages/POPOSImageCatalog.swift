//
//  POPOSImageCatalog.swift
//  POPOSShared
//
//  Image *metadata* only. Firestore stores the Storage paths, sizes, and versions;
//  the bytes themselves always live in Firebase Storage.
//

import Foundation

/// One file in Firebase Storage belonging to a POPOS.
public struct POPOSRemoteImageAsset: Codable, Hashable, Sendable {
    public let storagePath: String
    public let variantRawValue: String
    public let sizeBytes: Int64
    public let pixelWidth: Int?
    public let pixelHeight: Int?
    /// Hex MD5 written by the migration script. Used to detect changed files without
    /// bumping `imageVersion` by hand.
    public let checksum: String?

    public init(
        storagePath: String,
        variantRawValue: String,
        sizeBytes: Int64,
        pixelWidth: Int? = nil,
        pixelHeight: Int? = nil,
        checksum: String? = nil
    ) {
        self.storagePath = storagePath
        self.variantRawValue = variantRawValue
        self.sizeBytes = sizeBytes
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.checksum = checksum
    }

    public var variant: POPOSImageVariant? {
        POPOSImageVariant(rawValue: variantRawValue)
    }
}

/// Every image a single POPOS has in the cloud.
public struct POPOSRemoteImageSet: Codable, Hashable, Sendable {
    public let popoID: String
    public let locationName: String
    public let imageVersion: Int
    public let updatedAt: Date?
    public let thumbnailStoragePath: String?
    public let mainImageStoragePath: String?
    public let galleryStoragePaths: [String]
    public let assets: [POPOSRemoteImageAsset]

    public init(
        popoID: String,
        locationName: String,
        imageVersion: Int,
        updatedAt: Date? = nil,
        thumbnailStoragePath: String?,
        mainImageStoragePath: String?,
        galleryStoragePaths: [String] = [],
        assets: [POPOSRemoteImageAsset] = []
    ) {
        self.popoID = popoID
        self.locationName = locationName
        self.imageVersion = imageVersion
        self.updatedAt = updatedAt
        self.thumbnailStoragePath = thumbnailStoragePath
        self.mainImageStoragePath = mainImageStoragePath
        self.galleryStoragePaths = galleryStoragePaths
        self.assets = assets
    }

    /// Carousel order for the details page: hero first, then gallery photos.
    public var displayStoragePaths: [String] {
        var paths: [String] = []
        if let mainImageStoragePath { paths.append(mainImageStoragePath) }
        paths.append(contentsOf: galleryStoragePaths)
        return paths
    }

    /// Everything that has to be present for the offline pack to be complete.
    public var allStoragePaths: [String] {
        var paths: [String] = []
        if let thumbnailStoragePath { paths.append(thumbnailStoragePath) }
        paths.append(contentsOf: displayStoragePaths)
        return paths
    }

    public var hasImages: Bool {
        thumbnailStoragePath != nil || mainImageStoragePath != nil || !galleryStoragePaths.isEmpty
    }

    public func asset(forStoragePath path: String) -> POPOSRemoteImageAsset? {
        assets.first { $0.storagePath == path }
    }
}

/// Immutable snapshot of the `popoImages` Firestore collection.
///
/// Passed by value into the download engine so background work never reads a
/// dictionary that the main actor is mutating.
public struct POPOSImageCatalog: Equatable, Sendable {
    public private(set) var setsByPOPOID: [String: POPOSRemoteImageSet]
    public private(set) var popoIDsByLocationName: [String: String]
    /// When the catalog was fetched from Firestore. `nil` means "never fetched".
    public var fetchedAt: Date?

    public static let empty = POPOSImageCatalog(sets: [], fetchedAt: nil)

    public init(sets: [POPOSRemoteImageSet], fetchedAt: Date?) {
        var byID: [String: POPOSRemoteImageSet] = [:]
        var idsByName: [String: String] = [:]
        for set in sets {
            byID[set.popoID] = set
            idsByName[set.locationName] = set.popoID
        }
        self.setsByPOPOID = byID
        self.popoIDsByLocationName = idsByName
        self.fetchedAt = fetchedAt
    }

    public var isEmpty: Bool { setsByPOPOID.isEmpty }

    public func imageSet(forPOPOID popoID: String) -> POPOSRemoteImageSet? {
        setsByPOPOID[popoID]
    }

    /// Looks up by the Firestore-recorded name first, then by the derived identifier so a
    /// renamed POPOS still resolves as long as its slug is unchanged.
    public func imageSet(forLocationName name: String) -> POPOSRemoteImageSet? {
        if let popoID = popoIDsByLocationName[name], let set = setsByPOPOID[popoID] {
            return set
        }
        return setsByPOPOID[POPOSImageIdentity.popoID(forLocationName: name)]
    }

    public func imageSet(for location: POPOSLocation) -> POPOSRemoteImageSet? {
        imageSet(forLocationName: location.name)
    }

    /// All files in the offline pack, in a stable order so downloads and size estimates
    /// are reproducible between runs.
    public var offlineAssets: [POPOSRemoteImageAsset] {
        setsByPOPOID.keys.sorted().flatMap { popoID -> [POPOSRemoteImageAsset] in
            guard let set = setsByPOPOID[popoID] else { return [] }
            let ordering = set.allStoragePaths
            return ordering.compactMap { set.asset(forStoragePath: $0) }
        }
    }

    /// Estimated download size for a complete offline pack.
    public var offlineTotalBytes: Int64 {
        offlineAssets.reduce(0) { $0 + max(0, $1.sizeBytes) }
    }

    public func asset(forStoragePath path: String) -> POPOSRemoteImageAsset? {
        guard let components = POPOSImageIdentity.components(fromStoragePath: path) else { return nil }
        return setsByPOPOID[components.popoID]?.asset(forStoragePath: path)
    }

    /// Replaces one POPOS image set after an admin upload or delete.
    public func replacing(_ set: POPOSRemoteImageSet) -> POPOSImageCatalog {
        var sets = Array(setsByPOPOID.values)
        if let index = sets.firstIndex(where: { $0.popoID == set.popoID }) {
            sets[index] = set
        } else {
            sets.append(set)
        }
        return POPOSImageCatalog(sets: sets, fetchedAt: Date())
    }
}

/// Main-actor holder for the current catalog so SwiftUI views can read it synchronously.
///
/// Mirrors the existing `LocationOverrides` pattern: the Firestore service writes it on the
/// main queue, views read it while rendering.
@MainActor
public enum POPOSImageCatalogStore {
    public static var current: POPOSImageCatalog = .empty

    public static func imageSet(for location: POPOSLocation) -> POPOSRemoteImageSet? {
        current.imageSet(for: location)
    }

    /// True when this POPOS has cloud photos, bundled photos, or both, and an admin has
    /// not hidden its photos. Replaces bare `hasBundledImage` checks in the UI.
    public static func showsImages(for location: POPOSLocation) -> Bool {
        guard !LocationOverrides.shouldSuppressImages(for: location) else { return false }
        if let set = current.imageSet(for: location), set.hasImages { return true }
        return location.hasBundledImage
    }
}

// MARK: - Firestore decoding

public extension POPOSRemoteImageSet {
    /// Field names in the `popoImages` Firestore documents.
    enum FirestoreField {
        public static let popoID = "popoId"
        public static let locationName = "locationName"
        public static let imageVersion = "imageVersion"
        public static let updatedAt = "updatedAt"
        public static let thumbnailStoragePath = "thumbnailStoragePath"
        public static let mainImageStoragePath = "mainImageStoragePath"
        public static let galleryStoragePaths = "galleryStoragePaths"
        public static let assets = "assets"
        public static let assetStoragePath = "storagePath"
        public static let assetVariant = "variant"
        public static let assetSizeBytes = "sizeBytes"
        public static let assetWidth = "width"
        public static let assetHeight = "height"
        public static let assetChecksum = "md5"
    }

    /// Decodes a Firestore document body.
    ///
    /// Timestamps are converted to `Date` by the caller so this type stays free of any
    /// Firebase import. Unknown or malformed assets are dropped rather than failing the
    /// whole document, so one bad row cannot hide every photo in the app.
    init?(documentID: String, data: [String: Any], updatedAt: Date?) {
        let popoID = (data[FirestoreField.popoID] as? String)?.nonEmpty ?? documentID.nonEmpty
        guard let popoID else { return nil }

        let locationName = (data[FirestoreField.locationName] as? String)?.nonEmpty ?? popoID
        let imageVersion = Self.intValue(data[FirestoreField.imageVersion]) ?? 1

        let thumbnail = (data[FirestoreField.thumbnailStoragePath] as? String)?.nonEmpty
        let main = (data[FirestoreField.mainImageStoragePath] as? String)?.nonEmpty
        let gallery = (data[FirestoreField.galleryStoragePaths] as? [Any])?
            .compactMap { ($0 as? String)?.nonEmpty } ?? []

        let declaredPaths = Set(([thumbnail, main].compactMap { $0 }) + gallery)

        var assets: [POPOSRemoteImageAsset] = []
        for raw in (data[FirestoreField.assets] as? [Any]) ?? [] {
            guard let entry = raw as? [String: Any],
                  let storagePath = (entry[FirestoreField.assetStoragePath] as? String)?.nonEmpty,
                  declaredPaths.contains(storagePath),
                  let components = POPOSImageIdentity.components(fromStoragePath: storagePath),
                  components.popoID == popoID else {
                continue
            }
            let variantRawValue = (entry[FirestoreField.assetVariant] as? String)?.nonEmpty
                ?? components.variant.rawValue
            assets.append(
                POPOSRemoteImageAsset(
                    storagePath: storagePath,
                    variantRawValue: variantRawValue,
                    sizeBytes: Self.int64Value(entry[FirestoreField.assetSizeBytes]) ?? 0,
                    pixelWidth: Self.intValue(entry[FirestoreField.assetWidth]),
                    pixelHeight: Self.intValue(entry[FirestoreField.assetHeight]),
                    checksum: (entry[FirestoreField.assetChecksum] as? String)?.nonEmpty
                )
            )
        }

        // Any declared path without an `assets` row still needs to be downloadable, so
        // synthesize a zero-size entry. Size estimates just get less accurate.
        let describedPaths = Set(assets.map(\.storagePath))
        for path in declaredPaths.subtracting(describedPaths).sorted() {
            guard let components = POPOSImageIdentity.components(fromStoragePath: path),
                  components.popoID == popoID else { continue }
            assets.append(
                POPOSRemoteImageAsset(
                    storagePath: path,
                    variantRawValue: components.variant.rawValue,
                    sizeBytes: 0
                )
            )
        }

        self.init(
            popoID: popoID,
            locationName: locationName,
            imageVersion: imageVersion,
            updatedAt: updatedAt,
            thumbnailStoragePath: thumbnail,
            mainImageStoragePath: main,
            galleryStoragePaths: gallery,
            assets: assets
        )
    }

    /// Firestore document body. `updatedAt` is added by the caller so this type stays
    /// free of Firebase imports.
    func firestoreFields() -> [String: Any] {
        var data: [String: Any] = [
            FirestoreField.popoID: popoID,
            FirestoreField.locationName: locationName,
            FirestoreField.imageVersion: imageVersion,
            FirestoreField.galleryStoragePaths: galleryStoragePaths,
            FirestoreField.assets: assets.map { asset -> [String: Any] in
                var entry: [String: Any] = [
                    FirestoreField.assetStoragePath: asset.storagePath,
                    FirestoreField.assetVariant: asset.variantRawValue,
                    FirestoreField.assetSizeBytes: asset.sizeBytes
                ]
                if let pixelWidth = asset.pixelWidth {
                    entry[FirestoreField.assetWidth] = pixelWidth
                }
                if let pixelHeight = asset.pixelHeight {
                    entry[FirestoreField.assetHeight] = pixelHeight
                }
                if let checksum = asset.checksum {
                    entry[FirestoreField.assetChecksum] = checksum
                }
                return entry
            }
        ]
        if let thumbnailStoragePath {
            data[FirestoreField.thumbnailStoragePath] = thumbnailStoragePath
        }
        if let mainImageStoragePath {
            data[FirestoreField.mainImageStoragePath] = mainImageStoragePath
        }
        return data
    }

    private static func intValue(_ raw: Any?) -> Int? {
        switch raw {
        case let value as Int: return value
        case let value as Int64: return Int(value)
        case let value as Double: return Int(value)
        case let value as NSNumber: return value.intValue
        case let value as String: return Int(value)
        default: return nil
        }
    }

    private static func int64Value(_ raw: Any?) -> Int64? {
        switch raw {
        case let value as Int64: return value
        case let value as Int: return Int64(value)
        case let value as Double: return Int64(value)
        case let value as NSNumber: return value.int64Value
        case let value as String: return Int64(value)
        default: return nil
        }
    }
}

public extension String {
    var nonEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
