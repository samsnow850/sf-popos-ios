import XCTest
@testable import POPOSShared

// MARK: - Helpers

/// Downloader that writes fixed bytes, and can be told to fail or stall for specific paths.
private final class FakeAssetDownloader: OfflineImageAssetDownloading, @unchecked Sendable {
    private let lock = NSLock()
    private var _requestedPaths: [String] = []

    var bytesByStoragePath: [String: Int] = [:]
    var defaultByteCount = 16
    var failingPaths: Set<String> = []
    var stallingPaths: Set<String> = []
    /// Emits fewer bytes than Firestore claims, to simulate a truncated transfer.
    var shortWritePaths: Set<String> = []

    var requestedPaths: [String] {
        lock.lock(); defer { lock.unlock() }
        return _requestedPaths
    }

    func downloadAsset(storagePath: String, to destinationURL: URL) async throws -> Int64 {
        lock.lock()
        _requestedPaths.append(storagePath)
        lock.unlock()

        if failingPaths.contains(storagePath) {
            throw NSError(domain: "FakeDownloader", code: 404, userInfo: [NSLocalizedDescriptionKey: "Object not found"])
        }

        if stallingPaths.contains(storagePath) {
            while !Task.isCancelled {
                try await Task.sleep(nanoseconds: 5_000_000)
            }
            throw CancellationError()
        }

        var count = bytesByStoragePath[storagePath] ?? defaultByteCount
        if shortWritePaths.contains(storagePath) {
            count = max(1, count - 1)
        }

        try FileManager.default.createDirectory(
            at: destinationURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = Data(repeating: 0xAB, count: count)
        try data.write(to: destinationURL, options: .atomic)
        return Int64(count)
    }
}

private func makeCatalog(
    popoID: String = "test-popos",
    locationName: String = "Test POPOS",
    imageVersion: Int = 1,
    galleryCount: Int = 2,
    sizeBytes: Int64 = 16,
    checksum: String? = "aaa",
    fetchedAt: Date? = Date(timeIntervalSince1970: 1_000)
) -> POPOSImageCatalog {
    let thumbnail = POPOSImageIdentity.storagePath(popoID: popoID, variant: .thumbnail)
    let main = POPOSImageIdentity.storagePath(popoID: popoID, variant: .main)
    let gallery = (1...max(1, galleryCount)).map {
        POPOSImageIdentity.storagePath(popoID: popoID, variant: .gallery($0))
    }
    let galleryPaths = galleryCount > 0 ? gallery : []

    let assets = ([thumbnail, main] + galleryPaths).map { path in
        POPOSRemoteImageAsset(
            storagePath: path,
            variantRawValue: POPOSImageIdentity.components(fromStoragePath: path)?.variant.rawValue ?? "main",
            sizeBytes: sizeBytes,
            checksum: checksum
        )
    }

    let set = POPOSRemoteImageSet(
        popoID: popoID,
        locationName: locationName,
        imageVersion: imageVersion,
        updatedAt: nil,
        thumbnailStoragePath: thumbnail,
        mainImageStoragePath: main,
        galleryStoragePaths: galleryPaths,
        assets: assets
    )
    return POPOSImageCatalog(sets: [set], fetchedAt: fetchedAt)
}

// MARK: - Tests

final class OfflineImagePackTests: XCTestCase {
    private var root: URL!
    private var store: OfflineImageFileStore!

    override func setUpWithError() throws {
        try super.setUpWithError()
        root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("POPOSOfflineTests-\(UUID().uuidString)", isDirectory: true)
        store = OfflineImageFileStore(rootDirectory: root)
        try store.prepareDirectories()
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
        try super.tearDownWithError()
    }

    private func makeEngine(downloader: FakeAssetDownloader, concurrency: Int = 2) -> OfflineImagePackEngine {
        OfflineImagePackEngine(fileStore: store, downloader: downloader, maxConcurrentDownloads: concurrency)
    }

