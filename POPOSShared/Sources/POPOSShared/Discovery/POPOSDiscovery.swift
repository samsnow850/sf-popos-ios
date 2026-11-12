import Foundation

public enum POPOSDiscoveryTag: String, CaseIterable, Codable, Sendable {
    case indoor, outdoor, rooftop, quiet, lunch, accessible, food, restrooms, seating
}

public enum POPOSVerificationSource: String, Codable, Sendable {
    case admin
    case communityReport
}

public enum POPOSDiscoveryCategory: String, CaseIterable, Codable, Sendable {
    case nearMe, openNow, somewhereNew, rooftop, quietLunch, accessible, indoorEscape
}

public enum POPOSDiscoveryEnvironment: String, CaseIterable, Codable, Sendable {
    case any, indoor, outdoor, accessible
}

public struct POPOSDiscoveryCoordinate: Equatable, Codable, Sendable {
    public let latitude: Double
    public let longitude: Double
    public init(latitude: Double, longitude: Double) { self.latitude = latitude; self.longitude = longitude }
}

public struct POPOSDiscoveryContext: Sendable {
    public let coordinate: POPOSDiscoveryCoordinate?
    public let date: Date
    public let visitedIDs: Set<UUID>
    public let environment: POPOSDiscoveryEnvironment
    public let category: POPOSDiscoveryCategory?
    public let excludingIDs: Set<UUID>

    public init(coordinate: POPOSDiscoveryCoordinate? = nil, date: Date = Date(), visitedIDs: Set<UUID> = [], environment: POPOSDiscoveryEnvironment = .any, category: POPOSDiscoveryCategory? = nil, excludingIDs: Set<UUID> = []) {
        self.coordinate = coordinate; self.date = date; self.visitedIDs = visitedIDs
        self.environment = environment; self.category = category; self.excludingIDs = excludingIDs
    }
}

public struct POPOSRecommendation: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let location: POPOSLocation
    public let score: Int
    public let walkingMinutes: Int?
    public let statusText: String
    public let reasons: [String]
    public let relaxedConstraint: String?
}

public enum POPOSDiscoveryEngine {
    public static func tags(for location: POPOSLocation) -> Set<POPOSDiscoveryTag> {
        var tags = LocationOverrides.override(for: location.name)?.discoveryTags ?? []
        let amenities = (location.amenities ?? "").lowercased()
        let type = (location.type ?? "").lowercased()
        let blob = [amenities, type, location.description.lowercased()].joined(separator: " ")
        if blob.contains("indoor") || blob.contains("atrium") || blob.contains("greenhouse") { tags.insert(.indoor) }
        if ["terrace", "garden", "plaza", "park", "walkway"].contains(where: blob.contains) { tags.insert(.outdoor) }
        if blob.contains("rooftop") || blob.contains("roof terrace") || blob.contains("view terrace") { tags.insert(.rooftop) }
        if blob.contains("food") || blob.contains("café") || blob.contains("cafe") { tags.insert(.food); tags.insert(.lunch) }
        if blob.contains("restroom") { tags.insert(.restrooms) }
        if blob.contains("seat") || blob.contains("chair") || blob.contains("bench") { tags.insert(.seating) }
        if hasAccessibility(location) { tags.insert(.accessible) }
        else { tags.remove(.accessible) }
        return tags
    }

    public static func recommendations(locations: [POPOSLocation], context: POPOSDiscoveryContext, limit: Int = 5) -> [POPOSRecommendation] {
        let exact = locations.compactMap { recommendation(for: $0, context: context) }
            .sorted { lhs, rhs in lhs.score == rhs.score ? lhs.location.name < rhs.location.name : lhs.score > rhs.score }
            .prefix(max(0, limit)).map { $0 }
        guard exact.isEmpty, let category = context.category, category != .openNow, category != .nearMe else { return exact }
        let relaxed = POPOSDiscoveryContext(coordinate: context.coordinate, date: context.date, visitedIDs: context.visitedIDs, environment: .any, category: nil, excludingIDs: context.excludingIDs)
        return locations.compactMap { recommendation(for: $0, context: relaxed) }
            .sorted { lhs, rhs in lhs.score == rhs.score ? lhs.location.name < rhs.location.name : lhs.score > rhs.score }
            .prefix(max(0, limit)).map { value in
                let explanation = "No exact \(categoryReason(category).lowercased()) match; that preference was relaxed"
                return POPOSRecommendation(id: value.id, location: value.location, score: value.score, walkingMinutes: value.walkingMinutes, statusText: value.statusText, reasons: [explanation] + Array(value.reasons.prefix(2)), relaxedConstraint: category.rawValue)
            }
    }

