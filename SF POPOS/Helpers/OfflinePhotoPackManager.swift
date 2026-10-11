//
//  OfflinePhotoPackManager.swift
//  SF POPOS
//
//  Drives the "Offline photos" feature in Settings: what is downloaded, what is missing,
//  progress, cancellation, retries, updates, and removal.
//
//  All state published here is main-actor. The downloading itself happens in
//  `OfflineImagePackEngine`, which has no Firebase or UIKit dependency of its own.
//

import UIKit
import UserNotifications
import POPOSShared

/// What the Settings screen should currently show.
enum OfflinePhotoPackStatus: Equatable {
    /// Manifest not read yet.
    case loading
    /// Nothing downloaded.
    case notDownloaded
    /// A download is running.
    case downloading
    /// Stopping a running download.
    case cancelling
    /// Some files are on disk, but the pack is not complete.
    case incomplete
    /// Everything is downloaded and matches the cloud.
    case complete
    /// Usable offline, but the cloud has newer, extra, or retired photos.
    case updateAvailable
}

/// Something the user has to resolve before a download can start.
enum OfflinePhotoPackBlocker: Equatable {
    case noMetadata
    case noConnection
    case waitingForWiFi
    case insufficientStorage(OfflineImageStorageAssessment)

    var message: String {
        switch self {
        case .noMetadata:
            return "settings.offline_photos.error.no_metadata".localized
        case .noConnection:
            return "settings.offline_photos.error.no_connection".localized
        case .waitingForWiFi:
            return "settings.offline_photos.error.wifi_only".localized
        case .insufficientStorage(let assessment):
            let needed = OfflineImageFormatting.byteSize(assessment.neededIncludingMarginBytes)
            guard let available = assessment.availableBytes else {
                return "settings.offline_photos.error.storage_needed".localized(with: needed)
            }
            return "settings.offline_photos.error.storage".localized(
                with: needed,
                OfflineImageFormatting.byteSize(available)
            )
        }
    }
}

@MainActor
final class OfflinePhotoPackManager: ObservableObject {
    static let shared = OfflinePhotoPackManager()

    /// Persisted preference: hold large downloads until the device is on Wi-Fi.
    static let restrictToWiFiDefaultsKey = "offlinePhotosWiFiOnly"
    static let guideAreasDefaultsKey = "offlineGuideAreas"

    @Published private(set) var status: OfflinePhotoPackStatus = .loading
    @Published private(set) var progress = OfflineImagePackProgress()
    @Published private(set) var failures: [OfflineImageDownloadFailure] = []
    @Published private(set) var errorMessage: String?
    @Published private(set) var blocker: OfflinePhotoPackBlocker?

    /// Bytes the downloaded photos currently occupy on this device.
    @Published private(set) var usageBytes: Int64 = 0
    /// Bytes still to fetch to complete or update the pack.
    @Published private(set) var pendingDownloadBytes: Int64 = 0
    /// Size of a complete pack, for the pre-download estimate.
    @Published private(set) var estimatedTotalBytes: Int64 = 0
    @Published private(set) var downloadedFileCount = 0
    @Published private(set) var totalFileCount = 0
    @Published private(set) var lastCompletedAt: Date?
    @Published private(set) var isCheckingForUpdates = false
    @Published private(set) var storageAssessment: OfflineImageStorageAssessment?
    @Published var selectedGuideAreas: Set<AreaFilter> {
        didSet { UserDefaults.standard.set(selectedGuideAreas.map(\.rawValue), forKey: Self.guideAreasDefaultsKey) }
    }

    @Published var restrictToWiFi: Bool {
        didSet {
            guard restrictToWiFi != oldValue else { return }
            UserDefaults.standard.set(restrictToWiFi, forKey: Self.restrictToWiFiDefaultsKey)
        }
    }

    private let engine: OfflineImagePackEngine?
    private let metadataService: POPOSImageMetadataService
    private let networkMonitor: POPOSNetworkMonitor
    private var downloadTask: Task<Void, Never>?
    private var downloadRunID = UUID()
    private var notifiedContinuing = false
    private var isDownloadPageVisible = false
    private var backgroundTaskID: UIBackgroundTaskIdentifier = .invalid