    @discardableResult
    private func runFullDownload(
        catalog: POPOSImageCatalog,
        downloader: FakeAssetDownloader,
        engine: OfflineImagePackEngine
    ) async throws -> OfflineImagePackRunResult {
        let plan = await engine.plan(for: catalog)
        return try await engine.run(plan: plan, catalogFetchedAt: catalog.fetchedAt) { _ in }
    }

    // MARK: Manifest reading and writing

    func testManifestRoundTripsThroughDisk() throws {
        let manifestStore = store.manifestStore()
        let entry = OfflineImageManifestEntry(
            storagePath: "popos/test-popos/main.webp",
            localFilename: "popos_test-popos_main-abc.webp",
            popoID: "test-popos",
            variantRawValue: "main",
            imageVersion: 2,
            expectedSizeBytes: 1234,
            downloadedSizeBytes: 1234,
            status: .downloaded,
            updatedAt: Date(timeIntervalSince1970: 5_000),
            checksum: "deadbeef"
        )
        var manifest = OfflineImageManifest.empty
        manifest.upsert(entry)
        manifest.markCompletedIfFullyDownloaded(at: Date(timeIntervalSince1970: 6_000))

        try manifestStore.save(manifest)
        let loaded = try manifestStore.load()

        XCTAssertEqual(loaded?.entries.count, 1)
        XCTAssertEqual(loaded?.entry(forStoragePath: entry.storagePath), entry)
        XCTAssertEqual(loaded?.completedAt, Date(timeIntervalSince1970: 6_000))
        XCTAssertEqual(loaded?.schemaVersion, OfflineImageManifest.currentSchemaVersion)
    }

    func testMissingManifestLoadsAsNil() throws {
        XCTAssertNil(try store.manifestStore().load())
        XCTAssertEqual(store.manifestStore().loadIgnoringErrors(), .empty)
    }

    func testCorruptManifestThrowsAndDoesNotCrash() throws {
        try Data("this is not json".utf8).write(to: store.manifestURL)
        let manifestStore = store.manifestStore()

        XCTAssertThrowsError(try manifestStore.load()) { error in
            XCTAssertEqual(error as? OfflineImageManifestError, .unreadableFile(reason: "invalid JSON"))
        }
        XCTAssertEqual(manifestStore.loadIgnoringErrors(), .empty)
    }

    func testManifestFromNewerSchemaIsRejected() throws {
        let future = OfflineImageManifest(schemaVersion: 99, entries: [:])
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(future).write(to: store.manifestURL)

        XCTAssertThrowsError(try store.manifestStore().load()) { error in
            XCTAssertEqual(
                error as? OfflineImageManifestError,
                .unsupportedSchemaVersion(found: 99, supported: OfflineImageManifest.currentSchemaVersion)
            )
        }
    }

    func testPackIsNotCompleteWhileAnyEntryIsUnfinished() {
        var manifest = OfflineImageManifest.empty
        manifest.upsert(makeEntry(path: "popos/a/main.webp", status: .downloaded))
        manifest.upsert(makeEntry(path: "popos/a/thumbnail.webp", status: .failed))
        manifest.markCompletedIfFullyDownloaded(at: Date())
        XCTAssertNil(manifest.completedAt)

        manifest.upsert(makeEntry(path: "popos/a/thumbnail.webp", status: .downloaded))
        manifest.markCompletedIfFullyDownloaded(at: Date())
        XCTAssertNotNil(manifest.completedAt)
    }

    func testEmptyManifestIsNeverConsideredComplete() {
        var manifest = OfflineImageManifest.empty
        manifest.markCompletedIfFullyDownloaded(at: Date())
        XCTAssertNil(manifest.completedAt)
    }

    private func makeEntry(path: String, status: OfflineImageDownloadStatus) -> OfflineImageManifestEntry {
        OfflineImageManifestEntry(
            storagePath: path,
            localFilename: POPOSImageIdentity.offlineFilename(forStoragePath: path),
            popoID: "a",
            variantRawValue: "main",
            imageVersion: 1,
            expectedSizeBytes: 10,
            status: status,
            updatedAt: Date()
        )
    }

