//
//  POPOSImageMetadataService.swift
//  SF POPOS
//
//  Loads image metadata (Storage paths, sizes, versions) from the Firestore `popoImages`
//  collection. Image bytes never travel through Firestore.
//
//  Follows the same shape as `LocationOverrideManager`: a singleton service that publishes
//  changes and pushes the result into a shared lookup the views read while rendering.
//

import Foundation
import FirebaseFirestore
import POPOSShared

enum POPOSImageMetadataError: LocalizedError {
    case permissionDenied
    case unavailable(String)

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "settings.offline_photos.error.permission".localized
        case .unavailable(let reason):
            return reason
        }
    }
}

@MainActor
final class POPOSImageMetadataService: ObservableObject {
    static let shared = POPOSImageMetadataService()

    /// Firestore collection holding one document per POPOS.
    static let collectionName = "popoImages"

    @Published private(set) var catalog: POPOSImageCatalog = .empty
    @Published private(set) var isRefreshing = false
    /// Localized message for the most recent failure, or `nil` after a success.
    @Published private(set) var lastErrorMessage: String?

    private let db = Firestore.firestore()
    private let catalogCache: POPOSImageCatalogCache?
    private var refreshTask: Task<Void, Never>?

    private init() {
        let store = try? OfflineImageFileStore.applicationSupport()
        self.catalogCache = store.map { POPOSImageCatalogCache(fileStore: $0) }
        loadCachedCatalog()
        observeAuthChanges()
    }

    /// Signing in or out changes what Storage and Firestore will hand back, so the catalog is
    /// refetched rather than left in whatever state the previous account produced.
    private func observeAuthChanges() {
        NotificationCenter.default.addObserver(
            forName: NSNotification.Name("AuthStateChanged"),
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                POPOSImageMetadataService.shared.refresh()
            }
        }
    }

    /// Restores the last known catalog so a cold launch without network can still resolve
    /// offline files and show cached images.
    private func loadCachedCatalog() {
        guard let cached = catalogCache?.load() else { return }
        apply(cached)
        POPOSImageLog.metadata.info(
            "Restored cached image catalog with \(cached.setsByPOPOID.count, privacy: .public) POPOS"
        )
    }

    /// Fetches metadata, coalescing concurrent callers into one request.
    func refresh() {
        guard refreshTask == nil else { return }
        refreshTask = Task { [weak self] in
            await self?.performRefresh()
            self?.refreshTask = nil
        }
    }

    /// Awaitable variant, used by the offline pack before planning a download.
    func refreshAndWait() async {
        if let refreshTask {
            await refreshTask.value
            return
        }
        let task = Task { [weak self] in
            await self?.performRefresh()
            self?.refreshTask = nil
        }
        refreshTask = task
        await task.value
    }

    private func performRefresh() async {
        isRefreshing = true
        defer { isRefreshing = false }

        do {
            let snapshot = try await db.collection(Self.collectionName).getDocuments()
            let sets = snapshot.documents.compactMap { document -> POPOSRemoteImageSet? in
                let data = document.data()
                let updatedAt = (data[POPOSRemoteImageSet.FirestoreField.updatedAt] as? Timestamp)?.dateValue()
                return POPOSRemoteImageSet(documentID: document.documentID, data: data, updatedAt: updatedAt)
            }

            let fetched = POPOSImageCatalog(sets: sets, fetchedAt: Date())
            apply(fetched)
            lastErrorMessage = nil

            do {
                try catalogCache?.save(fetched)
            } catch {
                POPOSImageLog.metadata.error("Could not cache image catalog: \(error.localizedDescription, privacy: .public)")
            }

            POPOSImageLog.metadata.info(
                """
                Loaded image metadata for \(sets.count, privacy: .public) POPOS \
                (\(fetched.offlineAssets.count, privacy: .public) files, \
                \(fetched.offlineTotalBytes, privacy: .public) bytes)
                """
            )
        } catch {
            let mapped = Self.mapError(error)
            lastErrorMessage = mapped.localizedDescription
            POPOSImageLog.metadata.error("Image metadata fetch failed: \(mapped.localizedDescription, privacy: .public)")
        }
    }

    private func apply(_ catalog: POPOSImageCatalog) {
        self.catalog = catalog
        POPOSImageCatalogStore.current = catalog
    }

    func applyLocal(_ catalog: POPOSImageCatalog) {
        apply(catalog)
        do {
            try catalogCache?.save(catalog)
        } catch {
            POPOSImageLog.metadata.error("Could not cache image catalog: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Clears the cached catalog. Used by the factory reset so no app state survives it.
    func clearCachedCatalog() {
        catalogCache?.delete()
        apply(.empty)
    }

    private static func mapError(_ error: Error) -> POPOSImageMetadataError {
        let code = FirestoreErrorCode.Code(rawValue: (error as NSError).code)
        switch code {
        case .permissionDenied:
            return .permissionDenied
        default:
            return .unavailable(error.localizedDescription)
        }
    }
}