    private init() {
        self.metadataService = .shared
        self.networkMonitor = .shared
        self.restrictToWiFi = UserDefaults.standard.object(forKey: Self.restrictToWiFiDefaultsKey) as? Bool ?? true
        self.selectedGuideAreas = Set((UserDefaults.standard.stringArray(forKey: Self.guideAreasDefaultsKey) ?? []).compactMap(AreaFilter.init(rawValue:)))

        if let store = try? OfflineImageFileStore.applicationSupport() {
            self.engine = OfflineImagePackEngine(fileStore: store, downloader: POPOSStorageImageDownloader())
        } else {
            self.engine = nil
            POPOSImageLog.offline.error("Application Support is unavailable; offline photos are disabled")
        }
    }

    // MARK: - Derived state

    var isDownloading: Bool {
        status == .downloading || status == .cancelling
    }

    /// Usable without a network connection, even if an update is available.
    var isUsableOffline: Bool {
        status == .complete || status == .updateAvailable
    }

    var hasAnyDownloadedFiles: Bool {
        downloadedFileCount > 0 || usageBytes > 0
    }

    var canStartDownload: Bool {
        guard engine != nil else { return false }
        switch status {
        case .notDownloaded, .incomplete, .updateAvailable:
            return true
        case .loading, .downloading, .cancelling, .complete:
            return false
        }
    }

    var hasFailures: Bool {
        !failures.isEmpty
    }

    // MARK: - State

    /// Recomputes everything shown in Settings from the manifest, the catalog, and disk.
    func refreshState() async {
        guard let engine else {
            status = .notDownloaded
            errorMessage = "settings.offline_photos.error.unavailable".localized
            return
        }
        guard !isDownloading else { return }

        let manifest = await loadManifestRepairingIfNeeded(engine: engine)
        let catalog = scopedCatalog

        usageBytes = await engine.usageBytes()
        lastCompletedAt = manifest.completedAt

        guard !catalog.isEmpty else {
            // Without metadata the app cannot say which files belong to the pack, so it
            // reports from the manifest alone and never plans a deletion.
            estimatedTotalBytes = 0
            pendingDownloadBytes = 0
            downloadedFileCount = manifest.downloadedEntries.count
            totalFileCount = manifest.entries.count
            storageAssessment = nil
            failures = []
            status = manifest.completedAt != nil
                ? .complete
                : (manifest.hasAnyDownloadedFiles ? .incomplete : .notDownloaded)
            return
        }

        let plan = await engine.plan(for: catalog, manifest: manifest)
        estimatedTotalBytes = catalog.offlineTotalBytes
        pendingDownloadBytes = plan.downloadBytes
        downloadedFileCount = plan.unchanged.count
        totalFileCount = plan.totalFileCount
        storageAssessment = await engine.assessStorage(forPlan: plan)
        failures = Self.failures(from: manifest, catalog: catalog)
        status = Self.status(for: plan, manifest: manifest)
    }

    private func loadManifestRepairingIfNeeded(engine: OfflineImagePackEngine) async -> OfflineImageManifest {
        do {
            return try await engine.loadManifest()
        } catch {
            // A manifest that cannot be read is worse than none: rebuilding is safer than
            // reporting a wrong size or a false "downloaded" state.
            POPOSImageLog.offline.error(
                "Rebuilding offline pack after unreadable manifest: \(error.localizedDescription, privacy: .public)"
            )
            try? await engine.resetCorruptManifest()
            return .empty
        }
    }

    private static func failures(
        from manifest: OfflineImageManifest,
        catalog: POPOSImageCatalog
    ) -> [OfflineImageDownloadFailure] {
        manifest.failedEntries
            .sorted { $0.storagePath < $1.storagePath }
            .map { entry in
                OfflineImageDownloadFailure(
                    storagePath: entry.storagePath,
                    popoID: entry.popoID,
                    locationName: catalog.imageSet(forPOPOID: entry.popoID)?.locationName ?? entry.popoID,
                    message: entry.failureReason ?? "settings.offline_photos.error.generic".localized
                )
            }
    }

