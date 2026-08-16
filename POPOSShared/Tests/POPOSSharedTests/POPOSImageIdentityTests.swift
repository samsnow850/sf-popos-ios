import XCTest
@testable import POPOSShared

final class POPOSImageIdentityTests: XCTestCase {

    // MARK: - POPOS identifiers

    func testPOPOIDIsLowercasedAndHyphenated() {
        XCTAssertEqual(POPOSImageIdentity.popoID(forLocationName: "100 First"), "100-first")
        XCTAssertEqual(POPOSImageIdentity.popoID(forLocationName: "Transamerica Redwood Park"), "transamerica-redwood-park")
        XCTAssertEqual(POPOSImageIdentity.popoID(forLocationName: "Foundry Square I"), "foundry-square-i")
    }

    func testPOPOIDCollapsesAndTrimsSeparators() {
        XCTAssertEqual(POPOSImageIdentity.popoID(forLocationName: "  55  Second  "), "55-second")
        XCTAssertEqual(POPOSImageIdentity.popoID(forLocationName: "St. Mary's Square"), "st-mary-s-square")
        XCTAssertEqual(POPOSImageIdentity.popoID(forLocationName: "---"), POPOSImageIdentity.unknownPOPOID)
        XCTAssertEqual(POPOSImageIdentity.popoID(forLocationName: ""), POPOSImageIdentity.unknownPOPOID)
    }

    func testPOPOIDIsStableAcrossCalls() {
        let first = POPOSImageIdentity.popoID(forLocationName: "Millenium Tower Atrium")
        let second = POPOSImageIdentity.popoID(forLocationName: "Millenium Tower Atrium")
        XCTAssertEqual(first, second)
    }

    // MARK: - Storage paths

    func testStoragePathsForEachVariant() {
        XCTAssertEqual(
            POPOSImageIdentity.storagePath(popoID: "100-first", variant: .thumbnail),
            "popos/100-first/thumbnail.webp"
        )
        XCTAssertEqual(
            POPOSImageIdentity.storagePath(popoID: "100-first", variant: .main),
            "popos/100-first/main.webp"
        )
        XCTAssertEqual(
            POPOSImageIdentity.storagePath(popoID: "100-first", variant: .gallery(3)),
            "popos/100-first/gallery/3.webp"
        )
    }

    func testStoragePathRoundTrip() {
        let variants: [POPOSImageVariant] = [.thumbnail, .main, .gallery(1), .gallery(12)]
        for variant in variants {
            let path = POPOSImageIdentity.storagePath(popoID: "ecker-square", variant: variant)
            let parsed = POPOSImageIdentity.components(fromStoragePath: path)
            XCTAssertEqual(parsed?.popoID, "ecker-square")
            XCTAssertEqual(parsed?.variant, variant)
        }
    }

    func testComponentsRejectsPathsOutsideTheImageTree() {
        XCTAssertNil(POPOSImageIdentity.components(fromStoragePath: "profilePictures/abc123"))
        XCTAssertNil(POPOSImageIdentity.components(fromStoragePath: "popos/100-first/main.jpg"))
        XCTAssertNil(POPOSImageIdentity.components(fromStoragePath: "popos/100-first/unknown.webp"))
        XCTAssertNil(POPOSImageIdentity.components(fromStoragePath: "popos//main.webp"))
        XCTAssertNil(POPOSImageIdentity.components(fromStoragePath: "popos/100-first"))
        XCTAssertNil(POPOSImageIdentity.components(fromStoragePath: "popos/100-first/gallery/0.webp"))
    }

    // MARK: - Offline filenames

    func testOfflineFilenameIsFlatSafeAndKeepsExtension() {
        let filename = POPOSImageIdentity.offlineFilename(forStoragePath: "popos/100-first/gallery/2.webp")
        XCTAssertFalse(filename.contains("/"))
        XCTAssertTrue(filename.hasSuffix(".webp"))
        XCTAssertTrue(filename.hasPrefix("popos_100-first_gallery_2-"))
    }

    func testOfflineFilenameIsDeterministic() {
        let path = "popos/sky-terrace/main.webp"
        XCTAssertEqual(
            POPOSImageIdentity.offlineFilename(forStoragePath: path),
            POPOSImageIdentity.offlineFilename(forStoragePath: path)
        )
    }

    func testOfflineFilenamesAreUniqueForAmbiguousPaths() {
        // Both flatten to the same readable prefix; the hash suffix keeps them distinct.
        let first = POPOSImageIdentity.offlineFilename(forStoragePath: "popos/a/gallery_1.webp")
        let second = POPOSImageIdentity.offlineFilename(forStoragePath: "popos/a/gallery/1.webp")
        XCTAssertNotEqual(first, second)
    }

    func testOfflineFilenamesAreUniqueAcrossTheWholeCatalogShape() {
        var filenames: Set<String> = []
        for popoIndex in 0..<80 {
            let popoID = POPOSImageIdentity.popoID(forLocationName: "Location Number \(popoIndex)")
            var variants: [POPOSImageVariant] = [.thumbnail, .main]
            variants.append(contentsOf: (1...12).map { POPOSImageVariant.gallery($0) })
            for variant in variants {
                let path = POPOSImageIdentity.storagePath(popoID: popoID, variant: variant)
                filenames.insert(POPOSImageIdentity.offlineFilename(forStoragePath: path))
            }
        }
        XCTAssertEqual(filenames.count, 80 * 14)
    }