    // MARK: Planning and version comparison

    func testFirstRunPlansEveryFile() async {
        let catalog = makeCatalog(galleryCount: 2)
        let engine = makeEngine(downloader: FakeAssetDownloader())
        let plan = await engine.plan(for: catalog)

        XCTAssertEqual(plan.downloads.count, 4) // thumbnail + main + 2 gallery
        XCTAssertTrue(plan.unchanged.isEmpty)
        XCTAssertEqual(plan.downloadBytes, 4 * 16)
        XCTAssertTrue(plan.downloads.allSatisfy { $0.reason == .newFile })
        XCTAssertFalse(plan.isUpToDate)
    }

    func testSecondPlanAfterCompleteDownloadHasNothingToDo() async throws {
        let catalog = makeCatalog()
        let downloader = FakeAssetDownloader()
        let engine = makeEngine(downloader: downloader)

        let result = try await runFullDownload(catalog: catalog, downloader: downloader, engine: engine)
        XCTAssertTrue(result.isComplete)

        let plan = await engine.plan(for: catalog)
        XCTAssertTrue(plan.isUpToDate)
        XCTAssertEqual(plan.downloadBytes, 0)
        XCTAssertEqual(plan.unchanged.count, 4)
    }

    func testChangedChecksumRedownloadsOnlyTheChangedFile() async throws {
        let catalog = makeCatalog(checksum: "v1")
        let downloader = FakeAssetDownloader()
        let engine = makeEngine(downloader: downloader)
        try await runFullDownload(catalog: catalog, downloader: downloader, engine: engine)

        // Same version, one file's checksum moved on.
        let changedPath = POPOSImageIdentity.storagePath(popoID: "test-popos", variant: .main)
        let updated = mutateCatalog(catalog) { asset in
            asset.storagePath == changedPath
                ? POPOSRemoteImageAsset(
                    storagePath: asset.storagePath,
                    variantRawValue: asset.variantRawValue,
                    sizeBytes: asset.sizeBytes,
                    checksum: "v2"
                )
                : asset
        }

        let plan = await engine.plan(for: updated)
        XCTAssertEqual(plan.downloads.map(\.storagePath), [changedPath])
        XCTAssertEqual(plan.downloads.first?.reason, .checksumChanged)
        XCTAssertEqual(plan.unchanged.count, 3)
    }

    func testVersionBumpWithIdenticalChecksumsDoesNotRedownload() async throws {
        let catalog = makeCatalog(imageVersion: 1, checksum: "same")
        let downloader = FakeAssetDownloader()
        let engine = makeEngine(downloader: downloader)
        try await runFullDownload(catalog: catalog, downloader: downloader, engine: engine)

        let bumped = makeCatalog(imageVersion: 2, checksum: "same")
        let plan = await engine.plan(for: bumped)
        XCTAssertTrue(plan.isUpToDate, "An imageVersion bump alone should not cost the user a redownload")
    }

    func testVersionBumpWithoutChecksumsRedownloads() async throws {
        let catalog = makeCatalog(imageVersion: 1, checksum: nil)
        let downloader = FakeAssetDownloader()
        let engine = makeEngine(downloader: downloader)
        try await runFullDownload(catalog: catalog, downloader: downloader, engine: engine)

        let bumped = makeCatalog(imageVersion: 2, checksum: nil)
        let plan = await engine.plan(for: bumped)
        XCTAssertEqual(plan.downloads.count, 4)
        XCTAssertTrue(plan.downloads.allSatisfy { $0.reason == .versionChanged })
    }

