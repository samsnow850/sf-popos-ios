//
//  OfflineImageFileStore.swift
//  POPOSShared
//
//  Persistent home for intentionally downloaded offline photos.
//
//  Application Support is used instead of Caches because the system may purge Caches at
//  any time, which would silently break offline mode. Everything lives under one folder
//  so "Remove Download" can never touch unrelated app data.
//

import Foundation

public struct OfflineImageLocalFileInfo: Equatable, Sendable {
    public let url: URL
    public let sizeBytes: Int64

    public init(url: URL, sizeBytes: Int64) {
        self.url = url
        self.sizeBytes = sizeBytes
    }

    /// A zero-byte file is a truncated download, never a usable image.
    public var isUsable: Bool { sizeBytes > 0 }
}

public enum OfflineImageFileStoreError: LocalizedError, Equatable {
    case applicationSupportUnavailable
    case temporaryFileMissing(String)

    public var errorDescription: String? {
        switch self {
        case .applicationSupportUnavailable:
            return "The app could not open its Application Support folder."
        case .temporaryFileMissing(let name):
            return "A downloaded file went missing before it could be saved (\(name))."
        }
    }
}

public struct OfflineImageFileStore: Sendable {
    /// Folder name under Application Support.
    public static let directoryName = "POPOSOfflinePhotos"
    private static let imagesFolderName = "images"
    private static let temporaryFolderName = "incoming"
    private static let manifestFilename = "manifest.json"

    public let rootDirectory: URL
    /// `FileManager` isn't marked `Sendable`, but its file operations are thread-safe and this
    /// value is only read after init, so sharing it across concurrency domains is safe.
    nonisolated(unsafe) private let fileManager: FileManager

    public init(rootDirectory: URL, fileManager: FileManager = .default) {
        self.rootDirectory = rootDirectory
        self.fileManager = fileManager
    }

