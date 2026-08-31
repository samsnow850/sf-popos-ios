import Foundation

public enum POPOSTripDuration: Int, CaseIterable, Codable, Sendable {
    case thirty = 30, sixty = 60, ninety = 90
    public var stopCount: Int { self == .thirty ? 2 : 3 }
    public var visitMinutes: Int { switch self { case .thirty: 8; case .sixty: 12; case .ninety: 20 } }
}

public struct POPOSTripStop: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let location: POPOSLocation
    public let arrivalMinute: Int
    public let walkingMinutes: Int
    public let visitMinutes: Int
    public let reasons: [String]
}

public struct POPOSTripPlan: Equatable, Sendable {
    public let duration: POPOSTripDuration
    public let stops: [POPOSTripStop]
    public let totalMinutes: Int
}

public enum POPOSTripPlanner {
    public static func generate(locations: [POPOSLocation], start: POPOSDiscoveryCoordinate, duration: POPOSTripDuration, date: Date = Date(), visitedIDs: Set<UUID> = [], environment: POPOSDiscoveryEnvironment = .any) -> POPOSTripPlan? {
        let positioned = locations.filter { $0.latitude != nil && $0.longitude != nil }
        let unvisited = positioned.filter { !visitedIDs.contains($0.id) }
        var remaining = unvisited.count >= duration.stopCount ? unvisited : positioned
        var coordinate = start, elapsed = 0, stops: [POPOSTripStop] = []
        var usedTags: Set<POPOSDiscoveryTag> = []
        while stops.count < duration.stopCount {
            let candidates = remaining.compactMap { location -> (POPOSLocation, Int, Int)? in
                guard let recommendation = POPOSDiscoveryEngine.recommendation(for: location, context: .init(coordinate: coordinate, date: date.addingTimeInterval(TimeInterval(elapsed * 60)), visitedIDs: visitedIDs, environment: environment)) else { return nil }
                let walk = recommendation.walkingMinutes ?? 999
                let projected = elapsed + walk + duration.visitMinutes
                guard projected <= duration.rawValue else { return nil }
                guard POPOSDiscoveryEngine.recommendation(for: location, context: .init(coordinate: coordinate, date: date.addingTimeInterval(TimeInterval(projected * 60)), visitedIDs: visitedIDs, environment: environment)) != nil else { return nil }
                let newBonus = visitedIDs.contains(location.id) ? 0 : 30
                let diversity = POPOSDiscoveryEngine.tags(for: location).subtracting(usedTags).count * 5
                return (location, walk, recommendation.score + newBonus + diversity - walk * 4)
            }
            guard let best = candidates.sorted(by: { $0.2 == $1.2 ? $0.0.name < $1.0.name : $0.2 > $1.2 }).first else { break }
            elapsed += best.1
            let reasons = POPOSDiscoveryEngine.recommendation(for: best.0, context: .init(coordinate: coordinate, date: date.addingTimeInterval(TimeInterval(elapsed * 60)), visitedIDs: visitedIDs, environment: environment))?.reasons ?? []
            stops.append(POPOSTripStop(id: best.0.id, location: best.0, arrivalMinute: elapsed, walkingMinutes: best.1, visitMinutes: duration.visitMinutes, reasons: reasons))
            elapsed += duration.visitMinutes
            coordinate = .init(latitude: best.0.latitude!, longitude: best.0.longitude!)
            usedTags.formUnion(POPOSDiscoveryEngine.tags(for: best.0))
            remaining.removeAll { $0.id == best.0.id }
        }
        guard stops.count == duration.stopCount else { return nil }
        return POPOSTripPlan(duration: duration, stops: stops, totalMinutes: elapsed)
    }

    public static func removing(_ id: UUID, from plan: POPOSTripPlan) -> POPOSTripPlan {
        let remaining = plan.stops.filter { $0.id != id }
        return POPOSTripPlan(duration: plan.duration, stops: remaining, totalMinutes: remaining.reduce(0) { $0 + $1.walkingMinutes + $1.visitMinutes })
    }
}
