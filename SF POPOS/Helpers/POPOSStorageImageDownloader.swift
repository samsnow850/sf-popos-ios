//
//  POPOSStorageImageDownloader.swift
//  SF POPOS
//
//  The only place in the app that talks to Firebase Storage for POPOS photos.
//
//  Firebase's own async wrappers ignore Swift task cancellation, so both entry points are
//  wrapped by hand: cancelling the Swift task cancels the underlying `StorageDownloadTask`,
//  which is what lets the offline pack stop promptly and lets a disappearing view stop
//  paying for an image nobody is looking at any more.
//

import Foundation
// `Storage` is thread-safe but not yet annotated as Sendable by the SDK.
@preconcurrency import FirebaseStorage
import POPOSShared

/// Errors surfaced to the UI. Storage's own errors are mapped so the app can tell apart
/// "this photo is missing" from "you are not allowed to read it" from "you are offline".
enum POPOSImageDownloadError: LocalizedError, Equatable {
    case notFound(storagePath: String)
    case permissionDenied(storagePath: String)
    case offline
    case tooLarge(storagePath: String)
    case corruptedData(storagePath: String)
    case failed(storagePath: String, message: String)

    var errorDescription: String? {
        switch self {
        case .notFound:
            return "popos.image.error.missing".localized
        case .permissionDenied:
            return "popos.image.error.permission".localized
        case .offline:
            return "popos.image.error.offline".localized
        case .tooLarge:
            return "popos.image.error.too_large".localized
        case .corruptedData:
            return "popos.image.error.corrupted".localized
        case .failed(_, let message):
            return message
        }
    }

    /// Retrying only helps for transient problems; a missing object or a rules failure will
    /// keep failing, so the offline pack does not spin on them.
    var isRetryable: Bool {
        switch self {
        case .offline, .failed:
            return true
        case .notFound, .permissionDenied, .tooLarge, .corruptedData:
            return false
        }
    }
}

/// Downloads POPOS photos from Firebase Storage.
struct POPOSStorageImageDownloader: OfflineImageAssetDownloading {
    /// Hard ceiling per image so a corrupt or unexpectedly huge object cannot exhaust memory.
    static let maximumImageBytes: Int64 = 12 * 1024 * 1024

    private let storage: Storage

    init(storage: Storage = Storage.storage()) {
        self.storage = storage
    }

    // MARK: - OfflineImageAssetDownloading

    func downloadAsset(storagePath: String, to destinationURL: URL) async throws -> Int64 {
        try FileManager.default.createDirectory(
            at: destinationURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try? FileManager.default.removeItem(at: destinationURL)
        }

        let reference = storage.reference(withPath: storagePath)
        let box = DownloadTaskBox()

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                guard !box.isCancelled else {
                    continuation.resume(throwing: CancellationError())
                    return
                }
                let task = reference.write(toFile: destinationURL) { _, error in
                    if let error {
                        continuation.resume(throwing: Self.mapError(error, storagePath: storagePath))
                    } else {
                        continuation.resume()
                    }
                }
                box.store(task)
            }
        } onCancel: {
            box.cancel()
        }

        let attributes = try FileManager.default.attributesOfItem(atPath: destinationURL.path)
        let size = (attributes[.size] as? NSNumber)?.int64Value ?? 0
        guard size > 0 else {
            try? FileManager.default.removeItem(at: destinationURL)
            throw POPOSImageDownloadError.corruptedData(storagePath: storagePath)
        }
        return size
    }

    // MARK: - In-memory fetch for online display

    /// Downloads one image's bytes, for immediate display and caching.
    func data(forStoragePath storagePath: String) async throws -> Data {
        let reference = storage.reference(withPath: storagePath)
        let box = DownloadTaskBox()

        let data: Data = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Data, Error>) in
                guard !box.isCancelled else {
                    continuation.resume(throwing: CancellationError())
                    return
                }
                let task = reference.getData(maxSize: Self.maximumImageBytes) { data, error in
                    if let data {
                        continuation.resume(returning: data)
                    } else {
                        continuation.resume(
                            throwing: Self.mapError(
                                error ?? POPOSImageDownloadError.failed(storagePath: storagePath, message: "No data"),
                                storagePath: storagePath
                            )
                        )
                    }
                }
                box.store(task)
            }
        } onCancel: {
            box.cancel()
        }

        guard !data.isEmpty else {
            throw POPOSImageDownloadError.corruptedData(storagePath: storagePath)
        }
        return data
    }

    // MARK: - Error mapping

    static func mapError(_ error: Error, storagePath: String) -> Error {
        if let downloadError = error as? POPOSImageDownloadError {
            return downloadError
        }

        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain {
            switch nsError.code {
            case NSURLErrorCancelled:
                return CancellationError()
            case NSURLErrorNotConnectedToInternet,
                 NSURLErrorNetworkConnectionLost,
                 NSURLErrorTimedOut,
                 NSURLErrorDataNotAllowed:
                return POPOSImageDownloadError.offline
            default:
                break
            }
        }

        switch StorageErrorCode(rawValue: nsError.code) {
        case .objectNotFound, .bucketNotFound, .projectNotFound:
            return POPOSImageDownloadError.notFound(storagePath: storagePath)
        case .unauthorized, .unauthenticated:
            return POPOSImageDownloadError.permissionDenied(storagePath: storagePath)
        case .downloadSizeExceeded:
            return POPOSImageDownloadError.tooLarge(storagePath: storagePath)
        case .nonMatchingChecksum:
            return POPOSImageDownloadError.corruptedData(storagePath: storagePath)
        case .cancelled:
            return CancellationError()
        case .retryLimitExceeded:
            return POPOSImageDownloadError.offline
        default:
            return POPOSImageDownloadError.failed(storagePath: storagePath, message: nsError.localizedDescription)
        }
    }
}

/// Bridges Swift task cancellation to `StorageDownloadTask.cancel()`.
private final class DownloadTaskBox: @unchecked Sendable {
    private let lock = NSLock()
    private var task: StorageDownloadTask?
    private var cancelled = false

    var isCancelled: Bool {
        lock.lock(); defer { lock.unlock() }
        return cancelled
    }

    func store(_ task: StorageDownloadTask) {
        lock.lock()
        if cancelled {
            lock.unlock()
            task.cancel()
            return
        }
        self.task = task
        lock.unlock()
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let task = self.task
        self.task = nil
        lock.unlock()
        task?.cancel()
    }
}
