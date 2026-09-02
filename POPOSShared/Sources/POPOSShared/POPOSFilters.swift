import Foundation
import CoreLocation
import SwiftUI

// Sort Options
public enum SortOption: String, CaseIterable {
    case distance = "Distance"
    case alphabetical = "A to Z"
    case area = "Area"

    public var localizedTitle: String {
        switch self {
        case .distance: return "filter.sort.distance".localized
        case .alphabetical: return "filter.sort.alphabetical".localized
        case .area: return "filter.sort.area".localized
        }
    }
}

// Map Preference Options
public enum MapPreference: String, CaseIterable {
    case askEveryTime = "Ask Every Time"
    case appleMaps = "Apple Maps"
    case googleMaps = "Google Maps"
}

// Accent Color Options (for app-wide tint)
public enum AccentColorOption: String, CaseIterable {
    case blue = "Blue"
    case black = "Black"
    case green = "Green"
    case red = "Red"
    case purple = "Purple"
    case orange = "Orange"
    case teal = "Teal"
    case pink = "Pink"
    case indigo = "Indigo"

    public var color: Color {
        switch self {
        case .blue: return .blue
        case .black: return .black
        case .green: return .green
        case .red: return .red
        case .purple: return .purple
        case .orange: return .orange
        case .teal: return .teal
        case .pink: return .pink
        case .indigo: return .indigo
        }
    }
}

// Area Filter Options
public enum AreaFilter: String, CaseIterable {
    case all = "All Areas"
    case financialDistrict = "Financial District"
    case soma = "SOMA"
    case mission = "Mission"
    case embarcadero = "Embarcadero"

    public var localizedTitle: String {
        switch self {
        case .all: return "filter.area.all".localized
        case .financialDistrict: return "filter.area.financial".localized
        case .soma: return "filter.area.soma".localized
        case .mission: return "filter.area.mission".localized
        case .embarcadero: return "filter.area.embarcadero".localized
        }
    }
}

// Visited Filter Options
public enum VisitedFilter: String, CaseIterable {
    case all = "All"
    case visited = "Visited"
    case unvisited = "Not Visited"

    public var localizedTitle: String {
        switch self {
        case .all: return "filter.visited.all".localized
        case .visited: return "filter.visited.visited".localized
        case .unvisited: return "filter.visited.unvisited".localized
        }
    }
}

// Photo availability filter
public enum PhotoFilter: String, CaseIterable {
    case all = "All"
    case withPhotos = "With photos"
    case withoutPhotos = "Without photos"

    public var localizedTitle: String {
        switch self {
        case .all: return "filter.photos.all".localized
        case .withPhotos: return "filter.photos.with".localized
        case .withoutPhotos: return "filter.photos.without".localized
        }
    }
}

/// Multi-select amenities filter (list + map). Selected options are combined with AND.
public enum AmenityListFilterOption: String, CaseIterable, Hashable {
    case outdoor
    case indoor
    case outdoorWifi
    case restrooms
    case seating
    case food

    public var localizedTitle: String {
        switch self {
        case .outdoor: return "filter.amenity.outdoor".localized
        case .indoor: return "filter.amenity.indoor".localized
        case .outdoorWifi: return "filter.amenity.outdoor_wifi".localized
        case .restrooms: return "filter.amenity.restrooms".localized
        case .seating: return "amenity.seating".localized
        case .food: return "filter.amenity.food".localized
        }
    }

    public var systemImageName: String {
        switch self {
        case .outdoor: return "sun.max.fill"
        case .indoor: return "building.2.fill"
        case .outdoorWifi: return "wifi"
        case .restrooms: return "toilet.fill"
        case .seating: return "chair.fill"
        case .food: return "fork.knife"
        }
    }
}