    func testRemovedImagesBecomeObsoleteAndAreDeleted() async throws {
        let catalog = makeCatalog(galleryCount: 2)
        let downloader = FakeAssetDownloader()
        let engine = makeEngine(downloader: downloader)
        try await runFullDownload(catalog: catalog, downloader: downloader, engine: engine)

        let removedPath = POPOSImageIdentity.storagePath(popoID: "test-popos", variant: .gallery(2))
        XCTAssertNotNil(store.localFileInfo(forStoragePath: removedPath))

        let smaller = makeCatalog(galleryCount: 1)
        let plan = await engine.plan(for: smaller)
        XCTAssertEqual(plan.obsoleteStoragePaths, [removedPath])

        let result = try await engine.run(plan: plan, catalogFetchedAt: smaller.fetchedAt) { _ in }
        XCTAssertTrue(result.isComplete)
        XCTAssertNil(store.localFileInfo(forStoragePath: removedPath))
        XCTAssertNil(result.manifest.entry(forStoragePath: removedPath))
    }

    func testSizeMismatchOnDiskTriggersRedownload() async throws {
        let catalog = makeCatalog()
        let downloader = FakeAssetDownloader()
        let engine = makeEngine(downloader: downloader)
        try await runFullDownload(catalog: catalog, downloader: downloader, engine: engine)

        let tamperedPath = POPOSImageIdentity.storagePath(popoID: "test-popos", variant: .thumbnail)
        try Data(repeating: 0x01, count: 3).write(to: store.fileURL(forStoragePath: tamperedPath))

        let plan = await engine.plan(for: catalog)
        XCTAssertEqual(plan.downloads.map(\.storagePath), [tamperedPath])
        XCTAssertEqual(plan.downloads.first?.reason, .sizeMismatch)
    }

    func testDeletedFileIsDetectedEvenWhenManifestSaysDownloaded() async throws {
        let catalog = makeCatalog()
        let downloader = FakeAssetDownloader()
        let engine = makeEngine(downloader: downloader)
        try await runFullDownload(catalog: catalog, downloader: downloader, engine: engine)

        let missingPath = POPOSImageIdentity.storagePath(popoID: "test-popos", variant: .main)
        try store.removeFile(forStoragePath: missingPath)

        let plan = await engine.plan(for: catalog)
        XCTAssertEqual(plan.downloads.map(\.storagePath), [missingPath])
        XCTAssertEqual(plan.downloads.first?.reason, .missingFile)
    }

    func testOrphanFilesAreScheduledForRemoval() async throws {
        let catalog = makeCatalog()
        let orphan = store.imagesDirectory.appendingPathComponent("left-over-file.webp")
        try Data(repeating: 0x02, count: 4).write(to: orphan)

        let engine = makeEngine(downloader: FakeAssetDownloader())
        let plan = await engine.plan(for: catalog)
        XCTAssertEqual(plan.orphanFilenames, ["left-over-file.webp"])

        _ = try await engine.run(plan: plan, catalogFetchedAt: catalog.fetchedAt) { _ in }
        XCTAssertFalse(FileManager.default.fileExists(atPath: orphan.path))
    }

    // MARK: Interrupted download recovery

    func testInterruptedRunResumesWithoutRedownloadingFinishedFiles() async throws {
        let catalog = makeCatalog(galleryCount: 3) // 5 files
        let failing = FakeAssetDownloader()
        let stalledPath = POPOSImageIdentity.storagePath(popoID: "test-popos", variant: .gallery(3))
        failing.failingPaths = [stalledPath]

        let firstEngine = makeEngine(downloader: failing, concurrency: 1)
        let firstPlan = await firstEngine.plan(for: catalog)
        let firstResult = try await firstEngine.run(plan: firstPlan, catalogFetchedAt: catalog.fetchedAt) { _ in }

        XCTAssertFalse(firstResult.isComplete)
        XCTAssertEqual(firstResult.failures.map(\.storagePath), [stalledPath])
        XCTAssertEqual(firstResult.progress.completedFileCount, 4)

        // A fresh engine, as after an app relaunch, only fetches what is still missing.
        let recovering = FakeAssetDownloader()
        let secondEngine = makeEngine(downloader: recovering, concurrency: 1)
        let secondPlan = await secondEngine.plan(for: catalog)

        XCTAssertEqual(secondPlan.downloads.map(\.storagePath), [stalledPath])
        XCTAssertEqual(secondPlan.downloads.first?.reason, .previousFailure)
        XCTAssertEqual(secondPlan.unchanged.count, 4)

        let secondResult = try await secondEngine.run(plan: secondPlan, catalogFetchedAt: catalog.fetchedAt) { _ in }
        XCTAssertTrue(secondResult.isComplete)
        XCTAssertEqual(recovering.requestedPaths, [stalledPath])
    }

