//
//  AdminPOPOSPhotoService.swift
//  SF POPOS
//
//  Admin-only writes to Firebase Storage and the `popoImages` catalog.
//

import Foundation
import UIKit
import ImageIO
import UniformTypeIdentifiers
import CryptoKit
import FirebaseFirestore
import FirebaseStorage
import POPOSShared

@MainActor
final class AdminPOPOSPhotoService {
    static let shared = AdminPOPOSPhotoService()

    private let db = Firestore.firestore()
    private let storage = Storage.storage()

    private init() {}

    func uploadPhotos(_ images: [UIImage], for location: POPOSLocation) async throws {
        guard !images.isEmpty else { return }
        var set = currentSet(for: location)
        var workingImages = images

        if set.mainImageStoragePath == nil, let first = workingImages.first {
            set = try await upsertHero(first, into: set, location: location)
            workingImages.removeFirst()
        }

        for image in workingImages {
            set = try await appendGallery(image, into: set, location: location)
        }

        try await persist(set, for: location)
        AdminAuditLog.record("photo", outcome: "Uploaded", targetID: location.name, title: "Uploaded photos for \(location.name)")
    }

    func replacePhoto(storagePath: String, with image: UIImage, for location: POPOSLocation) async throws {
        var set = currentSet(for: location)
        let components = POPOSImageIdentity.components(fromStoragePath: storagePath)
        let variant = components?.variant ?? .main

        switch variant {
        case .thumbnail, .main:
            set = try await upsertHero(image, into: set, location: location)
        case .gallery(let index):
            let encoded = try encode(image, maxEdge: 2_000, quality: 0.80)
            try await upload(encoded, to: storagePath)
            set = replacingAsset(
                in: set,
                storagePath: storagePath,
                variant: POPOSImageVariant.gallery(index).rawValue,
                encoded: encoded
            )
            set = bumpingVersion(set)
        }

        try await persist(set, for: location)
        AdminAuditLog.record("photo", outcome: "Replaced", targetID: location.name, title: "Replaced photos for \(location.name)")
    }

    func deletePhoto(storagePath: String, for location: POPOSLocation) async throws {
        var set = currentSet(for: location)
        try? await storage.reference(withPath: storagePath).delete()

        let remainingAssets = set.assets.filter { $0.storagePath != storagePath }
        let gallery = set.galleryStoragePaths.filter { $0 != storagePath }
        set = POPOSRemoteImageSet(
            popoID: set.popoID,
            locationName: set.locationName,
            imageVersion: set.imageVersion + 1,
            updatedAt: Date(),
            thumbnailStoragePath: set.thumbnailStoragePath == storagePath ? nil : set.thumbnailStoragePath,
            mainImageStoragePath: set.mainImageStoragePath == storagePath ? nil : set.mainImageStoragePath,
            galleryStoragePaths: gallery,
            assets: remainingAssets
        )

        if set.thumbnailStoragePath == nil,
           let mainPath = set.mainImageStoragePath,
           let mainAsset = set.assets.first(where: { $0.storagePath == mainPath }) {
            // Keep showing a card image even if only the dedicated thumbnail file was removed.
            set = POPOSRemoteImageSet(
                popoID: set.popoID,
                locationName: set.locationName,
                imageVersion: set.imageVersion,
                updatedAt: set.updatedAt,
                thumbnailStoragePath: mainAsset.storagePath,
                mainImageStoragePath: set.mainImageStoragePath,
                galleryStoragePaths: set.galleryStoragePaths,
                assets: set.assets
            )
        }

        try await persist(set, for: location)
        AdminAuditLog.record("photo", outcome: "Deleted", targetID: location.name, title: "Deleted photos for \(location.name)")
        await POPOSImageLoader.shared.evictCachedImage(storagePath: storagePath, imageVersion: max(set.imageVersion - 1, 0))
    }

    // MARK: - Internals

    private func currentSet(for location: POPOSLocation) -> POPOSRemoteImageSet {
        POPOSImageCatalogStore.imageSet(for: location) ?? POPOSRemoteImageSet(
            popoID: location.popoID,
            locationName: location.name,
            imageVersion: 0,
            thumbnailStoragePath: nil,
            mainImageStoragePath: nil
        )
    }

    private func upsertHero(
        _ image: UIImage,
        into set: POPOSRemoteImageSet,
        location: POPOSLocation
    ) async throws -> POPOSRemoteImageSet {
        let thumbnailPath = POPOSImageIdentity.storagePath(popoID: location.popoID, variant: .thumbnail)
        let mainPath = POPOSImageIdentity.storagePath(popoID: location.popoID, variant: .main)
        let thumbnail = try encode(image, maxEdge: 640, quality: 0.72)
        let main = try encode(image, maxEdge: 2_000, quality: 0.80)
        try await upload(thumbnail, to: thumbnailPath)
        try await upload(main, to: mainPath)

        var assets = set.assets.filter {
            $0.storagePath != thumbnailPath && $0.storagePath != mainPath
        }
        assets.append(asset(path: thumbnailPath, variant: "thumbnail", encoded: thumbnail))
        assets.append(asset(path: mainPath, variant: "main", encoded: main))

        return POPOSRemoteImageSet(
            popoID: location.popoID,
            locationName: location.name,
            imageVersion: set.imageVersion + 1,
            updatedAt: Date(),
            thumbnailStoragePath: thumbnailPath,
            mainImageStoragePath: mainPath,
            galleryStoragePaths: set.galleryStoragePaths,
            assets: assets
        )
    }