    func testOfflineFilenameTruncatesLongPathsWithoutColliding() {
        let longID = String(repeating: "a", count: 200)
        let first = POPOSImageIdentity.offlineFilename(forStoragePath: "popos/\(longID)/main.webp")
        let second = POPOSImageIdentity.offlineFilename(forStoragePath: "popos/\(longID)b/main.webp")
        XCTAssertNotEqual(first, second)
        XCTAssertLessThan(first.count, 120)
    }

    // MARK: - Variants

    func testVariantRawValueRoundTrip() {
        XCTAssertEqual(POPOSImageVariant(rawValue: "thumbnail"), .thumbnail)
        XCTAssertEqual(POPOSImageVariant(rawValue: "main"), .main)
        XCTAssertEqual(POPOSImageVariant(rawValue: "gallery/7"), .gallery(7))
        XCTAssertNil(POPOSImageVariant(rawValue: "gallery/x"))
        XCTAssertNil(POPOSImageVariant(rawValue: "gallery/-1"))
        XCTAssertNil(POPOSImageVariant(rawValue: "hero"))
    }

    func testOnlyThumbnailIsNotFullSize() {
        XCTAssertFalse(POPOSImageVariant.thumbnail.isFullSize)
        XCTAssertTrue(POPOSImageVariant.main.isFullSize)
        XCTAssertTrue(POPOSImageVariant.gallery(1).isFullSize)
    }

    // MARK: - Lookup priority

    private let offlineURL = URL(fileURLWithPath: "/offline/image.webp")
    private let cacheURL = URL(fileURLWithPath: "/cache/image.webp")
    private let bundleURL = URL(fileURLWithPath: "/bundle/image.jpg")

    func testLookupPrefersOfflineThenCacheThenRemoteThenBundle() {
        let sources = POPOSImageResolver.candidates(
            storagePath: "popos/100-first/main.webp",
            offlineFile: { _ in self.offlineURL },
            cachedFile: { _ in self.cacheURL },
            bundledFile: { self.bundleURL }
        )
        XCTAssertEqual(sources, [
            .offlineFile(offlineURL),
            .cachedFile(cacheURL),
            .remote(storagePath: "popos/100-first/main.webp"),
            .bundledFile(bundleURL)
        ])
    }

    func testLookupSkipsMissingLocalCopies() {
        let sources = POPOSImageResolver.candidates(
            storagePath: "popos/100-first/main.webp",
            offlineFile: { _ in nil },
            cachedFile: { _ in nil },
            bundledFile: { nil }
        )
        XCTAssertEqual(sources, [.remote(storagePath: "popos/100-first/main.webp")])
    }

    func testLookupFallsBackToBundleWhenNoCloudMetadataExists() {
        let sources = POPOSImageResolver.candidates(
            storagePath: nil,
            offlineFile: { _ in self.offlineURL },
            cachedFile: { _ in self.cacheURL },
            bundledFile: { self.bundleURL }
        )
        XCTAssertEqual(sources, [.bundledFile(bundleURL)])
    }

    func testLookupReturnsNothingWhenNoSourceExists() {
        let sources = POPOSImageResolver.candidates(
            storagePath: "",
            offlineFile: { _ in nil },
            cachedFile: { _ in nil },
            bundledFile: { nil }
        )
        XCTAssertTrue(sources.isEmpty)
    }

    // MARK: - Storage sufficiency

    func testStorageIsSufficientWhenFreeSpaceExceedsSizePlusMargin() {
        let assessment = OfflineImageStorageEvaluator.evaluate(
            requiredBytes: 100 * 1024 * 1024,
            availableBytes: 500 * 1024 * 1024,
            safetyMarginBytes: 250 * 1024 * 1024
        )
        XCTAssertTrue(assessment.hasSufficientSpace)
        XCTAssertEqual(assessment.shortfallBytes, 0)
    }

    func testStorageIsInsufficientAndReportsShortfall() {
        let assessment = OfflineImageStorageEvaluator.evaluate(
            requiredBytes: 200 * 1024 * 1024,
            availableBytes: 300 * 1024 * 1024,
            safetyMarginBytes: 250 * 1024 * 1024
        )
        XCTAssertFalse(assessment.hasSufficientSpace)
        XCTAssertEqual(assessment.shortfallBytes, 150 * 1024 * 1024)
        XCTAssertEqual(assessment.neededIncludingMarginBytes, 450 * 1024 * 1024)
    }

    func testStorageIsAllowedWhenFreeSpaceIsUnknown() {
        let assessment = OfflineImageStorageEvaluator.evaluate(requiredBytes: 999, availableBytes: nil)
        XCTAssertTrue(assessment.hasSufficientSpace)
        XCTAssertEqual(assessment.shortfallBytes, 0)
    }

    func testStorageMarginIsExactBoundaryInclusive() {
        let assessment = OfflineImageStorageEvaluator.evaluate(
            requiredBytes: 100,
            availableBytes: 350,
            safetyMarginBytes: 250
        )
        XCTAssertTrue(assessment.hasSufficientSpace)
    }

    // MARK: - Formatting

    func testByteSizeFormattingIsHumanReadable() {
        XCTAssertTrue(OfflineImageFormatting.byteSize(0).contains("0"))
        XCTAssertTrue(OfflineImageFormatting.byteSize(165 * 1_000_000).contains("MB"))
        XCTAssertFalse(OfflineImageFormatting.byteSize(-5).contains("-"))
    }

    func testPercentFormattingClamps() {
        XCTAssertEqual(OfflineImageFormatting.percent(-1), OfflineImageFormatting.percent(0))
        XCTAssertEqual(OfflineImageFormatting.percent(2), OfflineImageFormatting.percent(1))
    }
}
