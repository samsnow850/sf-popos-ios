//
//  POPOSImageLoader.swift
//  SF POPOS
//
//  Loads a POPOS photo from the best available source and hands back a decoded, correctly
//  downsampled `UIImage`.
//
//  Lookup order is offline pack → temporary disk cache → Firebase Storage → bundled photo.
//  Identical requests share one download, and a download stops as soon as the last view
//  waiting for it goes away.
//

import UIKit
import ImageIO
import POPOSShared

/// Where an image is about to be shown, which decides both the Storage variant to fetch and
/// how far the image is downsampled while decoding.
enum POPOSImageRole: Hashable, Sendable {
    /// Full-width cards in Home, Favorites, and Search.
    case card
    /// Small thumbnails in the map carousel.
    case mapThumbnail
    /// The details page carousel.
    case detail

    /// Longest edge, in pixels, kept after decoding. Sized for a 3x display at the point
    /// sizes these views actually use, so scrolling never holds full-resolution bitmaps.
    var maxPixelDimension: CGFloat {
        switch self {
        case .card: return 1_200
        case .mapThumbnail: return 480
        case .detail: return 2_000
        }
    }

    /// Cards and map thumbnails read the small `thumbnail` file; only the details carousel
    /// pulls display-resolution images.
    var prefersThumbnailVariant: Bool {
        self != .detail
    }
}

struct POPOSImageRequest: Hashable, Sendable {
    /// Firebase Storage path, when cloud metadata exists for this image.
    let storagePath: String?
    /// Legacy bundled `imageName`, used only as a fallback while bundled photos still ship.
    let bundledImageName: String?
    let role: POPOSImageRole
    /// From `popoImages.imageVersion`. Included in cache keys so a replaced file at the
    /// same Storage path is not served from an older bitmap.
    let imageVersion: Int

    init(storagePath: String?, bundledImageName: String?, role: POPOSImageRole, imageVersion: Int = 0) {
        self.storagePath = storagePath
        self.bundledImageName = bundledImageName
        self.role = role
        self.imageVersion = imageVersion
    }

    var isEmpty: Bool {
        (storagePath?.isEmpty ?? true) && (bundledImageName?.isEmpty ?? true)
    }

    /// Distinct per source, decode size, and catalog version.
    var cacheKey: String {
        let source = storagePath ?? bundledImageName ?? "none"
        return "\(source)#\(Int(role.maxPixelDimension))#v\(imageVersion)"
    }
}

// MARK: - Memory cache

/// Decoded images, readable synchronously so a scrolled-back-to card renders without a flash.
final class POPOSImageMemoryCache: @unchecked Sendable {
    static let shared = POPOSImageMemoryCache()

    private let cache = NSCache<NSString, UIImage>()

    private init() {
        // Roughly 120 MB of decoded bitmaps; NSCache evicts under memory pressure as well.
        cache.totalCostLimit = 120 * 1024 * 1024
    }

    func image(forKey key: String) -> UIImage? {
        cache.object(forKey: key as NSString)
    }

    func insert(_ image: UIImage, forKey key: String) {
        guard let cgImage = image.cgImage else {
            cache.setObject(image, forKey: key as NSString)
            return
        }
        let cost = cgImage.bytesPerRow * cgImage.height
        cache.setObject(image, forKey: key as NSString, cost: cost)
    }

    func remove(forKey key: String) {
        cache.removeObject(forKey: key as NSString)
    }

    func removeAll() {
        cache.removeAllObjects()
    }
}

// MARK: - Loader