    private func appendGallery(
        _ image: UIImage,
        into set: POPOSRemoteImageSet,
        location: POPOSLocation
    ) async throws -> POPOSRemoteImageSet {
        let nextIndex = nextGalleryIndex(in: set)
        let path = POPOSImageIdentity.storagePath(popoID: location.popoID, variant: .gallery(nextIndex))
        let encoded = try encode(image, maxEdge: 2_000, quality: 0.80)
        try await upload(encoded, to: path)

        var gallery = set.galleryStoragePaths
        gallery.append(path)
        var assets = set.assets.filter { $0.storagePath != path }
        assets.append(asset(path: path, variant: "gallery/\(nextIndex)", encoded: encoded))

        return POPOSRemoteImageSet(
            popoID: location.popoID,
            locationName: location.name,
            imageVersion: set.imageVersion + 1,
            updatedAt: Date(),
            thumbnailStoragePath: set.thumbnailStoragePath,
            mainImageStoragePath: set.mainImageStoragePath,
            galleryStoragePaths: gallery,
            assets: assets
        )
    }

    private func nextGalleryIndex(in set: POPOSRemoteImageSet) -> Int {
        let indexes = set.galleryStoragePaths.compactMap { path -> Int? in
            guard let components = POPOSImageIdentity.components(fromStoragePath: path),
                  case .gallery(let index) = components.variant else { return nil }
            return index
        }
        return (indexes.max() ?? 0) + 1
    }

    private func replacingAsset(
        in set: POPOSRemoteImageSet,
        storagePath: String,
        variant: String,
        encoded: EncodedImage
    ) -> POPOSRemoteImageSet {
        var assets = set.assets.filter { $0.storagePath != storagePath }
        assets.append(asset(path: storagePath, variant: variant, encoded: encoded))
        return POPOSRemoteImageSet(
            popoID: set.popoID,
            locationName: set.locationName,
            imageVersion: set.imageVersion,
            updatedAt: Date(),
            thumbnailStoragePath: set.thumbnailStoragePath,
            mainImageStoragePath: set.mainImageStoragePath,
            galleryStoragePaths: set.galleryStoragePaths,
            assets: assets
        )
    }

    private func bumpingVersion(_ set: POPOSRemoteImageSet) -> POPOSRemoteImageSet {
        POPOSRemoteImageSet(
            popoID: set.popoID,
            locationName: set.locationName,
            imageVersion: set.imageVersion + 1,
            updatedAt: Date(),
            thumbnailStoragePath: set.thumbnailStoragePath,
            mainImageStoragePath: set.mainImageStoragePath,
            galleryStoragePaths: set.galleryStoragePaths,
            assets: set.assets
        )
    }

    private func persist(_ set: POPOSRemoteImageSet, for location: POPOSLocation) async throws {
        var data = set.firestoreFields()
        data[POPOSRemoteImageSet.FirestoreField.updatedAt] = Timestamp(date: Date())
        try await db.collection(POPOSImageMetadataService.collectionName).document(location.popoID).setData(data)

        for path in set.allStoragePaths {
            await POPOSImageLoader.shared.evictCachedImage(storagePath: path, imageVersion: max(set.imageVersion - 1, 0))
        }

        let catalog = POPOSImageMetadataService.shared.catalog.replacing(set)
        POPOSImageMetadataService.shared.applyLocal(catalog)
    }

    private func upload(_ encoded: EncodedImage, to storagePath: String) async throws {
        let metadata = StorageMetadata()
        metadata.contentType = encoded.contentType
        _ = try await storage.reference(withPath: storagePath).putDataAsync(encoded.data, metadata: metadata)
    }

    private func asset(path: String, variant: String, encoded: EncodedImage) -> POPOSRemoteImageAsset {
        POPOSRemoteImageAsset(
            storagePath: path,
            variantRawValue: variant,
            sizeBytes: Int64(encoded.data.count),
            pixelWidth: encoded.width,
            pixelHeight: encoded.height,
            checksum: encoded.checksum
        )
    }

    private func encode(_ image: UIImage, maxEdge: CGFloat, quality: CGFloat) throws -> EncodedImage {
        let prepared = resized(image.normalized(), maxEdge: maxEdge)
        let width = Int(prepared.size.width)
        let height = Int(prepared.size.height)
        if let webP = webPData(from: prepared, quality: quality) {
            return EncodedImage(
                data: webP,
                contentType: "image/webp",
                width: width,
                height: height,
                checksum: md5Hex(webP)
            )
        }
        guard let jpeg = prepared.jpegData(compressionQuality: quality) else {
            throw AdminPhotoError.encodeFailed
        }
        return EncodedImage(
            data: jpeg,
            contentType: "image/jpeg",
            width: width,
            height: height,
            checksum: md5Hex(jpeg)
        )
    }

    private func resized(_ image: UIImage, maxEdge: CGFloat) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        guard longest > maxEdge, longest > 0 else { return image }
        let scale = maxEdge / longest
        let newSize = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    private func webPData(from image: UIImage, quality: CGFloat) -> Data? {
        guard let cgImage = image.cgImage else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data,
            UTType.webP.identifier as CFString,
            1,
            nil
        ) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: quality
        ]
        CGImageDestinationAddImage(destination, cgImage, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }

    private func md5Hex(_ data: Data) -> String {
        Insecure.MD5.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private struct EncodedImage {
        let data: Data
        let contentType: String
        let width: Int
        let height: Int
        let checksum: String
    }
}

enum AdminPhotoError: LocalizedError {
    case encodeFailed

    var errorDescription: String? {
        switch self {
        case .encodeFailed:
            return "admin.place.upload_failed".localized
        }
    }
}

private extension UIImage {
    func normalized() -> UIImage {
        guard imageOrientation != .up else { return self }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