    private static func status(
        for plan: OfflineImagePackPlan,
        manifest: OfflineImageManifest
    ) -> OfflinePhotoPackStatus {
        if plan.isUpToDate {
            return plan.unchanged.isEmpty ? .notDownloaded : .complete
        }
        if plan.unchanged.isEmpty {
            return .notDownloaded
        }
        // Work outstanding with files already present: an interrupted download reads as
        // incomplete, a previously finished pack reads as an available update.
        return manifest.completedAt != nil ? .updateAvailable : .incomplete
    }

    /// Refetches metadata from Firestore, then recomputes what an update would cost.
    func checkForUpdates() async {
        guard !isDownloading else { return }
        isCheckingForUpdates = true
        blocker = nil
        errorMessage = nil
        await metadataService.refreshAndWait()
        await refreshState()
        if let message = metadataService.lastErrorMessage {
            errorMessage = message
        }
        isCheckingForUpdates = false
    }

    // MARK: - Download

    func startDownload() {
        start(retryOnly: false)
    }

    func retryFailedDownloads() {
        start(retryOnly: true)
    }

    private func start(retryOnly: Bool) {
        guard let engine, !isDownloading else { return }
        errorMessage = nil

        if let blocker = evaluateBlockers() {
            self.blocker = blocker
            POPOSImageLog.offline.info("Offline download blocked: \(String(describing: blocker), privacy: .public)")
            return
        }
        self.blocker = nil
        beginDownload(engine: engine, retryOnly: retryOnly)
    }

    func downloadPageDidAppear() {
        isDownloadPageVisible = true
    }

    func downloadPageDidDisappear() {
        isDownloadPageVisible = false
        guard status == .downloading, UIApplication.shared.applicationState == .active,
              !notifiedContinuing else { return }
        notifiedContinuing = true
        let runID = downloadRunID
        Task {
            let center = UNUserNotificationCenter.current()
            let settings = await center.notificationSettings()
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional,
                  downloadRunID == runID, status == .downloading, !isDownloadPageVisible,
                  UIApplication.shared.applicationState == .active else { return }
            await postDownloadNotification(
                identifier: "offline-download-continuing",
                body: "settings.offline_notification.continuing".localized
            )
        }
    }

