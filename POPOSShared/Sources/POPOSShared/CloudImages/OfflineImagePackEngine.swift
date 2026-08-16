//
//  OfflineImagePackEngine.swift
//  POPOSShared
//
//  Runs an offline photo download: fetches each file to a temporary location, moves it
//  into place, and keeps the manifest up to date so an interrupted run can resume.
//
//  The engine knows nothing about Firebase. The app injects a downloader, which keeps this
//  logic unit-testable and makes failure handling easy to exercise.
//

import Foundation

/// Fetches one Storage object to a local file.
///
/// Implementations must honour task cancellation and must not leave a partial file at
/// `destinationURL` on failure.
public protocol OfflineImageAssetDownloading: Sendable {
    /// - Returns: the number of bytes written.
    func downloadAsset(storagePath: String, to destinationURL: URL) async throws -> Int64
}

public struct OfflineImagePackProgress: Equatable, Sendable {
    public var completedFileCount: Int
    public var failedFileCount: Int
    public var totalFileCount: Int
    public var downloadedBytes: Int64
    public var totalBytes: Int64
    /// Name of the POPOS being fetched, for the progress label.
    public var currentLocationName: String?

    public init(
        completedFileCount: Int = 0,
        failedFileCount: Int = 0,
        totalFileCount: Int = 0,
        downloadedBytes: Int64 = 0,
        totalBytes: Int64 = 0,
        currentLocationName: String? = nil
    ) {
        self.completedFileCount = completedFileCount
        self.failedFileCount = failedFileCount
        self.totalFileCount = totalFileCount
        self.downloadedBytes = downloadedBytes
        self.totalBytes = totalBytes
        self.currentLocationName = currentLocationName
    }

    public var finishedFileCount: Int {
        completedFileCount + failedFileCount
    }

    /// Byte-based when Firestore supplied sizes, file-count-based otherwise.
    public var fractionCompleted: Double {
        if totalBytes > 0 {
            return min(1.0, max(0.0, Double(downloadedBytes) / Double(totalBytes)))
        }
        guard totalFileCount > 0 else { return 0 }
        return min(1.0, Double(finishedFileCount) / Double(totalFileCount))
    }
}

public struct OfflineImageDownloadFailure: Equatable, Sendable, Identifiable {
    public let storagePath: String
    public let popoID: String
    public let locationName: String
    public let message: String

    public var id: String { storagePath }

    public init(storagePath: String, popoID: String, locationName: String, message: String) {
        self.storagePath = storagePath
        self.popoID = popoID
        self.locationName = locationName
        self.message = message
    }
}

public struct OfflineImagePackRunResult: Sendable {
    public let manifest: OfflineImageManifest
    public let progress: OfflineImagePackProgress
    public let failures: [OfflineImageDownloadFailure]
    /// Only true when every required file is on disk.
    public let isComplete: Bool

    public init(
        manifest: OfflineImageManifest,
        progress: OfflineImagePackProgress,
        failures: [OfflineImageDownloadFailure],
        isComplete: Bool
    ) {
        self.manifest = manifest
        self.progress = progress
        self.failures = failures
        self.isComplete = isComplete
    }
}

public enum OfflineImagePackEngineError: LocalizedError {
    case insufficientStorage(OfflineImageStorageAssessment)
    case nothingToDownload

    public var errorDescription: String? {
        switch self {
        case .insufficientStorage:
            return "There is not enough free space on this device for the offline photos."
        case .nothingToDownload:
            return "The offline photos are already up to date."
        }
    }
}