// Helper function to determine area from location
public func getAreaForLocation(_ location: POPOSLocation) -> AreaFilter {
    let address = location.address.lowercased()
    let description = location.description.lowercased()
    let name = location.name.lowercased()

    // Check for Embarcadero (waterfront area)
    if address.contains("embarcadero") || name.contains("embarcadero") ||
       description.contains("embarcadero") ||
       address.contains("spear") && (address.contains("201") || address.contains("160")) ||
       description.contains("waterfront") || description.contains("embarcadero area") {
        return .embarcadero
    }

    // Check for Mission (Mission Street area)
    if (address.contains("mission") || name.contains("mission")) &&
       !address.contains("embarcadero") {
        return .mission
    }

    // Check for SOMA (South of Market - streets like Howard, Folsom, 2nd, 3rd, etc.)
    if address.contains("howard") || address.contains("folsom") ||
       (address.contains("second") && !address.contains("222")) ||
       address.contains("third") || address.contains("stevenson") ||
       address.contains("jessie") || address.contains("clementina") ||
       description.contains("soma") || description.contains("south of market") ||
       (address.contains("first") && (address.contains("100") || address.contains("14"))) {
        return .soma
    }

    // Check for Financial District (default for most downtown locations)
    // Streets like California, Pine, Bush, Sansome, Montgomery, Kearny, Post, Beale
    if address.contains("california") || address.contains("pine") ||
       address.contains("bush") || address.contains("sansome") ||
       address.contains("montgomery") || address.contains("kearny") ||
       address.contains("post") || address.contains("beale") ||
       description.contains("financial district") {
        return .financialDistrict
    }

    // Default to Financial District for most locations
    return .financialDistrict
}

// Helper function to calculate distance in meters
public func calculateDistance(from userLocation: CLLocation?, to location: POPOSLocation) -> Double? {
    guard let userLocation = userLocation,
          let lat = location.latitude,
          let lon = location.longitude else {
        return nil
    }
    let locationCoord = CLLocation(latitude: lat, longitude: lon)
    return userLocation.distance(from: locationCoord)
}

public func formatDistance(_ meters: Double) -> String {
    let miles = meters / 1609.34
    if miles < 0.1 {
        return String(format: "distance.feet".localized, meters * 3.28084)
    } else {
        return String(format: "distance.miles".localized, miles)
    }
}

// Helper function to localize hours string
public func localizeHours(_ hours: String) -> String {
    let hoursLower = hours.lowercased()

    // If 24/7, return localized version
    if hoursLower.contains("24/7") || hoursLower.contains("open at all times") || hoursLower.contains("open 24/7") {
        return "status.open_24_7".localized
    }

    var localized = hours

    // Day abbreviations mapping - use first 3 letters of localized day names
    let dayMap: [(String, String)] = [
        ("Mon", String("day.monday".localized.prefix(3))),
        ("Tue", String("day.tuesday".localized.prefix(3))),
        ("Wed", String("day.wednesday".localized.prefix(3))),
        ("Thu", String("day.thursday".localized.prefix(3))),
        ("Fri", String("day.friday".localized.prefix(3))),
        ("Sat", String("day.saturday".localized.prefix(3))),
        ("Sun", String("day.sunday".localized.prefix(3)))
    ]

    // Replace day abbreviations (case-insensitive)
    for (english, localizedDay) in dayMap {
        localized = localized.replacingOccurrences(of: english, with: localizedDay, options: .caseInsensitive)
    }

    return localized
}

// Helper function to check if location is permanently closed
public func isPermanentlyClosed(_ location: POPOSLocation) -> Bool {
    return LocationOverrides.isPermanentlyClosed(location)
}