    /// The real store used by the app.
    public static func applicationSupport(fileManager: FileManager = .default) throws -> OfflineImageFileStore {
        guard let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            throw OfflineImageFileStoreError.applicationSupportUnavailable
        }
        return OfflineImageFileStore(
            rootDirectory: base.appendingPathComponent(directoryName, isDirectory: true),
            fileManager: fileManager
        )
    }

    public var imagesDirectory: URL {
        rootDirectory.appendingPathComponent(Self.imagesFolderName, isDirectory: true)
    }

    public var temporaryDirectory: URL {
        rootDirectory.appendingPathComponent(Self.temporaryFolderName, isDirectory: true)
    }

    public var manifestURL: URL {
        rootDirectory.appendingPathComponent(Self.manifestFilename, isDirectory: false)
    }

    public func manifestStore() -> OfflineImageManifestStore {
        OfflineImageManifestStore(fileURL: manifestURL, fileManager: fileManager)
    }

    // MARK: - Layout

    public func prepareDirectories() throws {
        try createDirectoryIfNeeded(rootDirectory)
        try createDirectoryIfNeeded(imagesDirectory)
        try createDirectoryIfNeeded(temporaryDirectory)
        excludeRootFromBackup()
    }

    private func createDirectoryIfNeeded(_ url: URL) throws {
        guard !fileManager.fileExists(atPath: url.path) else { return }
        try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
    }

    /// The pack is re-downloadable, so keeping it out of iCloud/iTunes backups avoids
    /// bloating the user's backup by a few hundred megabytes.
    private func excludeRootFromBackup() {
        var url = rootDirectory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }

    // MARK: - File lookup

    public func fileURL(forStoragePath storagePath: String) -> URL {
        imagesDirectory.appendingPathComponent(
            POPOSImageIdentity.offlineFilename(forStoragePath: storagePath),
            isDirectory: false
        )
    }

    public func localFileInfo(forStoragePath storagePath: String) -> OfflineImageLocalFileInfo? {
        localFileInfo(at: fileURL(forStoragePath: storagePath))
    }

    public func localFileInfo(at url: URL) -> OfflineImageLocalFileInfo? {
        guard let attributes = try? fileManager.attributesOfItem(atPath: url.path),
              (attributes[.type] as? FileAttributeType) == .typeRegular else {
            return nil
        }
        let size = (attributes[.size] as? NSNumber)?.int64Value ?? 0
        return OfflineImageLocalFileInfo(url: url, sizeBytes: size)
    }

    // MARK: - Writing

    public func temporaryFileURL(forStoragePath storagePath: String) -> URL {
        temporaryDirectory.appendingPathComponent(
            "\(POPOSImageIdentity.offlineFilename(forStoragePath: storagePath)).part",
            isDirectory: false
        )
    }

    /// Moves a fully downloaded temporary file into place.
    ///
    /// The move is the only step that makes a file visible to the rest of the app, so a
    /// crash mid-download can never leave a partial file that looks complete.
    @discardableResult
    public func installTemporaryFile(at temporaryURL: URL, forStoragePath storagePath: String) throws -> Int64 {
        guard let info = localFileInfo(at: temporaryURL) else {
            throw OfflineImageFileStoreError.temporaryFileMissing(temporaryURL.lastPathComponent)
        }
        try createDirectoryIfNeeded(imagesDirectory)
        let destination = fileURL(forStoragePath: storagePath)
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.moveItem(at: temporaryURL, to: destination)
        return info.sizeBytes
    }

    /// Atomic write for callers that already hold the bytes in memory.
    @discardableResult
    public func write(_ data: Data, forStoragePath storagePath: String) throws -> Int64 {
        try createDirectoryIfNeeded(imagesDirectory)
        try data.write(to: fileURL(forStoragePath: storagePath), options: .atomic)
        return Int64(data.count)
    }

    // MARK: - Removal

    public func removeFile(forStoragePath storagePath: String) throws {
        let url = fileURL(forStoragePath: storagePath)
        guard fileManager.fileExists(atPath: url.path) else { return }
        try fileManager.removeItem(at: url)
    }

    /// Deletes every downloaded photo, the manifest, and any partial downloads, leaving
    /// unrelated Application Support contents untouched.
    public func removeAll() throws {
        guard fileManager.fileExists(atPath: rootDirectory.path) else { return }
        try fileManager.removeItem(at: rootDirectory)
    }

    /// Clears leftover `.part` files from an interrupted run.
    public func clearTemporaryFiles() {
        guard let contents = try? fileManager.contentsOfDirectory(at: temporaryDirectory, includingPropertiesForKeys: nil) else {
            return
        }
        for url in contents {
            try? fileManager.removeItem(at: url)
        }
    }

    /// Filenames currently present in the images folder, used to find orphans.
    public func existingImageFilenames() -> Set<String> {
        guard let contents = try? fileManager.contentsOfDirectory(at: imagesDirectory, includingPropertiesForKeys: nil) else {
            return []
        }
        return Set(contents.map(\.lastPathComponent))
    }

    public func removeImageFiles(named filenames: Set<String>) {
        for filename in filenames {
            let url = imagesDirectory.appendingPathComponent(filename, isDirectory: false)
            try? fileManager.removeItem(at: url)
        }
    }

    // MARK: - Sizes

    /// Bytes currently used by downloaded offline photos.
    public func usageBytes() -> Int64 {
        guard let contents = try? fileManager.contentsOfDirectory(
            at: imagesDirectory,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]
        ) else {
            return 0
        }
        return contents.reduce(into: Int64(0)) { total, url in
            guard let values = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                  values.isRegularFile == true,
                  let size = values.fileSize else { return }
            total += Int64(size)
        }
    }

    /// Space the system reports as available for important (user-requested) downloads.
    public func availableCapacityBytes() -> Int64? {
        let probe = fileManager.fileExists(atPath: rootDirectory.path)
            ? rootDirectory
            : rootDirectory.deletingLastPathComponent()
        #if os(watchOS)
        // watchOS has no "important usage" capacity key; the Watch never runs the offline pack anyway.
        _ = probe
        return nil
        #else
        guard let values = try? probe.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
              let capacity = values.volumeAvailableCapacityForImportantUsage else {
            return nil
        }
        return Int64(capacity)
        #endif
    }
}

// MARK: - Storage sufficiency

public struct OfflineImageStorageAssessment: Equatable, Sendable {
    public let requiredBytes: Int64
    /// `nil` when the system would not report free space; treated as "allow, but warn".
    public let availableBytes: Int64?
    public let safetyMarginBytes: Int64

    public init(requiredBytes: Int64, availableBytes: Int64?, safetyMarginBytes: Int64) {
        self.requiredBytes = requiredBytes
        self.availableBytes = availableBytes
        self.safetyMarginBytes = safetyMarginBytes
    }

    public var neededIncludingMarginBytes: Int64 {
        requiredBytes + safetyMarginBytes
    }

    public var hasSufficientSpace: Bool {
        guard let availableBytes else { return true }
        return availableBytes >= neededIncludingMarginBytes
    }

    /// How much more free space the device needs before the download may start.
    public var shortfallBytes: Int64 {
        guard let availableBytes, !hasSufficientSpace else { return 0 }
        return max(0, neededIncludingMarginBytes - availableBytes)
    }
}

public enum OfflineImageStorageEvaluator {
    /// Headroom kept free so a large download cannot push the device to zero bytes.
    public static let defaultSafetyMarginBytes: Int64 = 250 * 1024 * 1024

    public static func evaluate(
        requiredBytes: Int64,
        availableBytes: Int64?,
        safetyMarginBytes: Int64 = defaultSafetyMarginBytes
    ) -> OfflineImageStorageAssessment {
        OfflineImageStorageAssessment(
            requiredBytes: max(0, requiredBytes),
            availableBytes: availableBytes,
            safetyMarginBytes: max(0, safetyMarginBytes)
        )
    }
}