public actor OfflineImagePackEngine {
    private let fileStore: OfflineImageFileStore
    private let manifestStore: OfflineImageManifestStore
    private let downloader: OfflineImageAssetDownloading
    private let maxConcurrentDownloads: Int
    private let now: @Sendable () -> Date

    /// How long to wait between manifest writes while downloading. Frequent enough that a
    /// crash loses at most a second of progress, rare enough to avoid thrashing the disk.
    private let manifestPersistInterval: TimeInterval = 1.0

    public init(
        fileStore: OfflineImageFileStore,
        downloader: OfflineImageAssetDownloading,
        maxConcurrentDownloads: Int = 3,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.fileStore = fileStore
        self.manifestStore = fileStore.manifestStore()
        self.downloader = downloader
        self.maxConcurrentDownloads = max(1, maxConcurrentDownloads)
        self.now = now
    }

    // MARK: - Inspection

    /// Loads the manifest, reporting a corrupt or unsupported file rather than hiding it.
    public func loadManifest() throws -> OfflineImageManifest {
        try manifestStore.load() ?? .empty
    }

    public func loadManifestIgnoringErrors() -> OfflineImageManifest {
        manifestStore.loadIgnoringErrors()
    }

    /// Discards an unreadable manifest so the pack can be rebuilt from scratch.
    public func resetCorruptManifest() throws {
        try manifestStore.delete()
    }

    public func plan(for catalog: POPOSImageCatalog, manifest: OfflineImageManifest? = nil) -> OfflineImagePackPlan {
        let resolved = manifest ?? loadManifestIgnoringErrors()
        return OfflineImagePackPlanner.plan(
            catalog: catalog,
            manifest: resolved,
            probe: fileStore,
            now: now()
        )
    }

    public func usageBytes() -> Int64 {
        fileStore.usageBytes()
    }

    public func availableCapacityBytes() -> Int64? {
        fileStore.availableCapacityBytes()
    }

    public func assessStorage(forPlan plan: OfflineImagePackPlan) -> OfflineImageStorageAssessment {
        OfflineImageStorageEvaluator.evaluate(
            requiredBytes: plan.downloadBytes,
            availableBytes: fileStore.availableCapacityBytes()
        )
    }

    // MARK: - Running

    /// Executes `plan`, reporting progress as files finish.
    ///
    /// Throws `CancellationError` if the caller cancels; the manifest is always flushed
    /// first so the next run resumes instead of starting over.
    public func run(
        plan: OfflineImagePackPlan,
        catalogFetchedAt: Date?,
        progress: @escaping @Sendable (OfflineImagePackProgress) -> Void
    ) async throws -> OfflineImagePackRunResult {
        let assessment = assessStorage(forPlan: plan)
        guard assessment.hasSufficientSpace else {
            throw OfflineImagePackEngineError.insufficientStorage(assessment)
        }

        try fileStore.prepareDirectories()
        fileStore.clearTemporaryFiles()

        var manifest = loadManifestIgnoringErrors()
        manifest.schemaVersion = OfflineImageManifest.currentSchemaVersion
        manifest.catalogFetchedAt = catalogFetchedAt

        // Drop what is no longer part of the image set before adding anything new, so a
        // storage-tight device frees space first.
        for storagePath in plan.obsoleteStoragePaths {
            try? fileStore.removeFile(forStoragePath: storagePath)
            manifest.remove(storagePath: storagePath)
        }
        fileStore.removeImageFiles(named: plan.orphanFilenames)

        for entry in plan.unchanged {
            manifest.upsert(entry)
        }
        for task in plan.downloads {
            manifest.upsert(pendingEntry(for: task))
        }
        manifest.completedAt = nil
        try? manifestStore.save(manifest)

        var state = RunState(
            manifest: manifest,
            progress: OfflineImagePackProgress(
                completedFileCount: plan.unchanged.count,
                failedFileCount: 0,
                totalFileCount: plan.totalFileCount,
                downloadedBytes: 0,
                totalBytes: plan.downloadBytes,
                currentLocationName: plan.downloads.first?.locationName
            ),
            failures: [],
            lastPersistedAt: now()
        )
        progress(state.progress)

        guard !plan.downloads.isEmpty else {
            state.manifest.markCompletedIfFullyDownloaded(at: now())
            try? manifestStore.save(state.manifest)
            return result(from: state)
        }

        do {
            try await withThrowingTaskGroup(of: DownloadOutcome.self) { group in
                var nextIndex = 0
                let windowSize = min(maxConcurrentDownloads, plan.downloads.count)

                while nextIndex < windowSize {
                    let task = plan.downloads[nextIndex]
                    group.addTask { [downloader, fileStore] in
                        await Self.perform(task: task, downloader: downloader, fileStore: fileStore)
                    }
                    nextIndex += 1
                }

                while let outcome = try await group.next() {
                    try Task.checkCancellation()
                    apply(outcome: outcome, to: &state)
                    progress(state.progress)
                    persistIfDue(&state)

                    if nextIndex < plan.downloads.count {
                        let task = plan.downloads[nextIndex]
                        nextIndex += 1
                        state.progress.currentLocationName = task.locationName
                        group.addTask { [downloader, fileStore] in
                            await Self.perform(task: task, downloader: downloader, fileStore: fileStore)
                        }
                    }
                }
            }
        } catch is CancellationError {
            state.manifest.completedAt = nil
            try? manifestStore.save(state.manifest)
            fileStore.clearTemporaryFiles()
            throw CancellationError()
        }

        state.progress.currentLocationName = nil
        state.manifest.markCompletedIfFullyDownloaded(at: now())
        try? manifestStore.save(state.manifest)
        fileStore.clearTemporaryFiles()
        progress(state.progress)

        return result(from: state)
    }

    /// Re-runs only the entries that previously failed.
    public func retryFailures(
        catalog: POPOSImageCatalog,
        progress: @escaping @Sendable (OfflineImagePackProgress) -> Void
    ) async throws -> OfflineImagePackRunResult {
        let manifest = loadManifestIgnoringErrors()
        let fullPlan = plan(for: catalog, manifest: manifest)
        let failedPaths = Set(manifest.failedEntries.map(\.storagePath))
        let retryTasks = fullPlan.downloads.filter { failedPaths.contains($0.storagePath) || $0.reason == .previousFailure }

        guard !retryTasks.isEmpty else {
            throw OfflineImagePackEngineError.nothingToDownload
        }

        let retryPlan = OfflineImagePackPlan(
            downloads: retryTasks,
            unchanged: fullPlan.unchanged,
            obsoleteStoragePaths: [],
            orphanFilenames: [],
            catalogTotalBytes: fullPlan.catalogTotalBytes
        )
        return try await run(plan: retryPlan, catalogFetchedAt: manifest.catalogFetchedAt, progress: progress)
    }

    /// Deletes every downloaded photo and the manifest.
    public func removeAll() throws {
        try fileStore.removeAll()
    }

    // MARK: - Internals

    private struct RunState {
        var manifest: OfflineImageManifest
        var progress: OfflineImagePackProgress
        var failures: [OfflineImageDownloadFailure]
        var lastPersistedAt: Date
    }

    private struct DownloadOutcome: Sendable {
        let task: OfflineImageDownloadTask
        let writtenBytes: Int64?
        let errorMessage: String?
    }

    private static func perform(
        task: OfflineImageDownloadTask,
        downloader: OfflineImageAssetDownloading,
        fileStore: OfflineImageFileStore
    ) async -> DownloadOutcome {
        let temporaryURL = fileStore.temporaryFileURL(forStoragePath: task.storagePath)
        do {
            _ = try await downloader.downloadAsset(storagePath: task.storagePath, to: temporaryURL)
            let written = try fileStore.installTemporaryFile(at: temporaryURL, forStoragePath: task.storagePath)
            return DownloadOutcome(task: task, writtenBytes: written, errorMessage: nil)
        } catch {
            try? FileManager.default.removeItem(at: temporaryURL)
            if error is CancellationError {
                return DownloadOutcome(task: task, writtenBytes: nil, errorMessage: nil)
            }
            return DownloadOutcome(task: task, writtenBytes: nil, errorMessage: error.localizedDescription)
        }
    }

    private func apply(outcome: DownloadOutcome, to state: inout RunState) {
        let task = outcome.task
        let timestamp = now()

        if let written = outcome.writtenBytes {
            state.manifest.upsert(
                OfflineImageManifestEntry(
                    storagePath: task.storagePath,
                    localFilename: task.localFilename,
                    popoID: task.popoID,
                    variantRawValue: task.variantRawValue,
                    imageVersion: task.imageVersion,
                    expectedSizeBytes: task.expectedSizeBytes,
                    downloadedSizeBytes: written,
                    status: .downloaded,
                    updatedAt: timestamp,
                    checksum: task.checksum,
                    failureReason: nil
                )
            )
            state.progress.completedFileCount += 1
            state.progress.downloadedBytes += max(0, task.expectedSizeBytes > 0 ? task.expectedSizeBytes : written)
            return
        }

        let message = outcome.errorMessage ?? "Cancelled"
        state.manifest.upsert(
            OfflineImageManifestEntry(
                storagePath: task.storagePath,
                localFilename: task.localFilename,
                popoID: task.popoID,
                variantRawValue: task.variantRawValue,
                imageVersion: task.imageVersion,
                expectedSizeBytes: task.expectedSizeBytes,
                downloadedSizeBytes: nil,
                status: .failed,
                updatedAt: timestamp,
                checksum: task.checksum,
                failureReason: message
            )
        )
        state.progress.failedFileCount += 1
        state.failures.append(
            OfflineImageDownloadFailure(
                storagePath: task.storagePath,
                popoID: task.popoID,
                locationName: task.locationName,
                message: message
            )
        )
    }

    private func persistIfDue(_ state: inout RunState) {
        let timestamp = now()
        guard timestamp.timeIntervalSince(state.lastPersistedAt) >= manifestPersistInterval else { return }
        try? manifestStore.save(state.manifest)
        state.lastPersistedAt = timestamp
    }

    private func pendingEntry(for task: OfflineImageDownloadTask) -> OfflineImageManifestEntry {
        OfflineImageManifestEntry(
            storagePath: task.storagePath,
            localFilename: task.localFilename,
            popoID: task.popoID,
            variantRawValue: task.variantRawValue,
            imageVersion: task.imageVersion,
            expectedSizeBytes: task.expectedSizeBytes,
            downloadedSizeBytes: nil,
            status: .pending,
            updatedAt: now(),
            checksum: task.checksum,
            failureReason: nil
        )
    }

    private func result(from state: RunState) -> OfflineImagePackRunResult {
        OfflineImagePackRunResult(
            manifest: state.manifest,
            progress: state.progress,
            failures: state.failures,
            isComplete: state.manifest.completedAt != nil
        )
    }
}