// Helper function to check if location is open now
public func isLocationOpenNow(_ location: POPOSLocation) -> Bool {
    // Permanently closed locations are never open
    if isPermanentlyClosed(location) {
        return false
    }

    let hours = LocationOverrides.effectiveHours(for: location)
    let schedule = POPOSWeeklyHoursSchedule.parse(from: hours)
    if schedule.days.contains(where: {
        if case .timeRange = $0 { return true }
        if case .open24Hours = $0 { return true }
        return false
    }) {
        return schedule.isOpen()
    }

    let hoursLower = hours.lowercased()

    // If open 24/7, always open
    if hoursLower.contains("24/7") || hoursLower.contains("open 24/7") {
        return true
    }

    // Get current date components
    let calendar = Calendar.current
    let now = Date()
    let weekday = calendar.component(.weekday, from: now) // 1 = Sunday, 2 = Monday, etc.
    let hour = calendar.component(.hour, from: now)
    let minute = calendar.component(.minute, from: now)
    let currentTimeMinutes = hour * 60 + minute

    // Parse hours string
    // Format examples: "Mon-Fri: 7AM-7PM", "Mon-Sat: 7AM-9PM", "Mon-Fri: 8AM-6PM"

    // Check if it's a weekday (Monday = 2, Friday = 6)
    let isWeekday = weekday >= 2 && weekday <= 6

    // Extract time range
    if let range = hoursLower.range(of: #"\d{1,2}(AM|PM)-\d{1,2}(AM|PM)"#, options: .regularExpression) {
        let timeString = String(hoursLower[range])
        let components = timeString.components(separatedBy: "-")

        if components.count == 2 {
            let openTime = parseTime(components[0].trimmingCharacters(in: .whitespaces))
            let closeTime = parseTime(components[1].trimmingCharacters(in: .whitespaces))

            // Check day range
            var isInDayRange = false
            if hoursLower.contains("mon-fri") || hoursLower.contains("mon - fri") {
                isInDayRange = isWeekday
            } else if hoursLower.contains("mon-sat") || hoursLower.contains("mon - sat") {
                isInDayRange = weekday >= 2 && weekday <= 7
            } else if hoursLower.contains("mon") {
                isInDayRange = weekday == 2
            } else if hoursLower.contains("tue") {
                isInDayRange = weekday == 3
            } else if hoursLower.contains("wed") {
                isInDayRange = weekday == 4
            } else if hoursLower.contains("thu") {
                isInDayRange = weekday == 5
            } else if hoursLower.contains("fri") {
                isInDayRange = weekday == 6
            } else if hoursLower.contains("sat") {
                isInDayRange = weekday == 7
            } else if hoursLower.contains("sun") {
                isInDayRange = weekday == 1
            } else {
                // If no day specified, assume weekdays
                isInDayRange = isWeekday
            }

            if isInDayRange, let open = openTime, let close = closeTime {
                return currentTimeMinutes >= open && currentTimeMinutes <= close
            }
        }
    }

    // If we can't parse, default to false (conservative)
    return false
}

// Helper function to parse time string (e.g., "7AM", "7:30PM")
public func parseTime(_ timeString: String) -> Int? {
    let trimmed = timeString.trimmingCharacters(in: .whitespaces).lowercased()
    var isPM = false

    if trimmed.contains("pm") {
        isPM = true
    }

    let timeOnly = trimmed.replacingOccurrences(of: "am", with: "")
        .replacingOccurrences(of: "pm", with: "")
        .trimmingCharacters(in: .whitespaces)

    let components = timeOnly.components(separatedBy: ":")
    guard let hourStr = components.first,
          let hour = Int(hourStr) else {
        return nil
    }

    let minute = components.count > 1 ? (Int(components[1]) ?? 0) : 0
    var hour24 = hour

    if isPM && hour != 12 {
        hour24 = hour + 12
    } else if !isPM && hour == 12 {
        hour24 = 0
    }

    return hour24 * 60 + minute
}

// Helper function to check if location is open 24/7
public func isOpen24Hours(_ location: POPOSLocation) -> Bool {
    let hours = LocationOverrides.effectiveHours(for: location).lowercased()
    return hours.contains("24/7") || hours.contains("open 24/7") || hours.contains("open all the time")
}

// Helper functions for map filters
public func hasRestrooms(_ location: POPOSLocation) -> Bool {
    if let restrooms = location.restrooms, !restrooms.isEmpty {
        return restrooms.lowercased() != "no"
    }
    let blob = (location.description + " " + (location.fullDescription ?? "")).lowercased()
    return blob.contains("restroom") || blob.contains("rest rooms")
}

