//
//  OfflineImagePackPlanner.swift
//  POPOSShared
//
//  Compares the Firestore image catalog against the local manifest and the files actually
//  on disk, and works out the smallest set of downloads and deletions needed.
//

import Foundation

/// Why a file needs downloading. Surfaced in logs and used by the update UI to explain
/// what "Check for Updates" found.
public enum OfflineImageDownloadReason: String, Sendable {
    /// Never recorded before.
    case newFile
    /// Recorded as downloaded but the file is gone or empty.
    case missingFile
    /// On disk but a different size than Firestore says it should be.
    case sizeMismatch
    /// `imageVersion` moved on.
    case versionChanged
    /// Same version, different checksum.
    case checksumChanged
    /// A previous attempt failed.
    case previousFailure
}

public struct OfflineImageDownloadTask: Equatable, Sendable {
    public let storagePath: String
    public let popoID: String
    public let locationName: String
    public let variantRawValue: String
    public let imageVersion: Int
    public let expectedSizeBytes: Int64
    public let checksum: String?
    public let reason: OfflineImageDownloadReason

    public init(
        storagePath: String,
        popoID: String,
        locationName: String,
        variantRawValue: String,
        imageVersion: Int,
        expectedSizeBytes: Int64,
        checksum: String?,
        reason: OfflineImageDownloadReason
    ) {
        self.storagePath = storagePath
        self.popoID = popoID
        self.locationName = locationName
        self.variantRawValue = variantRawValue
        self.imageVersion = imageVersion
        self.expectedSizeBytes = expectedSizeBytes
        self.checksum = checksum
        self.reason = reason
    }

    public var localFilename: String {
        POPOSImageIdentity.offlineFilename(forStoragePath: storagePath)
    }
}

public struct OfflineImagePackPlan: Equatable, Sendable {
    /// Files to fetch, in catalog order.
    public let downloads: [OfflineImageDownloadTask]
    /// Files already valid on disk, with manifest metadata refreshed to match the catalog.
    public let unchanged: [OfflineImageManifestEntry]
    /// Manifest entries for images that are no longer part of the current image set.
    public let obsoleteStoragePaths: [String]
    /// Files in the offline folder that belong to no known Storage path.
    public let orphanFilenames: Set<String>
    /// Total bytes the current image set occupies in the cloud.
    public let catalogTotalBytes: Int64

    public init(
        downloads: [OfflineImageDownloadTask],
        unchanged: [OfflineImageManifestEntry],
        obsoleteStoragePaths: [String],
        orphanFilenames: Set<String>,
        catalogTotalBytes: Int64
    ) {
        self.downloads = downloads
        self.unchanged = unchanged
        self.obsoleteStoragePaths = obsoleteStoragePaths
        self.orphanFilenames = orphanFilenames
        self.catalogTotalBytes = catalogTotalBytes
    }

    public static let empty = OfflineImagePackPlan(
        downloads: [],
        unchanged: [],
        obsoleteStoragePaths: [],
        orphanFilenames: [],
        catalogTotalBytes: 0
    )

    /// Bytes still to transfer. This is the number shown before a download starts.
    public var downloadBytes: Int64 {
        downloads.reduce(0) { $0 + max(0, $1.expectedSizeBytes) }
    }

    public var totalFileCount: Int {
        downloads.count + unchanged.count
    }

    public var isUpToDate: Bool {
        downloads.isEmpty && obsoleteStoragePaths.isEmpty && orphanFilenames.isEmpty
    }

    /// True when there is something downloaded already and only part of the set is missing.
    public var isPartial: Bool {
        !unchanged.isEmpty && !downloads.isEmpty
    }

    public var hasAnythingToDownload: Bool {
        !downloads.isEmpty
    }
}

/// Filesystem queries the planner needs. Split out so tests can supply a fake.
public protocol OfflineImageFileProbing: Sendable {
    func localFileInfo(forStoragePath storagePath: String) -> OfflineImageLocalFileInfo?
    func existingImageFilenames() -> Set<String>
}

extension OfflineImageFileStore: OfflineImageFileProbing {}

