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

    func testTripPlannerHonorsStopCounts() {
        let values = (1...4).map { place("P\($0)", latitude: 37.7900 + Double($0) * 0.0001, longitude: -122.4000) }
        let plan = POPOSTripPlanner.generate(locations: values, start: .init(latitude: 37.7900, longitude: -122.4000), duration: .thirty, date: fixedDate)
        XCTAssertEqual(plan?.stops.count, 2)
        XCTAssertLessThanOrEqual(plan?.totalMinutes ?? 999, 30)
    }

    func testTripPlannerBuildsEveryDurationFromBundledDowntownCatalog() {
        let start = POPOSDiscoveryCoordinate(latitude: 37.7900, longitude: -122.4000)
        for duration in POPOSTripDuration.allCases {
            let plan = POPOSTripPlanner.generate(
                locations: LocationDataManager.shared.allLocations,
                start: start,
                duration: duration,
                date: fixedDate
            )
            XCTAssertEqual(plan?.stops.count, duration.stopCount, "Expected a valid \(duration.rawValue)-minute plan")
        }
    }

    private var fixedDate: Date {
        Calendar(identifier: .gregorian).date(from: DateComponents(timeZone: TimeZone(secondsFromGMT: 0), year: 2026, month: 8, day: 24, hour: 12))!
    }

    private func place(_ name: String, hours: String = "Open 24/7", description: String = "seating", type: String? = nil, latitude: Double = 37.7900, longitude: Double = -122.4000) -> POPOSLocation {
        POPOSLocation(name: name, address: "1 Main", description: description, imageName: "", distance: "", hours: hours, type: type, latitude: latitude, longitude: longitude)
    }
}