public func hasFoodService(_ location: POPOSLocation) -> Bool {
    if let food = location.foodService, !food.isEmpty, food.lowercased() != "no" {
        return true
    }
    let blob = (location.description + " " + (location.fullDescription ?? "")).lowercased()
    return blob.contains("café") || blob.contains("cafe") || blob.contains("food service") ||
        blob.contains("restaurant") || blob.contains("farmers market") || blob.contains("dining")
}

private let outdoorAmenityTokenKeywords = ["terrace", "garden", "plaza", "walkway", "atrium", "park"]

public func normalizedAmenityTokens(from location: POPOSLocation) -> [String] {
    guard let raw = location.amenities, !raw.isEmpty else { return [] }
    return raw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
}

public func isOutdoorAmenityMatch(_ location: POPOSLocation) -> Bool {
    let tokens = normalizedAmenityTokens(from: location)
    for token in tokens {
        for keyword in outdoorAmenityTokenKeywords {
            if token == keyword || token.contains(keyword) { return true }
        }
        if token.contains("dog"), token.contains("park") { return true }
    }
    if let t = location.type?.lowercased() {
        if t.contains("plaza") || t.contains("park") || t.contains("terrace") || t.contains("garden") { return true }
    }
    let blob = (location.description + " " + (location.fullDescription ?? "")).lowercased()
    if blob.contains("outdoor plaza") || blob.contains("urban garden") || blob.contains("public plaza") ||
        blob.contains("roof terrace") || blob.contains("view terrace") || blob.contains("outdoor alleyway") {
        return true
    }
    return false
}

public func isIndoorAmenityMatch(_ location: POPOSLocation) -> Bool {
    let tokens = normalizedAmenityTokens(from: location)
    if tokens.contains(where: { $0 == "indoor" || $0.contains("greenhouse") }) { return true }
    if let t = location.type?.lowercased(), t.contains("indoor") { return true }
    let blob = (location.description + " " + (location.fullDescription ?? "")).lowercased()
    if blob.contains("indoor park") || blob.contains("greenhouse-style") || blob.contains("greenhouse style") {
        return true
    }
    return false
}

public func hasWiFiAmenity(_ location: POPOSLocation) -> Bool {
    let a = location.amenities?.lowercased() ?? ""
    if a.contains("wifi") || a.contains("wi-fi") { return true }
    let blob = (location.description + " " + (location.fullDescription ?? "")).lowercased()
    return blob.contains("wi-fi") || blob.contains("wifi")
}

public func matchesAmenityListFilter(_ location: POPOSLocation, _ filter: AmenityListFilterOption) -> Bool {
    switch filter {
    case .outdoor: return isOutdoorAmenityMatch(location)
    case .indoor: return isIndoorAmenityMatch(location)
    case .outdoorWifi: return hasWiFiAmenity(location) && isOutdoorAmenityMatch(location)
    case .restrooms: return hasRestrooms(location)
    case .seating: return hasSeating(location)
    case .food: return hasFoodService(location)
    }
}

public func hasSeating(_ location: POPOSLocation) -> Bool {
    // Check amenities field
    if let amenities = location.amenities?.lowercased() {
        if amenities.contains("seating") {
            return true
        }
    }
    // Check description for seating mentions
    let description = location.description.lowercased()
    return description.contains("seating") ||
           description.contains("bench") ||
           description.contains("chair") ||
           description.contains("table")
}

public func hasArt(_ location: POPOSLocation) -> Bool {
    // Check amenities field
    if let amenities = location.amenities?.lowercased() {
        if amenities.contains("art") {
            return true
        }
    }
    // Check description for art mentions
    let description = location.description.lowercased()
    return description.contains("art") ||
           description.contains("sculpture") ||
           description.contains("installation")
}

public func hasAccessibility(_ location: POPOSLocation) -> Bool {
    if let accessibility = location.accessibility, !accessibility.isEmpty {
        return true
    }
    // Also check description for accessibility mentions
    let description = location.description.lowercased()
    return description.contains("accessible") ||
           description.contains("accessibility") ||
           description.contains("wheelchair")
}