    /// Pause network work immediately; the existing background assertion only protects
    /// cancellation and the partial manifest while they are saved for manual resuming.
    func applicationDidEnterBackground() {
        guard status == .downloading else { return }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ["offline-download-continuing"])
        cancelDownload()
    }

    private func postDownloadNotification(identifier: String, body: String) async {
        let content = UNMutableNotificationContent()
        content.title = "settings.offline_guide.title".localized
        content.body = body
        content.sound = .default
        do {
            try await UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
            )
        } catch {
            POPOSImageLog.offline.error("Offline download notification failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    func cancelDownload() {
        guard isDownloading else { return }
        status = .cancelling
        downloadTask?.cancel()
        POPOSImageLog.offline.info("Offline photo download cancelled by user")
    }

    private func evaluateBlockers() -> OfflinePhotoPackBlocker? {
        guard !scopedCatalog.isEmpty else { return .noMetadata }
        guard networkMonitor.isConnected else { return .noConnection }
        if networkMonitor.shouldDeferLargeDownload(restrictedToWiFi: restrictToWiFi) {
            return .waitingForWiFi
        }
        if let storageAssessment, !storageAssessment.hasSufficientSpace {
            return .insufficientStorage(storageAssessment)
        }
        return nil
    }

    private func beginDownload(engine: OfflineImagePackEngine, retryOnly: Bool) {
        let catalog = scopedCatalog
        status = .downloading
        downloadRunID = UUID()
        notifiedContinuing = false
        Task {
            let center = UNUserNotificationCenter.current()
            let settings = await center.notificationSettings()
            if settings.authorizationStatus == .notDetermined {
                _ = try? await center.requestAuthorization(options: [.alert, .sound])
            }
        }
        failures = []
        progress = OfflineImagePackProgress(totalFileCount: totalFileCount)
        beginBackgroundAssertion()

        let onProgress: @Sendable (OfflineImagePackProgress) -> Void = { snapshot in
            Task { @MainActor in
                OfflinePhotoPackManager.shared.progress = snapshot
            }
        }

        downloadTask = Task { @MainActor [weak self] in
            do {
                let result: OfflineImagePackRunResult
                if retryOnly {
                    result = try await engine.retryFailures(catalog: catalog, progress: onProgress)
                } else {
                    let plan = await engine.plan(for: catalog)
                    result = try await engine.run(
                        plan: plan,
                        catalogFetchedAt: catalog.fetchedAt,
                        progress: onProgress
                    )
                }
                await self?.finishRun(result: result)
            } catch is CancellationError {
                POPOSImageLog.offline.info("Offline photo download stopped; partial pack kept for resume")
                await self?.finishRun(result: nil)
            } catch {
                self?.recordRunFailure(error)
                await self?.finishRun(result: nil)
            }
            self?.downloadTask = nil
            self?.endBackgroundAssertion()
        }
    }

    private var scopedCatalog: POPOSImageCatalog {
        let catalog = metadataService.catalog
        guard !selectedGuideAreas.isEmpty else { return catalog }
        let names = Set(LocationOverrides.publicCatalog().filter { selectedGuideAreas.contains(getAreaForLocation($0)) }.map(\.name))
        return POPOSImageCatalog(sets: catalog.setsByPOPOID.values.filter { names.contains($0.locationName) }, fetchedAt: catalog.fetchedAt)
    }

    private func finishRun(result: OfflineImagePackRunResult?) async {
        if let result {
            progress = result.progress
            if result.isComplete { try? OfflineGuideManifest.writeCurrent(areas: selectedGuideAreas) }
            if !result.failures.isEmpty {
                errorMessage = "settings.offline_photos.error.some_failed".localized(with: result.failures.count)
            }
            POPOSImageLog.offline.info(
                """
                Offline pack run finished: \(result.progress.completedFileCount, privacy: .public) ok, \
                \(result.failures.count, privacy: .public) failed, \
                complete=\(result.isComplete, privacy: .public)
                """
            )
        }
        // `refreshState` deliberately skips work mid-download, so leave the running state first.
        status = .loading
        await refreshState()
        if result?.isComplete == true {
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ["offline-download-continuing"])
            await postDownloadNotification(
                identifier: "offline-download-finished",
                body: "settings.offline_notification.finished".localized
            )
        }
    }

    private func recordRunFailure(_ error: Error) {
        if let engineError = error as? OfflineImagePackEngineError {
            switch engineError {
            case .insufficientStorage(let assessment):
                blocker = .insufficientStorage(assessment)
            case .nothingToDownload:
                break
            }
        } else {
            errorMessage = error.localizedDescription
        }
        POPOSImageLog.offline.error("Offline pack run failed: \(error.localizedDescription, privacy: .public)")
    }

    // MARK: - Removal

    /// Deletes every downloaded photo. Favorites, visited places, and settings are untouched.
    func removeDownload() async {
        guard let engine else { return }
        if isDownloading {
            cancelDownload()
            await downloadTask?.value
        }

        do {
            try await engine.removeAll()
            OfflineGuideManifest.clear()
            POPOSImageLog.offline.info("Offline photos removed")
        } catch {
            errorMessage = error.localizedDescription
            POPOSImageLog.offline.error(
                "Could not remove offline photos: \(error.localizedDescription, privacy: .public)"
            )
        }

        failures = []
        progress = OfflineImagePackProgress()
        lastCompletedAt = nil
        status = .loading
        await refreshState()
    }

    // MARK: - Background time

    /// Asks for extra runtime so a backgrounded download can flush its manifest instead of
    /// being killed mid-file.
    private func beginBackgroundAssertion() {
        guard backgroundTaskID == .invalid else { return }
        backgroundTaskID = UIApplication.shared.beginBackgroundTask(withName: "POPOSOfflinePhotos") {
            Task { @MainActor in
                OfflinePhotoPackManager.shared.cancelDownload()
            }
        }
    }

    private func endBackgroundAssertion() {
        guard backgroundTaskID != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTaskID)
        backgroundTaskID = .invalid
    }
}
