import XCTest
@testable import POPOSShared

final class POPOSDiscoveryTests: XCTestCase {
    func testSharedContractFixtureDecodes() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "discovery-contract", withExtension: "json", subdirectory: "Fixtures"))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(object["schemaVersion"] as? Int, 1)
        XCTAssertEqual((object["discoveryTags"] as? [String])?.count, POPOSDiscoveryTag.allCases.count)
    }

    override func tearDown() {
        LocationOverrides.byLocationName = [:]
        super.tearDown()
    }

    func testWalkingEstimateAndDeterministicOrder() {
        let start = POPOSDiscoveryCoordinate(latitude: 37.7900, longitude: -122.4000)
        let beta = place("Beta", latitude: 37.7910, longitude: -122.4000)
        let alpha = place("Alpha", latitude: 37.7910, longitude: -122.4000)
        XCTAssertEqual(POPOSDiscoveryEngine.walkingMinutes(from: start, to: alpha), 2)
        let result = POPOSDiscoveryEngine.recommendations(locations: [beta, alpha], context: .init(coordinate: start, date: fixedDate))
        XCTAssertEqual(result.map(\.location.name), ["Alpha", "Beta"])
    }

    func testClosedUnknownHiddenAndPermanentPlacesAreExcluded() {
        let open = place("Open")
        let closed = place("Closed", hours: "Closed")
        let unknown = place("Unknown", hours: "ask lobby")
        let hidden = place("Hidden")
        let permanent = place("Permanent")
        LocationOverrides.byLocationName = [
            hidden.name: .init(hidden: true),
            permanent.name: .init(permanentlyClosed: true)
        ]
        let result = POPOSDiscoveryEngine.recommendations(locations: [open, closed, unknown, hidden, permanent], context: .init(date: fixedDate))
        XCTAssertEqual(result.map(\.location.name), ["Open"])
    }

    func testCategoryTagsAndNoLocationBehavior() {
        let rooftop = place("Roof", description: "view terrace", type: "Rooftop")
        let indoor = place("Atrium", description: "indoor atrium")
        let roofResult = POPOSDiscoveryEngine.recommendations(locations: [indoor, rooftop], context: .init(date: fixedDate, category: .rooftop))
        XCTAssertEqual(roofResult.first?.location.name, "Roof")
        XCTAssertNil(POPOSDiscoveryEngine.recommendations(locations: [rooftop], context: .init(date: fixedDate)).first?.walkingMinutes)
        let fallback = POPOSDiscoveryEngine.recommendations(locations: [indoor], context: .init(date: fixedDate, category: .rooftop)).first
        XCTAssertEqual(fallback?.relaxedConstraint, POPOSDiscoveryCategory.rooftop.rawValue)
        XCTAssertTrue(fallback?.reasons.first?.contains("relaxed") == true)
    }

    func testAccessFilterRequiresPositiveEntranceEvidence() {
        func location(_ notes: String?, description: String = "A public plaza") -> POPOSLocation {
            POPOSLocation(name: "Access example", address: "1 Main", description: description, imageName: "", distance: "", hours: "Open 24/7", accessibility: notes)
        }
        for notes in ["Direct", "Indirect", "Unknown", "Not wheelchair accessible", "No step-free entrance", "Wheelchair accessible parking lot", "Wheelchair accessibility unknown"] {
            XCTAssertFalse(hasAccessibility(location(notes)), notes)
        }
        XCTAssertFalse(hasAccessibility(location(nil, description: "Wheelchair access is not available.")))
        for notes in ["Wheelchair accessible entrance, Wheelchair accessible parking lot", "Step-free entrance via lobby", "Wheelchair accessible"] {
            XCTAssertTrue(hasAccessibility(location(notes)), notes)
            XCTAssertTrue(POPOSDiscoveryEngine.tags(for: location(notes)).contains(.accessible))
        }
    }

    private var fixedDate: Date {
        Calendar(identifier: .gregorian).date(from: DateComponents(timeZone: TimeZone(secondsFromGMT: 0), year: 2026, month: 8, day: 24, hour: 12))!
    }

    private func place(_ name: String, hours: String = "Open 24/7", description: String = "seating", type: String? = nil, latitude: Double = 37.7900, longitude: Double = -122.4000) -> POPOSLocation {
        POPOSLocation(name: name, address: "1 Main", description: description, imageName: "", distance: "", hours: hours, type: type, latitude: latitude, longitude: longitude)
    }
}
