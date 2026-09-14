//
//  OfflineImageManifest.swift
//  POPOSShared
//
//  Record of what the offline photo pack contains on this device. The manifest is the
//  only source of truth for resuming an interrupted download and for deciding whether
//  the pack is complete.
//

import Foundation

public enum OfflineImageDownloadStatus: String, Codable, Sendable {
    /// Recorded but not yet on disk.
    case pending
    /// On disk and validated against the expected size.
    case downloaded
    /// Attempted and failed; the reason is kept for the retry UI.
    case failed
}

public struct OfflineImageManifestEntry: Codable, Hashable, Sendable {
    public var storagePath: String
    public var localFilename: String
    public var popoID: String
    public var variantRawValue: String
    public var imageVersion: Int
    public var expectedSizeBytes: Int64
    public var downloadedSizeBytes: Int64?
    public var status: OfflineImageDownloadStatus
    public var updatedAt: Date
    public var checksum: String?
    public var failureReason: String?

    public init(
        storagePath: String,
        localFilename: String,
        popoID: String,
        variantRawValue: String,
        imageVersion: Int,
        expectedSizeBytes: Int64,
        downloadedSizeBytes: Int64? = nil,
        status: OfflineImageDownloadStatus,
        updatedAt: Date,
        checksum: String? = nil,
        failureReason: String? = nil
    ) {
        self.storagePath = storagePath
        self.localFilename = localFilename
        self.popoID = popoID
        self.variantRawValue = variantRawValue
        self.imageVersion = imageVersion
        self.expectedSizeBytes = expectedSizeBytes
        self.downloadedSizeBytes = downloadedSizeBytes
        self.status = status
        self.updatedAt = updatedAt
        self.checksum = checksum
        self.failureReason = failureReason
    }

    public var variant: POPOSImageVariant? {
        POPOSImageVariant(rawValue: variantRawValue)
    }
}

public struct OfflineImageManifest: Codable, Equatable, Sendable {
    /// Bumped when the on-disk manifest format changes. An unknown (newer) version is
    /// treated as unreadable rather than silently misinterpreted.
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    /// Keyed by Storage path.
    public var entries: [String: OfflineImageManifestEntry]
    /// Last time any entry changed.
    public var updatedAt: Date?
    /// Set only when every required file downloaded successfully.
    public var completedAt: Date?
    /// `fetchedAt` of the catalog the pack was last reconciled against.
    public var catalogFetchedAt: Date?

    public static let empty = OfflineImageManifest(
        schemaVersion: currentSchemaVersion,
        entries: [:],
        updatedAt: nil,
        completedAt: nil,
        catalogFetchedAt: nil
    )

    public init(
        schemaVersion: Int = OfflineImageManifest.currentSchemaVersion,
        entries: [String: OfflineImageManifestEntry],
        updatedAt: Date? = nil,
        completedAt: Date? = nil,
        catalogFetchedAt: Date? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.entries = entries
        self.updatedAt = updatedAt
        self.completedAt = completedAt
        self.catalogFetchedAt = catalogFetchedAt
    }

    public var downloadedEntries: [OfflineImageManifestEntry] {
        entries.values.filter { $0.status == .downloaded }
    }

    public var failedEntries: [OfflineImageManifestEntry] {
        entries.values.filter { $0.status == .failed }
    }

    public var hasAnyDownloadedFiles: Bool {
        entries.values.contains { $0.status == .downloaded }
    }

    /// Bytes the pack is expected to occupy according to the manifest. The authoritative
    /// number comes from `OfflineImageFileStore.usageBytes()`; this is the cheap estimate.
    public var recordedBytes: Int64 {
        downloadedEntries.reduce(0) { $0 + ($1.downloadedSizeBytes ?? $1.expectedSizeBytes) }
    }

    public func entry(forStoragePath path: String) -> OfflineImageManifestEntry? {
        entries[path]
    }

    public mutating func upsert(_ entry: OfflineImageManifestEntry) {
        entries[entry.storagePath] = entry
        updatedAt = entry.updatedAt
    }

    public mutating func remove(storagePath: String) {
        entries.removeValue(forKey: storagePath)
    }

    /// A pack only counts as downloaded when nothing is pending or failed.
    public mutating func markCompletedIfFullyDownloaded(at date: Date) {
        let allDownloaded = !entries.isEmpty && entries.values.allSatisfy { $0.status == .downloaded }
        completedAt = allDownloaded ? date : nil
    }
}

public enum OfflineImageManifestError: LocalizedError, Equatable {
    case unreadableFile(reason: String)
    case unsupportedSchemaVersion(found: Int, supported: Int)

    public var errorDescription: String? {
        switch self {
        case .unreadableFile(let reason):
            return "The offline photo manifest could not be read (\(reason))."
        case .unsupportedSchemaVersion(let found, let supported):
            return "The offline photo manifest uses format \(found); this app supports \(supported)."
        }
    }
}

/// Reads and writes the manifest atomically.
///
/// A missing file is a normal "nothing downloaded yet" state. A corrupt or
/// newer-than-supported file is reported so the caller can rebuild the pack instead of
/// showing wrong information.
public struct OfflineImageManifestStore: Sendable {
    private let fileURL: URL
    /// `FileManager` isn't marked `Sendable`, but its file operations are thread-safe and this
    /// value is only read after init, so sharing it across concurrency domains is safe.
    nonisolated(unsafe) private let fileManager: FileManager

    public init(fileURL: URL, fileManager: FileManager = .default) {
        self.fileURL = fileURL
        self.fileManager = fileManager
    }

    public var manifestURL: URL { fileURL }

    public var exists: Bool {
        fileManager.fileExists(atPath: fileURL.path)
    }

    /// - Returns: `nil` when no manifest has been written yet.
    public func load() throws -> OfflineImageManifest? {
        guard exists else { return nil }

        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            throw OfflineImageManifestError.unreadableFile(reason: error.localizedDescription)
        }

        let manifest: OfflineImageManifest
        do {
            manifest = try Self.decoder.decode(OfflineImageManifest.self, from: data)
        } catch {
            throw OfflineImageManifestError.unreadableFile(reason: "invalid JSON")
        }

        guard manifest.schemaVersion <= OfflineImageManifest.currentSchemaVersion else {
            throw OfflineImageManifestError.unsupportedSchemaVersion(
                found: manifest.schemaVersion,
                supported: OfflineImageManifest.currentSchemaVersion
            )
        }
        return manifest
    }

    /// Returns `.empty` instead of throwing, for callers that only need best-effort state.
    public func loadIgnoringErrors() -> OfflineImageManifest {
        (try? load()) ?? .empty
    }

    public func save(_ manifest: OfflineImageManifest) throws {
        let directory = fileURL.deletingLastPathComponent()
        if !fileManager.fileExists(atPath: directory.path) {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        let data = try Self.encoder.encode(manifest)
        try data.write(to: fileURL, options: .atomic)
    }

    public func delete() throws {
        guard exists else { return }
        try fileManager.removeItem(at: fileURL)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