public enum OfflineImagePackPlanner {
    public static func plan(
        catalog: POPOSImageCatalog,
        manifest: OfflineImageManifest,
        probe: OfflineImageFileProbing,
        now: Date = Date()
    ) -> OfflineImagePackPlan {
        // An empty catalog means metadata has not loaded, not that every photo was retired.
        // Planning against it would delete a perfectly good offline pack.
        guard !catalog.isEmpty else { return .empty }

        var downloads: [OfflineImageDownloadTask] = []
        var unchanged: [OfflineImageManifestEntry] = []
        var expectedFilenames: Set<String> = []
        var catalogPaths: Set<String> = []

        for asset in catalog.offlineAssets {
            guard let components = POPOSImageIdentity.components(fromStoragePath: asset.storagePath),
                  let set = catalog.imageSet(forPOPOID: components.popoID) else {
                continue
            }

            catalogPaths.insert(asset.storagePath)
            let localFilename = POPOSImageIdentity.offlineFilename(forStoragePath: asset.storagePath)
            expectedFilenames.insert(localFilename)

            let entry = manifest.entry(forStoragePath: asset.storagePath)
            let fileInfo = probe.localFileInfo(forStoragePath: asset.storagePath)

            if let reason = downloadReason(asset: asset, imageVersion: set.imageVersion, entry: entry, fileInfo: fileInfo) {
                downloads.append(
                    OfflineImageDownloadTask(
                        storagePath: asset.storagePath,
                        popoID: components.popoID,
                        locationName: set.locationName,
                        variantRawValue: asset.variantRawValue,
                        imageVersion: set.imageVersion,
                        expectedSizeBytes: asset.sizeBytes,
                        checksum: asset.checksum,
                        reason: reason
                    )
                )
            } else {
                unchanged.append(
                    OfflineImageManifestEntry(
                        storagePath: asset.storagePath,
                        localFilename: localFilename,
                        popoID: components.popoID,
                        variantRawValue: asset.variantRawValue,
                        imageVersion: set.imageVersion,
                        expectedSizeBytes: asset.sizeBytes,
                        downloadedSizeBytes: fileInfo?.sizeBytes,
                        status: .downloaded,
                        updatedAt: entry?.updatedAt ?? now,
                        checksum: asset.checksum ?? entry?.checksum,
                        failureReason: nil
                    )
                )
            }
        }

        let obsoletePaths = manifest.entries.keys.filter { !catalogPaths.contains($0) }.sorted()
        let orphanFilenames = probe.existingImageFilenames().subtracting(expectedFilenames)

        return OfflineImagePackPlan(
            downloads: downloads,
            unchanged: unchanged,
            obsoleteStoragePaths: obsoletePaths,
            orphanFilenames: orphanFilenames,
            catalogTotalBytes: catalog.offlineTotalBytes
        )
    }

    /// - Returns: `nil` when the local copy is already correct.
    private static func downloadReason(
        asset: POPOSRemoteImageAsset,
        imageVersion: Int,
        entry: OfflineImageManifestEntry?,
        fileInfo: OfflineImageLocalFileInfo?
    ) -> OfflineImageDownloadReason? {
        guard let fileInfo, fileInfo.isUsable else {
            guard let entry else { return .newFile }
            // Distinguishing a past failure from a vanished file lets the UI offer "Retry
            // failed photos" instead of a generic update.
            return entry.status == .failed ? .previousFailure : .missingFile
        }

        // A zero expected size means Firestore had no size metadata, so size can't be checked.
        if asset.sizeBytes > 0, fileInfo.sizeBytes != asset.sizeBytes {
            return .sizeMismatch
        }

        guard let entry else {
            // Downloaded during a run that was interrupted before the manifest was written.
            // Size already matched, so adopt the file rather than fetching it again.
            return nil
        }

        if entry.status != .downloaded {
            return .previousFailure
        }

        // Checksums are more precise than versions: an `imageVersion` bump that did not
        // actually change this file should not cost the user a download.
        if let remoteChecksum = asset.checksum, let localChecksum = entry.checksum {
            return remoteChecksum == localChecksum ? nil : .checksumChanged
        }

        if entry.imageVersion != imageVersion {
            return .versionChanged
        }

        return nil
    }
}