    func testFileDownloadedBeforeAManifestWriteIsAdoptedNotRefetched() async throws {
        // Simulates termination between "file moved into place" and "manifest saved".
        let catalog = makeCatalog(galleryCount: 0)
        let adoptedPath = POPOSImageIdentity.storagePath(popoID: "test-popos", variant: .main)
        try store.write(Data(repeating: 0xAB, count: 16), forStoragePath: adoptedPath)

        let downloader = FakeAssetDownloader()
        let engine = makeEngine(downloader: downloader)
        let plan = await engine.plan(for: catalog)

        XCTAssertEqual(plan.unchanged.map(\.storagePath), [adoptedPath])
        XCTAssertFalse(plan.downloads.contains { $0.storagePath == adoptedPath })

        _ = try await engine.run(plan: plan, catalogFetchedAt: catalog.fetchedAt) { _ in }
        XCTAssertFalse(downloader.requestedPaths.contains(adoptedPath))
    }

    func testRetryFailuresOnlyRefetchesFailedFiles() async throws {
        let catalog = makeCatalog(galleryCount: 1) // 3 files
        let failing = FakeAssetDownloader()
        let badPath = POPOSImageIdentity.storagePath(popoID: "test-popos", variant: .gallery(1))
        failing.failingPaths = [badPath]

        let engine = makeEngine(downloader: failing, concurrency: 1)
        let plan = await engine.plan(for: catalog)
        let failedRun = try await engine.run(plan: plan, catalogFetchedAt: catalog.fetchedAt) { _ in }
        XCTAssertEqual(failedRun.failures.count, 1)
        XCTAssertEqual(failedRun.manifest.failedEntries.map(\.storagePath), [badPath])

        failing.failingPaths = []
        let retried = try await engine.retryFailures(catalog: catalog) { _ in }
        XCTAssertTrue(retried.isComplete)
        XCTAssertEqual(failing.requestedPaths.filter { $0 == badPath }.count, 2)
    }

    func testRetryWithNothingFailedReportsNothingToDownload() async throws {
        let catalog = makeCatalog()
        let downloader = FakeAssetDownloader()
        let engine = makeEngine(downloader: downloader)
        try await runFullDownload(catalog: catalog, downloader: downloader, engine: engine)

        do {
            _ = try await engine.retryFailures(catalog: catalog) { _ in }
            XCTFail("Expected nothingToDownload")
        } catch let error as OfflineImagePackEngineError {
            guard case .nothingToDownload = error else {
                return XCTFail("Unexpected engine error: \(error)")
            }
        }
    }

    func testCancellationLeavesPartialPackAndNoTemporaryFiles() async throws {
        let catalog = makeCatalog(galleryCount: 4)
        let downloader = FakeAssetDownloader()
        downloader.stallingPaths = Set(
            (1...4).map { POPOSImageIdentity.storagePath(popoID: "test-popos", variant: .gallery($0)) }
        )

        let engine = makeEngine(downloader: downloader, concurrency: 1)
        let plan = await engine.plan(for: catalog)

        let task = Task {
            try await engine.run(plan: plan, catalogFetchedAt: catalog.fetchedAt) { _ in }
        }
        try await Task.sleep(nanoseconds: 150_000_000)
        task.cancel()

        do {
            _ = try await task.value
            XCTFail("Expected cancellation")
        } catch is CancellationError {
            // expected
        }

        let manifest = await engine.loadManifestIgnoringErrors()
        XCTAssertNil(manifest.completedAt, "A cancelled pack must never look complete")
        XCTAssertTrue(store.existingImageFilenames().count < plan.totalFileCount)

        let temporaries = (try? FileManager.default.contentsOfDirectory(
            at: store.temporaryDirectory,
            includingPropertiesForKeys: nil
        )) ?? []
        XCTAssertTrue(temporaries.isEmpty, "Partial downloads must not be left behind")
    }

