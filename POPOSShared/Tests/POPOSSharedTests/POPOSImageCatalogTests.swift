import XCTest
@testable import POPOSShared

/// Covers the catalog lookups the UI depends on, and guards the identifiers actually used by
/// the app's 74 POPOS against collisions.
final class POPOSImageCatalogTests: XCTestCase {

    // MARK: - Real data

    func testEveryPOPOSNameProducesAUniqueIdentifier() {
        var namesByID: [String: String] = [:]
        for location in LocationDataManager.shared.allLocations {
            let identifier = location.popoID
            if let existing = namesByID[identifier] {
                XCTFail("\(existing) and \(location.name) both map to \(identifier)")
            }
            namesByID[identifier] = location.name
        }
        XCTAssertEqual(namesByID.count, LocationDataManager.shared.allLocations.count)
    }

    func testEveryPOPOSIdentifierIsPathSafe() {
        for location in LocationDataManager.shared.allLocations {
            let identifier = location.popoID
            XCTAssertFalse(identifier.isEmpty, "\(location.name) has no identifier")
            XCTAssertNotEqual(identifier, POPOSImageIdentity.unknownPOPOID, "\(location.name)")
            XCTAssertNil(identifier.rangeOfCharacter(from: CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789-").inverted),
                         "\(identifier) contains a character that is unsafe in a Storage path")
        }
    }

    /// The migration script derives Storage paths from the same slug rule; a round trip proves
    /// the app can parse back what the script will upload.
    func testStoragePathsForRealPOPOSRoundTrip() {
        for location in LocationDataManager.shared.allLocations {
            let path = POPOSImageIdentity.storagePath(popoID: location.popoID, variant: .gallery(3))
            let components = POPOSImageIdentity.components(fromStoragePath: path)
            XCTAssertEqual(components?.popoID, location.popoID)
            XCTAssertEqual(components?.variant, .gallery(3))
        }
    }

    // MARK: - Lookup

    func testCatalogResolvesByRecordedNameAndByDerivedSlug() {
        let set = makeSet(popoID: "100-first", locationName: "100 First")
        let catalog = POPOSImageCatalog(sets: [set], fetchedAt: Date())

        XCTAssertEqual(catalog.imageSet(forLocationName: "100 First")?.popoID, "100-first")
        // A POPOS renamed in Firestore but not in the app still resolves through the slug.
        XCTAssertEqual(catalog.imageSet(forPOPOID: "100-first")?.locationName, "100 First")
        XCTAssertNil(catalog.imageSet(forLocationName: "Nowhere Plaza"))
    }

    func testCatalogResolvesARenamedPOPOSThroughItsSlug() {
        let set = makeSet(popoID: "100-first", locationName: "100 First Street")
        let catalog = POPOSImageCatalog(sets: [set], fetchedAt: Date())

        // Firestore says "100 First Street"; the app still says "100 First". Same slug, so the
        // photos are still found.
        XCTAssertEqual(catalog.imageSet(forLocationName: "100 First")?.popoID, "100-first")
    }

    func testAllStoragePathsPutThumbnailFirstThenHeroThenGallery() {
        let set = makeSet(popoID: "100-first", locationName: "100 First", galleryCount: 2)

        XCTAssertEqual(set.allStoragePaths, [
            "popos/100-first/thumbnail.webp",
            "popos/100-first/main.webp",
            "popos/100-first/gallery/1.webp",
            "popos/100-first/gallery/2.webp"
        ])
        // The details carousel never shows the thumbnail.
        XCTAssertEqual(set.displayStoragePaths, [
            "popos/100-first/main.webp",
            "popos/100-first/gallery/1.webp",
            "popos/100-first/gallery/2.webp"
        ])
    }

    func testOfflineTotalBytesSumsEveryAssetAndIgnoresNegatives() {
        let good = makeSet(popoID: "a-plaza", locationName: "A Plaza", galleryCount: 1, sizeBytes: 100)
        let broken = POPOSRemoteImageSet(
            popoID: "b-plaza",
            locationName: "B Plaza",
            imageVersion: 1,
            thumbnailStoragePath: "popos/b-plaza/thumbnail.webp",
            mainImageStoragePath: nil,
            assets: [
                POPOSRemoteImageAsset(
                    storagePath: "popos/b-plaza/thumbnail.webp",
                    variantRawValue: "thumbnail",
                    sizeBytes: -50
                )
            ]
        )
        let catalog = POPOSImageCatalog(sets: [good, broken], fetchedAt: Date())

        XCTAssertEqual(catalog.offlineAssets.count, 4)
        XCTAssertEqual(catalog.offlineTotalBytes, 300)
    }

    func testOfflineAssetOrderIsStableAcrossCatalogInstances() {
        let sets = [
            makeSet(popoID: "z-plaza", locationName: "Z Plaza", galleryCount: 1),
            makeSet(popoID: "a-plaza", locationName: "A Plaza", galleryCount: 1)
        ]
        let first = POPOSImageCatalog(sets: sets, fetchedAt: Date()).offlineAssets.map(\.storagePath)
        let second = POPOSImageCatalog(sets: sets.reversed(), fetchedAt: Date()).offlineAssets.map(\.storagePath)

        XCTAssertEqual(first, second)
        XCTAssertEqual(first.first, "popos/a-plaza/thumbnail.webp")
    }

    func testAssetLookupRejectsPathsFromAnotherPOPOS() {
        let set = makeSet(popoID: "100-first", locationName: "100 First")
        let catalog = POPOSImageCatalog(sets: [set], fetchedAt: Date())

        XCTAssertNotNil(catalog.asset(forStoragePath: "popos/100-first/thumbnail.webp"))
        XCTAssertNil(catalog.asset(forStoragePath: "popos/100-pine/thumbnail.webp"))
        XCTAssertNil(catalog.asset(forStoragePath: "profilePictures/anyone.webp"))
    }

    func testEmptyCatalogReportsNoImagesAndNoBytes() {
        XCTAssertTrue(POPOSImageCatalog.empty.isEmpty)
        XCTAssertEqual(POPOSImageCatalog.empty.offlineTotalBytes, 0)
        XCTAssertNil(POPOSImageCatalog.empty.fetchedAt)
    }

    // MARK: - Helpers

    private func makeSet(
        popoID: String,
        locationName: String,
        galleryCount: Int = 0,
        sizeBytes: Int64 = 100,
        imageVersion: Int = 1
    ) -> POPOSRemoteImageSet {
        let gallery = (1...max(galleryCount, 1)).prefix(galleryCount).map {
            POPOSImageIdentity.storagePath(popoID: popoID, variant: .gallery($0))
        }
        let thumbnail = POPOSImageIdentity.storagePath(popoID: popoID, variant: .thumbnail)
        let main = POPOSImageIdentity.storagePath(popoID: popoID, variant: .main)
        let paths = [thumbnail, main] + gallery

        return POPOSRemoteImageSet(
            popoID: popoID,
            locationName: locationName,
            imageVersion: imageVersion,
            thumbnailStoragePath: thumbnail,
            mainImageStoragePath: main,
            galleryStoragePaths: Array(gallery),
            assets: paths.map { path in
                POPOSRemoteImageAsset(
                    storagePath: path,
                    variantRawValue: POPOSImageIdentity.components(fromStoragePath: path)?.variant.rawValue ?? "main",
                    sizeBytes: sizeBytes,
                    checksum: "md5-\(path)"
                )
            }
        )
    }
}
