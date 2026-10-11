import XCTest
@testable import POPOSShared

final class LocationOverridesTests: XCTestCase {
    override func tearDown() {
        LocationOverrides.byLocationName = [:]
        super.tearDown()
    }

    func testHiddenPlacesAreOmittedFromPublicCatalog() {
        let sample = LocationDataManager.shared.allLocations[0]
        LocationOverrides.byLocationName = [
            sample.name: LocationOverrideData(hidden: true)
        ]

        let publicNames = Set(LocationOverrides.publicCatalog().map(\.name))
        XCTAssertFalse(publicNames.contains(sample.name))
        XCTAssertTrue(LocationOverrides.resolvedCatalog().contains(where: { $0.name == sample.name }))
    }

    func testResolvedAppliesFieldPatchesWithoutChangingIdentity() {
        let sample = LocationDataManager.shared.allLocations[0]
        LocationOverrides.byLocationName = [
            sample.name: LocationOverrideData(
                hoursOverride: "Mon-Fri: 9AM-5PM",
                nameOverride: "Renamed Plaza",
                addressOverride: "1 Test Street",
                descriptionOverride: "Updated copy",
                latitudeOverride: 37.1,
                longitudeOverride: -122.2
            )
        ]

        let resolved = LocationOverrides.resolved(sample)
        XCTAssertEqual(resolved.id, sample.id)
        XCTAssertEqual(resolved.name, sample.name)
        XCTAssertEqual(resolved.localizedName, "Renamed Plaza")
        XCTAssertEqual(resolved.address, "1 Test Street")
        XCTAssertEqual(resolved.description, "Updated copy")
        XCTAssertEqual(resolved.localizedDescription, "Updated copy")
        XCTAssertEqual(resolved.hours, "Mon-Fri: 9AM-5PM")
        XCTAssertEqual(resolved.latitude, 37.1)
        XCTAssertEqual(resolved.longitude, -122.2)
        XCTAssertEqual(LocationOverrides.effectiveHours(for: resolved), "Mon-Fri: 9AM-5PM")
    }

    func testEmptyOverrideDecodesAndEncodesWithoutSurplusFields() {
        let empty = LocationOverrideData.fromFirestore([:])
        XCTAssertTrue(empty.isEmpty)
        let fields = empty.firestoreFields()
        XCTAssertEqual(fields["hidden"] as? Bool, false)
        XCTAssertNil(fields["nameOverride"])
        XCTAssertNil(fields["hoursOverride"])
    }
    func testPhotoReviewNoticePersistsWithoutHidingPhotos() {
        let flagged = LocationOverrideData(photosUnderReview: true)
        XCTAssertFalse(flagged.isEmpty)
        let restored = LocationOverrideData.fromFirestore(flagged.firestoreFields())
        XCTAssertTrue(restored.photosUnderReview)
        XCTAssertFalse(restored.suppressImages)
        XCTAssertFalse(LocationOverrideData.fromFirestore([:]).photosUnderReview)
        var cleared = restored
        cleared.photosUnderReview = false
        XCTAssertTrue(cleared.isEmpty)
        XCTAssertNil(cleared.firestoreFields()["photosUnderReview"])
    }

}