    func testFailedDownloadLeavesNoFileOnDisk() async throws {
        let catalog = makeCatalog(galleryCount: 0)
        let downloader = FakeAssetDownloader()
        let mainPath = POPOSImageIdentity.storagePath(popoID: "test-popos", variant: .main)
        downloader.failingPaths = [mainPath]

        let engine = makeEngine(downloader: downloader, concurrency: 1)
        let plan = await engine.plan(for: catalog)
        let result = try await engine.run(plan: plan, catalogFetchedAt: catalog.fetchedAt) { _ in }

        XCTAssertFalse(result.isComplete)
        XCTAssertNil(store.localFileInfo(forStoragePath: mainPath))
        XCTAssertEqual(result.manifest.entry(forStoragePath: mainPath)?.status, .failed)
        XCTAssertEqual(result.manifest.entry(forStoragePath: mainPath)?.failureReason, "Object not found")
    }

    func testTruncatedDownloadIsCaughtOnTheNextPlan() async throws {
        let catalog = makeCatalog(galleryCount: 0)
        let downloader = FakeAssetDownloader()
        let mainPath = POPOSImageIdentity.storagePath(popoID: "test-popos", variant: .main)
        downloader.shortWritePaths = [mainPath]

        let engine = makeEngine(downloader: downloader, concurrency: 1)
        try await runFullDownload(catalog: catalog, downloader: downloader, engine: engine)

        let plan = await engine.plan(for: catalog)
        XCTAssertEqual(plan.downloads.map(\.storagePath), [mainPath])
        XCTAssertEqual(plan.downloads.first?.reason, .sizeMismatch)
    }

    // MARK: Progress reporting