actor POPOSImageLoader {
    static let shared = POPOSImageLoader()

    /// Ceiling for the purgeable image cache in Caches.
    static let diskCacheByteLimit: Int64 = 200 * 1024 * 1024

    private let downloader: POPOSStorageImageDownloader
    private let offlineStore: OfflineImageFileStore?
    private let diskCacheDirectory: URL?
    private let fileManager: FileManager

    private var imageTasks: [String: Task<UIImage, Error>] = [:]
    private var imageWaiters: [String: Int] = [:]
    private var byteTasks: [String: Task<Data, Error>] = [:]
    private var byteWaiters: [String: Int] = [:]
    private var lastDiskTrimAt: Date?

    init(
        downloader: POPOSStorageImageDownloader = POPOSStorageImageDownloader(),
        fileManager: FileManager = .default
    ) {
        self.downloader = downloader
        self.fileManager = fileManager
        self.offlineStore = try? OfflineImageFileStore.applicationSupport(fileManager: fileManager)
        self.diskCacheDirectory = fileManager
            .urls(for: .cachesDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("POPOSImageCache", isDirectory: true)
    }

    /// Fast path used by views before they start an async load.
    nonisolated func cachedImage(for request: POPOSImageRequest) -> UIImage? {
        POPOSImageMemoryCache.shared.image(forKey: request.cacheKey)
    }

    /// Loads `request`, sharing work with any identical in-flight request.
    func image(for request: POPOSImageRequest) async throws -> UIImage {
        if let cached = POPOSImageMemoryCache.shared.image(forKey: request.cacheKey) {
            return cached
        }
        guard !request.isEmpty else {
            throw POPOSImageLoaderError.noSourceAvailable
        }

        let key = request.cacheKey
        let task: Task<UIImage, Error>
        if let existing = imageTasks[key] {
            task = existing
        } else {
            task = Task { try await self.produceImage(for: request) }
            imageTasks[key] = task
        }
        imageWaiters[key, default: 0] += 1

        do {
            let image = try await withTaskCancellationHandler {
                try await task.value
            } onCancel: {
                Task { await self.consumerDidCancelImage(key: key) }
            }
            releaseImageWaiter(key: key)
            return image
        } catch {
            releaseImageWaiter(key: key)
            throw error
        }
    }

    // MARK: - Production

    private func produceImage(for request: POPOSImageRequest) async throws -> UIImage {
        defer { imageTasks[request.cacheKey] = nil }

        let sources = POPOSImageResolver.candidates(
            storagePath: request.storagePath,
            offlineFile: { [offlineStore] path in
                guard let info = offlineStore?.localFileInfo(forStoragePath: path), info.isUsable else { return nil }
                return info.url
            },
            cachedFile: { [weak self, version = request.imageVersion] path in
                self?.diskCacheURLIfPresent(forStoragePath: path, imageVersion: version)
            },
            bundledFile: { [bundledImageName = request.bundledImageName] in
                guard let bundledImageName else { return nil }
                return POPOSBundledImageLocator.fileURL(forImageName: bundledImageName)
            }
        )

        guard !sources.isEmpty else {
            throw POPOSImageLoaderError.noSourceAvailable
        }

        var lastError: Error = POPOSImageLoaderError.noSourceAvailable
        for source in sources {
            try Task.checkCancellation()
            do {
                let image = try await load(source: source, request: request)
                POPOSImageMemoryCache.shared.insert(image, forKey: request.cacheKey)
                return image
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                lastError = error
                POPOSImageLog.loading.debug(
                    """
                    Falling back past \(Self.describe(source), privacy: .public): \
                    \(error.localizedDescription, privacy: .public)
                    """
                )
            }
        }

        throw lastError
    }

    private func load(source: POPOSImageSource, request: POPOSImageRequest) async throws -> UIImage {
        switch source {
        case .offlineFile(let url), .bundledFile(let url):
            return try decodeFile(at: url, maxPixelDimension: request.role.maxPixelDimension)

        case .cachedFile(let url):
            do {
                return try decodeFile(at: url, maxPixelDimension: request.role.maxPixelDimension)
            } catch {
                // A cached file that will not decode is corrupt; drop it so the next attempt
                // refetches from Storage instead of failing forever.
                try? fileManager.removeItem(at: url)
                throw error
            }

        case .remote(let storagePath):
            let data = try await bytes(forStoragePath: storagePath, imageVersion: request.imageVersion)
            guard let image = Self.decode(data: data, maxPixelDimension: request.role.maxPixelDimension) else {
                throw POPOSImageDownloadError.corruptedData(storagePath: storagePath)
            }
            return image
        }
    }

    private func decodeFile(at url: URL, maxPixelDimension: CGFloat) throws -> UIImage {
        guard let image = Self.decode(fileURL: url, maxPixelDimension: maxPixelDimension) else {
            throw POPOSImageLoaderError.decodeFailed(url.lastPathComponent)
        }
        return image
    }

    // MARK: - Byte fetching

    /// One network download per Storage path + catalog version, no matter how many views ask at once.
    private func bytes(forStoragePath storagePath: String, imageVersion: Int) async throws -> Data {
        let taskKey = "\(storagePath)#v\(imageVersion)"
        let task: Task<Data, Error>
        if let existing = byteTasks[taskKey] {
            task = existing
        } else {
            task = Task { [downloader] in
                let data = try await downloader.data(forStoragePath: storagePath)
                self.storeInDiskCache(data: data, storagePath: storagePath, imageVersion: imageVersion)
                return data
            }
            byteTasks[taskKey] = task
        }
        byteWaiters[taskKey, default: 0] += 1

        do {
            let data = try await withTaskCancellationHandler {
                try await task.value
            } onCancel: {
                Task { await self.consumerDidCancelBytes(storagePath: taskKey) }
            }
            releaseByteWaiter(storagePath: taskKey)
            byteTasks[taskKey] = nil
            return data
        } catch {
            releaseByteWaiter(storagePath: taskKey)
            byteTasks[taskKey] = nil
            throw error
        }
    }

    // MARK: - Waiter bookkeeping

    private func consumerDidCancelImage(key: String) {
        // Only stop the work when this was the last view interested in it.
        guard (imageWaiters[key] ?? 0) <= 1 else { return }
        imageTasks[key]?.cancel()
    }

    private func releaseImageWaiter(key: String) {
        let remaining = (imageWaiters[key] ?? 1) - 1
        if remaining <= 0 {
            imageWaiters[key] = nil
        } else {
            imageWaiters[key] = remaining
        }
    }

    private func consumerDidCancelBytes(storagePath: String) {
        guard (byteWaiters[storagePath] ?? 0) <= 1 else { return }
        byteTasks[storagePath]?.cancel()
    }

    private func releaseByteWaiter(storagePath: String) {
        let remaining = (byteWaiters[storagePath] ?? 1) - 1
        if remaining <= 0 {
            byteWaiters[storagePath] = nil
        } else {
            byteWaiters[storagePath] = remaining
        }
    }

    // MARK: - Disk cache

    /// `nonisolated` because it only reads immutable state: the source-resolution closures run
    /// synchronously outside the actor.
    private nonisolated func diskCacheURL(forStoragePath storagePath: String, imageVersion: Int) -> URL? {
        diskCacheDirectory?.appendingPathComponent(
            "v\(imageVersion)-\(POPOSImageIdentity.offlineFilename(forStoragePath: storagePath))",
            isDirectory: false
        )
    }

    private nonisolated func diskCacheURLIfPresent(forStoragePath storagePath: String, imageVersion: Int) -> URL? {
        guard let url = diskCacheURL(forStoragePath: storagePath, imageVersion: imageVersion),
              let values = try? url.resourceValues(forKeys: [.fileSizeKey]),
              (values.fileSize ?? 0) > 0 else {
            return nil
        }
        return url
    }

    private func storeInDiskCache(data: Data, storagePath: String, imageVersion: Int) {
        guard let directory = diskCacheDirectory,
              let url = diskCacheURL(forStoragePath: storagePath, imageVersion: imageVersion) else { return }
        do {
            if !fileManager.fileExists(atPath: directory.path) {
                try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            }
            try data.write(to: url, options: .atomic)
        } catch {
            POPOSImageLog.loading.debug("Could not cache image: \(error.localizedDescription, privacy: .public)")
        }
        trimDiskCacheIfNeeded()
    }

    /// Evicts the least recently modified files once the cache passes its limit.
    private func trimDiskCacheIfNeeded(force: Bool = false) {
        guard let directory = diskCacheDirectory else { return }
        if !force, let lastDiskTrimAt, Date().timeIntervalSince(lastDiskTrimAt) < 60 { return }
        lastDiskTrimAt = Date()

        guard let urls = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey]
        ) else { return }

        var entries: [(url: URL, size: Int64, modified: Date)] = []
        var total: Int64 = 0
        for url in urls {
            guard let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]),
                  let size = values.fileSize else { continue }
            let modified = values.contentModificationDate ?? .distantPast
            entries.append((url, Int64(size), modified))
            total += Int64(size)
        }

        guard total > Self.diskCacheByteLimit else { return }

        for entry in entries.sorted(by: { $0.modified < $1.modified }) {
            guard total > Self.diskCacheByteLimit / 2 else { break }
            try? fileManager.removeItem(at: entry.url)
            total -= entry.size
        }
        POPOSImageLog.loading.info("Trimmed image cache to \(total, privacy: .public) bytes")
    }

    /// Clears the temporary cache without touching the offline pack.
    func clearTemporaryCache() {
        POPOSImageMemoryCache.shared.removeAll()
        guard let directory = diskCacheDirectory else { return }
        try? fileManager.removeItem(at: directory)
    }

    /// Drops in-memory and on-disk copies of one Storage object so a replaced photo is not
    /// served from an older cache entry on this device.
    func evictCachedImage(storagePath: String, imageVersion: Int) {
        let roles: [POPOSImageRole] = [.card, .mapThumbnail, .detail]
        for role in roles {
            let key = "\(storagePath)#\(Int(role.maxPixelDimension))#v\(imageVersion)"
            POPOSImageMemoryCache.shared.remove(forKey: key)
        }
        if let url = diskCacheURL(forStoragePath: storagePath, imageVersion: imageVersion) {
            try? fileManager.removeItem(at: url)
        }
    }

    // MARK: - Decoding

    /// Downsamples while decoding so a 2000px photo never becomes a full-size bitmap in a
    /// 120pt thumbnail.
    private static func decode(data: Data, maxPixelDimension: CGFloat) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else { return nil }
        return makeImage(from: source, maxPixelDimension: maxPixelDimension)
    }

    private static func decode(fileURL: URL, maxPixelDimension: CGFloat) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, sourceOptions) else { return nil }
        return makeImage(from: source, maxPixelDimension: maxPixelDimension)
    }

    private static let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary

    private static func makeImage(from source: CGImageSource, maxPixelDimension: CGFloat) -> UIImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelDimension
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }

    private static func describe(_ source: POPOSImageSource) -> String {
        switch source {
        case .offlineFile: return "offline file"
        case .cachedFile: return "cached file"
        case .remote(let path): return "Storage \(path)"
        case .bundledFile: return "bundled file"
        }
    }
}

enum POPOSImageLoaderError: LocalizedError, Equatable {
    case noSourceAvailable
    case decodeFailed(String)

    var errorDescription: String? {
        switch self {
        case .noSourceAvailable:
            return "popos.image.error.unavailable".localized
        case .decodeFailed:
            return "popos.image.error.corrupted".localized
        }
    }
}