    public static func recommendation(for location: POPOSLocation, context: POPOSDiscoveryContext) -> POPOSRecommendation? {
        guard !context.excludingIDs.contains(location.id), !LocationOverrides.isHidden(location), !LocationOverrides.isPermanentlyClosed(location) else { return nil }
        let schedule = POPOSWeeklyHoursSchedule.parse(from: LocationOverrides.effectiveHours(for: location))
        guard schedule.isOpen(at: context.date) else { return nil }
        let tags = tags(for: location)
        let required = requiredTags(category: context.category, environment: context.environment)
        guard required.isSubset(of: tags) else { return nil }

        let minutes = walkingMinutes(from: context.coordinate, to: location)
        var score = 500 - min(minutes ?? 120, 120) * 3
        var reasons: [String] = []
        if let minutes { reasons.append("About \(minutes) min walk") }
        reasons.append(contentsOf: usefulTagReasons(tags).prefix(2))
        if !context.visitedIDs.contains(location.id) { score += 35; reasons.append("Somewhere new") }
        if let category = context.category { score += 60; reasons.append(categoryReason(category)) }
        score += min(30, closingBufferMinutes(schedule: schedule, date: context.date) / 10)
        if let verified = LocationOverrides.override(for: location.name)?.lastVerifiedAt {
            let age = max(0, Calendar.current.dateComponents([.day], from: verified, to: context.date).day ?? 0)
            score += max(0, 20 - age)
        }
        let status = statusText(schedule: schedule, date: context.date)
        reasons.append(status)
        return POPOSRecommendation(id: location.id, location: location, score: score, walkingMinutes: minutes, statusText: status, reasons: Array(reasons.prefix(5)), relaxedConstraint: nil)
    }

    public static func walkingMinutes(from start: POPOSDiscoveryCoordinate?, to location: POPOSLocation) -> Int? {
        guard let start, let latitude = location.latitude, let longitude = location.longitude else { return nil }
        let earth = 6_371_000.0
        let p1 = start.latitude * .pi / 180, p2 = latitude * .pi / 180
        let dp = (latitude - start.latitude) * .pi / 180, dl = (longitude - start.longitude) * .pi / 180
        let a = sin(dp / 2) * sin(dp / 2) + cos(p1) * cos(p2) * sin(dl / 2) * sin(dl / 2)
        let meters = earth * 2 * atan2(sqrt(a), sqrt(1 - a))
        return max(1, Int(ceil((meters * 1.25) / 80)))
    }

    public static func statusText(schedule: POPOSWeeklyHoursSchedule, date: Date, calendar: Calendar = .current) -> String {
        let index = calendar.component(.weekday, from: date) - 1
        guard schedule.days.indices.contains(index) else { return "Open now" }
        switch schedule.days[index] {
        case .open24Hours: return "Open 24/7"
        case .timeRange(_, let close):
            let now = calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
            let remaining = max(0, close - now)
            return remaining <= 60 ? "Closes in \(remaining) min" : "Open until \(POPOSWeeklyHoursSchedule.formatMinutes(close))"
        case .closed: return "Closed"
        }
    }

    private static func requiredTags(category: POPOSDiscoveryCategory?, environment: POPOSDiscoveryEnvironment) -> Set<POPOSDiscoveryTag> {
        var result: Set<POPOSDiscoveryTag> = []
        switch environment { case .indoor: result.insert(.indoor); case .outdoor: result.insert(.outdoor); case .accessible: result.insert(.accessible); case .any: break }
        switch category { case .rooftop?: result.insert(.rooftop); case .quietLunch?: result.formUnion([.quiet, .lunch]); case .accessible?: result.insert(.accessible); case .indoorEscape?: result.insert(.indoor); default: break }
        return result
    }

    private static func categoryReason(_ category: POPOSDiscoveryCategory) -> String {
        switch category { case .nearMe: "Near you"; case .openNow: "Open now"; case .somewhereNew: "Not visited"; case .rooftop: "Rooftop"; case .quietLunch: "Quiet lunch spot"; case .accessible: "Accessible"; case .indoorEscape: "Indoor escape" }
    }
    private static func usefulTagReasons(_ tags: Set<POPOSDiscoveryTag>) -> [String] {
        [.rooftop, .indoor, .outdoor, .accessible, .food, .restrooms, .seating].filter(tags.contains).map { tag in
            switch tag { case .rooftop: "Rooftop"; case .indoor: "Indoor"; case .outdoor: "Outdoor"; case .accessible: "Accessible"; case .food: "Food nearby"; case .restrooms: "Restrooms"; case .seating: "Seating"; default: tag.rawValue.capitalized }
        }
    }

    private static func closingBufferMinutes(schedule: POPOSWeeklyHoursSchedule, date: Date, calendar: Calendar = .current) -> Int {
        let index = calendar.component(.weekday, from: date) - 1
        guard schedule.days.indices.contains(index) else { return 0 }
        switch schedule.days[index] {
        case .open24Hours: return 24 * 60
        case .timeRange(_, let close): return max(0, close - calendar.component(.hour, from: date) * 60 - calendar.component(.minute, from: date))
        case .closed: return 0
        }
    }
}