    func testProgressCountsFilesAndBytes() async throws {
        let catalog = makeCatalog(galleryCount: 2, sizeBytes: 100)
        let downloader = FakeAssetDownloader()
        downloader.defaultByteCount = 100
        let engine = makeEngine(downloader: downloader, concurrency: 1)
        let plan = await engine.plan(for: catalog)

        let collector = ProgressCollector()
        let result = try await engine.run(plan: plan, catalogFetchedAt: catalog.fetchedAt) { progress in
            collector.append(progress)
        }

        XCTAssertEqual(result.progress.completedFileCount, 4)
        XCTAssertEqual(result.progress.totalFileCount, 4)
        XCTAssertEqual(result.progress.downloadedBytes, 400)
        XCTAssertEqual(result.progress.fractionCompleted, 1.0, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(collector.snapshots.count, 4)
        XCTAssertNil(result.progress.currentLocationName)
    }

    func testProgressFallsBackToFileCountsWhenSizesAreUnknown() {
        let progress = OfflineImagePackProgress(
            completedFileCount: 1,
            failedFileCount: 1,
            totalFileCount: 4,
            downloadedBytes: 0,
            totalBytes: 0
        )
        XCTAssertEqual(progress.fractionCompleted, 0.5, accuracy: 0.001)
    }

    // MARK: Insufficient storage

    func testRunRefusesToStartWhenStorageIsInsufficient() async throws {
        // 1 TB per file: larger than any plausible test machine's free space.
        let catalog = makeCatalog(sizeBytes: 1024 * 1024 * 1024 * 1024)
        let engine = makeEngine(downloader: FakeAssetDownloader())
        let plan = await engine.plan(for: catalog)

        do {
            _ = try await engine.run(plan: plan, catalogFetchedAt: catalog.fetchedAt) { _ in }
            XCTFail("Expected insufficientStorage")
        } catch let error as OfflineImagePackEngineError {
            guard case .insufficientStorage(let assessment) = error else {
                return XCTFail("Unexpected engine error: \(error)")
            }
            XCTAssertFalse(assessment.hasSufficientSpace)
            XCTAssertGreaterThan(assessment.shortfallBytes, 0)
        }
        XCTAssertTrue(store.existingImageFilenames().isEmpty, "Nothing should be downloaded when space is short")
    }

    // MARK: Usage and removal

    func testUsageBytesSumsDownloadedFiles() async throws {
        XCTAssertEqual(store.usageBytes(), 0)

        let catalog = makeCatalog(galleryCount: 2, sizeBytes: 25)
        let downloader = FakeAssetDownloader()
        downloader.defaultByteCount = 25
        let engine = makeEngine(downloader: downloader)
        try await runFullDownload(catalog: catalog, downloader: downloader, engine: engine)

        XCTAssertEqual(store.usageBytes(), 100)
        let manifest = await engine.loadManifestIgnoringErrors()
        XCTAssertEqual(manifest.recordedBytes, 100)
    }

    func testUsageBytesIgnoresTheManifestAndTemporaryFiles() async throws {
        let catalog = makeCatalog(galleryCount: 0, sizeBytes: 32)
        let downloader = FakeAssetDownloader()
        downloader.defaultByteCount = 32
        let engine = makeEngine(downloader: downloader)
        try await runFullDownload(catalog: catalog, downloader: downloader, engine: engine)

        try Data(repeating: 0, count: 999).write(
            to: store.temporaryDirectory.appendingPathComponent("stray.part")
        )
        XCTAssertEqual(store.usageBytes(), 64) // thumbnail + main only
    }

    func testRemoveAllDeletesPhotosAndManifestButNotSiblingData() async throws {
        let unrelated = root.deletingLastPathComponent()
            .appendingPathComponent("unrelated-\(UUID().uuidString).txt")
        try Data("keep me".utf8).write(to: unrelated)
        defer { try? FileManager.default.removeItem(at: unrelated) }

        let catalog = makeCatalog()
        let downloader = FakeAssetDownloader()
        let engine = makeEngine(downloader: downloader)
        try await runFullDownload(catalog: catalog, downloader: downloader, engine: engine)
        XCTAssertGreaterThan(store.usageBytes(), 0)

        try await engine.removeAll()

        XCTAssertEqual(store.usageBytes(), 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.manifestURL.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: unrelated.path))

        // A later run must rebuild cleanly from nothing.
        try store.prepareDirectories()
        let planAfterRemoval = await engine.plan(for: catalog)
        XCTAssertEqual(planAfterRemoval.downloads.count, 4)
    }

    func testRemoveAllOnAnEmptyStoreIsHarmless() async throws {
        let engine = makeEngine(downloader: FakeAssetDownloader())
        try await engine.removeAll()
        try await engine.removeAll()
    }

    // MARK: Catalog decoding

    func testCatalogDecodesFirestoreDocument() {
        let data: [String: Any] = [
            "popoId": "100-first",
            "locationName": "100 First",
            "imageVersion": 3,
            "thumbnailStoragePath": "popos/100-first/thumbnail.webp",
            "mainImageStoragePath": "popos/100-first/main.webp",
            "galleryStoragePaths": ["popos/100-first/gallery/1.webp", "popos/100-first/gallery/2.webp"],
            "assets": [
                ["storagePath": "popos/100-first/thumbnail.webp", "variant": "thumbnail", "sizeBytes": 20_000, "md5": "aaa"],
                ["storagePath": "popos/100-first/main.webp", "variant": "main", "sizeBytes": 180_000, "md5": "bbb"],
                ["storagePath": "popos/100-first/gallery/1.webp", "variant": "gallery/1", "sizeBytes": 170_000],
                ["storagePath": "popos/100-first/gallery/2.webp", "variant": "gallery/2", "sizeBytes": 160_000]
            ]
        ]

        let set = POPOSRemoteImageSet(documentID: "100-first", data: data, updatedAt: nil)
        XCTAssertNotNil(set)
        XCTAssertEqual(set?.imageVersion, 3)
        XCTAssertEqual(set?.assets.count, 4)
        XCTAssertEqual(set?.displayStoragePaths.first, "popos/100-first/main.webp")
        XCTAssertEqual(set?.allStoragePaths.count, 4)
        XCTAssertEqual(set?.asset(forStoragePath: "popos/100-first/main.webp")?.checksum, "bbb")

        let catalog = POPOSImageCatalog(sets: [set].compactMap { $0 }, fetchedAt: nil)
        XCTAssertEqual(catalog.offlineTotalBytes, 530_000)
        XCTAssertEqual(catalog.imageSet(forLocationName: "100 First")?.popoID, "100-first")
        XCTAssertEqual(catalog.offlineAssets.first?.variantRawValue, "thumbnail")
    }

    func testCatalogDropsMalformedAssetsButKeepsTheDocument() {
        let data: [String: Any] = [
            "locationName": "Sky Terrace",
            "mainImageStoragePath": "popos/sky-terrace/main.webp",
            "assets": [
                ["storagePath": "popos/sky-terrace/main.webp", "sizeBytes": 1_000],
                ["storagePath": "popos/other-popos/main.webp", "sizeBytes": 500], // wrong POPOS
                ["storagePath": "profilePictures/abc", "sizeBytes": 500],         // outside the tree
                ["sizeBytes": 500]                                               // no path
            ]
        ]

        let set = POPOSRemoteImageSet(documentID: "sky-terrace", data: data, updatedAt: nil)
        XCTAssertEqual(set?.assets.count, 1)
        XCTAssertEqual(set?.imageVersion, 1, "imageVersion defaults to 1 when absent")
        XCTAssertEqual(set?.assets.first?.sizeBytes, 1_000)
    }

    func testCatalogSynthesizesAssetsForPathsWithoutMetadata() {
        let data: [String: Any] = [
            "locationName": "Empire Park",
            "thumbnailStoragePath": "popos/empire-park/thumbnail.webp",
            "mainImageStoragePath": "popos/empire-park/main.webp"
        ]
        let set = POPOSRemoteImageSet(documentID: "empire-park", data: data, updatedAt: nil)
        XCTAssertEqual(set?.assets.count, 2)
        XCTAssertEqual(set?.assets.allSatisfy { $0.sizeBytes == 0 }, true)
        XCTAssertEqual(set?.hasImages, true)
    }

    func testCatalogDocumentWithNoImagesReportsNoImages() {
        let set = POPOSRemoteImageSet(documentID: "no-photos", data: ["locationName": "No Photos"], updatedAt: nil)
        XCTAssertEqual(set?.hasImages, false)
        XCTAssertTrue(set?.allStoragePaths.isEmpty == true)
    }

    // MARK: Utilities

    private func mutateCatalog(
        _ catalog: POPOSImageCatalog,
        transform: (POPOSRemoteImageAsset) -> POPOSRemoteImageAsset
    ) -> POPOSImageCatalog {
        let sets = catalog.setsByPOPOID.values.map { set in
            POPOSRemoteImageSet(
                popoID: set.popoID,
                locationName: set.locationName,
                imageVersion: set.imageVersion,
                updatedAt: set.updatedAt,
                thumbnailStoragePath: set.thumbnailStoragePath,
                mainImageStoragePath: set.mainImageStoragePath,
                galleryStoragePaths: set.galleryStoragePaths,
                assets: set.assets.map(transform)
            )
        }
        return POPOSImageCatalog(sets: sets, fetchedAt: catalog.fetchedAt)
    }
}

/// Thread-safe collector for progress callbacks, which arrive off the test's thread.
private final class ProgressCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [OfflineImagePackProgress] = []

    func append(_ progress: OfflineImagePackProgress) {
        lock.lock(); defer { lock.unlock() }
        storage.append(progress)
    }

    var snapshots: [OfflineImagePackProgress] {
        lock.lock(); defer { lock.unlock() }
        return storage
    }
}
