//
//  ContentView.swift
//  SF POPOS Watch Watch App
//
//  Created by Samuel Snow on 11/21/25.
//

import SwiftUI
import CoreLocation
import WatchKit

// MARK: - Data Models

struct POPOSLocation: Identifiable, Hashable {
    let id: UUID
    let name: String
    let address: String
    let description: String
    let imageName: String
    let distance: String
    let hours: String
    let type: String?
    let latitude: Double?
    let longitude: Double?
    let fullDescription: String?
    let amenities: String?
    let foodService: String?
    let restrooms: String?
    let accessibility: String?
    let rating: Double?
    let reviewCount: Int?
    
    init(id: UUID = UUID(), name: String, address: String, description: String, imageName: String, distance: String, hours: String, type: String? = nil, latitude: Double? = nil, longitude: Double? = nil, fullDescription: String? = nil, amenities: String? = nil, foodService: String? = nil, restrooms: String? = nil, accessibility: String? = nil, rating: Double? = nil, reviewCount: Int? = nil) {
        self.id = id
        self.name = name
        self.address = address
        self.description = description
        self.imageName = imageName
        self.distance = distance
        self.hours = hours
        self.type = type
        self.latitude = latitude
        self.longitude = longitude
        self.fullDescription = fullDescription
        self.amenities = amenities
        self.foodService = foodService
        self.restrooms = restrooms
        self.accessibility = accessibility
        self.rating = rating
        self.reviewCount = reviewCount
    }
    
    // Get all image paths for this location
    func getAllImagePaths() -> [String] {
        let components = imageName.split(separator: "/")
        guard components.count >= 2 else { return [imageName] }
        
        let directory = components.dropLast().joined(separator: "/")
        let lastComponent = String(components.last!)
        
        let baseName = lastComponent.replacingOccurrences(of: "-\\d+$", with: "", options: .regularExpression)
        let basePath = "\(directory)/\(baseName)"
        
        var images: [String] = []
        var index = 1
        
        func imageExists(imagePath: String) -> Bool {
            let pathComponents = imagePath.split(separator: "/")
            let filename = String(pathComponents.last!)
            
            if pathComponents.count >= 2 {
                let dir = pathComponents.dropLast().joined(separator: "/")
                if Bundle.main.path(forResource: filename, ofType: "jpg", inDirectory: dir) != nil ||
                   Bundle.main.path(forResource: filename, ofType: "jpeg", inDirectory: dir) != nil {
                    return true
                }
            }
            
            if Bundle.main.path(forResource: "assets/\(imagePath)", ofType: "jpg") != nil ||
               Bundle.main.path(forResource: "assets/\(imagePath)", ofType: "jpeg") != nil {
                return true
            }
            
            if Bundle.main.path(forResource: filename, ofType: "jpg") != nil ||
               Bundle.main.path(forResource: filename, ofType: "jpeg") != nil {
                return true
            }
            
            if Bundle.main.path(forResource: imagePath, ofType: "jpg") != nil ||
               Bundle.main.path(forResource: imagePath, ofType: "jpeg") != nil {
                return true
            }
            
            return false
        }
        
        while index <= 20 {
            let imagePath = "\(basePath)-\(index)"
            if imageExists(imagePath: imagePath) {
                images.append(imagePath)
                index += 1
            } else {
                break
            }
        }
        
        return images.isEmpty ? [imageName] : images
    }
}

extension POPOSLocation {
    // Sentinel value used by POPOS records that do not yet ship with bundled photos.
    // Detail view swaps in `LocationImagePlaceholderView` when this is set.
    static let placeholderImageName = "placeholder/coming_soon"

    // True if this location ships with an actual bundled image asset.
    var hasBundledImage: Bool {
        return !imageName.isEmpty && imageName != Self.placeholderImageName
    }
}

// Compact "Photo Coming Soon" card for POPOS locations that don't yet have bundled imagery.
// Sized to match the watch detail view's image slot.
struct LocationImagePlaceholderView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(white: 0.20), Color(white: 0.14)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 4) {
                Image(systemName: "photo.fill")
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(.secondary)
                Text("Photo Coming Soon")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }
        }
    }
}

// MARK: - Coordinate Mapping

func getCoordinatesForLocation(name: String, address: String) -> (lat: Double?, lon: Double?) {
    let coordinateMap: [String: (lat: Double, lon: Double)] = [
        "135 Main": (37.79142819, -122.394112),
        "55 Second": (37.789, -122.400283),
        "Millenium Tower Atrium": (37.79052, -122.39656),
        "425 Market": (37.79111153, -122.3985102),
        "555 Mission": (37.7884, -122.39891),
        "Foundry Square I": (37.7882, -122.3961),
        "Foundry Square II": (37.7882, -122.3961),
        "Foundry Square III": (37.78854, -122.39631),
        "Foundry Square IV": (37.78852, -122.39566),
        "235 Main": (37.78618, -122.39721),
        "560 Mission": (37.78892, -122.39908),
        "343 Sansome": (37.79374, -122.40146),
        "Empire Park": (37.79428, -122.40384),
        "100 California": (37.79358, -122.39797),
        "1 Kearny": (37.78784, -122.40376),
        "One Kearny": (37.78784, -122.40376),
        "123 Mission": (37.79219, -122.39423),
        "150 California": (37.79361, -122.39864),
        "100 First": (37.7891, -122.39797),
        "200 California": (37.79347, -122.39889),
        "49 Stevenson": (37.78993, -122.39938),
        "Marathon Plaza": (37.78522, -122.3957),
        "2 Folsom": (37.79122985, -122.3912118),
        "1 Market": (37.793, -122.39372),
        "Ecker Square": (37.793, -122.39372),
        "71 Stevenson": (37.78902357, -122.3997831),
        "14 Fremont": (37.79076641, -122.397889),
        "456 Montgomery": (37.79363998, -122.4027974),
        "Citigroup Center": (37.79047982, -122.4007979),
        "160 Spear": (37.79154685, -122.3933711),
        "201 Mission": (37.790944, -122.395111),
        "201 Spear": (37.79094499, -122.3916276),
        "Crocker Galleria": (37.78927548, -122.4028214),
        "Transamerica Redwood Park": (37.79505236, -122.402168),
        "50 California": (37.79380746, -122.3975305),
        "100 Pine": (37.79273921, -122.3991592),
        "Golden Gate University": (37.78915139, -122.3986814),
        "1 California": (37.79335343, -122.3972841),
        "50 Beale": (37.79160342, -122.3969164),
        "555 California": (37.7924598, -122.4039511),
        "611 Folsom": (37.78516765, -122.3967306),
        "One Bush Plaza": (37.79098054, -122.4004526),
        "222 Second": (37.78638, -122.39823),
        "350 Mission": (37.791, -122.396685),
        "101 California": (37.793249, -122.398),
        "Embarcadero Center": (37.79446, -122.40125),
        "Market Center": (37.79111153, -122.3985102),
        "Sky Terrace": (37.78473, -122.40652),
        "The Clancy": (37.78577, -122.39684),
        "101 Second": (37.78803, -122.39953),
        "543 Howard": (37.78967, -122.39491),
        "Shaw Alley": (37.790618, -122.402717),
        "Daggett Park": (37.7668103, -122.3963253)
    ]
    
    let normalizedName = name
        .replacingOccurrences(of: " St", with: "", options: .caseInsensitive)
        .replacingOccurrences(of: " Street", with: "", options: .caseInsensitive)
        .replacingOccurrences(of: " Ave", with: "", options: .caseInsensitive)
        .trimmingCharacters(in: .whitespaces)
    
    for (key, coords) in coordinateMap {
        let normalizedKey = key
            .replacingOccurrences(of: " St", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: " Street", with: "", options: .caseInsensitive)
        
        if normalizedName.localizedCaseInsensitiveContains(normalizedKey) ||
           normalizedKey.localizedCaseInsensitiveContains(normalizedName) ||
           name.localizedCaseInsensitiveContains(key) ||
           key.localizedCaseInsensitiveContains(name) {
            return (coords.lat, coords.lon)
        }
    }
    
    for (key, coords) in coordinateMap {
        if address.localizedCaseInsensitiveContains(key) {
            return (coords.lat, coords.lon)
        }
    }
    
    return (nil, nil)
}

func applyCoordinatesToLocations(_ baseLocations: [POPOSLocation]) -> [POPOSLocation] {
    return baseLocations.map { location in
        // Inline lat/lon (when supplied) wins over the fuzzy lookup table; the lookup
        // is only a backstop for legacy entries that pre-date inline coordinates.
        // This avoids partial-name false positives like "1 California" matching "100 California".
        let coords = getCoordinatesForLocation(name: location.name, address: location.address)
        let resolvedLat = location.latitude ?? coords.lat
        let resolvedLon = location.longitude ?? coords.lon

        return POPOSLocation(
            id: location.id,
            name: location.name,
            address: location.address,
            description: location.description,
            imageName: location.imageName,
            distance: location.distance,
            hours: location.hours,
            type: location.type,
            latitude: resolvedLat,
            longitude: resolvedLon,
            fullDescription: location.fullDescription,
            amenities: location.amenities,
            foodService: location.foodService,
            restrooms: location.restrooms,
            accessibility: location.accessibility,
            rating: location.rating,
            reviewCount: location.reviewCount
        )
    }
}

// MARK: - Filter Enums

enum SortOption: String, CaseIterable {
    case distance = "Distance"
    case alphabetical = "A to Z"
    
    var title: String {
        switch self {
        case .distance: return "Distance"
        case .alphabetical: return "A to Z"
        }
    }
}

enum AreaFilter: String, CaseIterable {
    case all = "All Areas"
    case financialDistrict = "Financial District"
    case soma = "SOMA"
    case mission = "Mission"
    case embarcadero = "Embarcadero"
    
    var title: String {
        switch self {
        case .all: return "All Areas"
        case .financialDistrict: return "Financial District"
        case .soma: return "SOMA"
        case .mission: return "Mission"
        case .embarcadero: return "Embarcadero"
        }
    }
}

enum PhotoFilter: String, CaseIterable {
    case all = "All"
    case withPhotos = "With photos"
    case withoutPhotos = "Without photos"
    
    var title: String {
        switch self {
        case .all: return "All"
        case .withPhotos: return "With Photos"
        case .withoutPhotos: return "Without Photos"
        }
    }
}

// MARK: - Filter Helper Functions

func getAreaForLocation(_ location: POPOSLocation) -> AreaFilter {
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

func parseTime(_ timeString: String) -> Int? {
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

func isLocationOpenNow(_ location: POPOSLocation) -> Bool {
    let hours = location.hours.lowercased()
    
    // If open 24/7, always open
    if hours.contains("24/7") || hours.contains("open 24/7") {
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
    if let range = hours.range(of: #"\d{1,2}(AM|PM)-\d{1,2}(AM|PM)"#, options: .regularExpression) {
        let timeString = String(hours[range])
        let components = timeString.components(separatedBy: "-")
        
        if components.count == 2 {
            let openTime = parseTime(components[0].trimmingCharacters(in: .whitespaces))
            let closeTime = parseTime(components[1].trimmingCharacters(in: .whitespaces))
            
            // Check day range
            var isInDayRange = false
            if hours.contains("mon-fri") || hours.contains("mon - fri") {
                isInDayRange = isWeekday
            } else if hours.contains("mon-sat") || hours.contains("mon - sat") {
                isInDayRange = weekday >= 2 && weekday <= 7
            } else if hours.contains("mon") {
                isInDayRange = weekday == 2
            } else if hours.contains("tue") {
                isInDayRange = weekday == 3
            } else if hours.contains("wed") {
                isInDayRange = weekday == 4
            } else if hours.contains("thu") {
                isInDayRange = weekday == 5
            } else if hours.contains("fri") {
                isInDayRange = weekday == 6
            } else if hours.contains("sat") {
                isInDayRange = weekday == 7
            } else if hours.contains("sun") {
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

func isOpen24Hours(_ location: POPOSLocation) -> Bool {
    let hours = location.hours.lowercased()
    return hours.contains("24/7") || hours.contains("open 24/7") || hours.contains("open all the time")
}

// MARK: - Favorites Manager

private let watchAppGroupName = "group.com.sfpopos.app"

class FavoritesManager: ObservableObject {
    static let shared = FavoritesManager()
    
    @Published private(set) var favoriteIDs: Set<UUID> = []
    
    private let favoritesKey = "favoriteLocationIDs"
    private var storage: UserDefaults {
        UserDefaults(suiteName: watchAppGroupName) ?? .standard
    }
    
    private init() {
        loadFavorites()
    }
    
    func isFavorite(_ location: POPOSLocation) -> Bool {
        return favoriteIDs.contains(location.id)
    }
    
    func toggleFavorite(_ location: POPOSLocation) {
        if favoriteIDs.contains(location.id) {
            favoriteIDs.remove(location.id)
        } else {
            favoriteIDs.insert(location.id)
        }
        saveFavorites()
    }
    
    func addFavorite(_ location: POPOSLocation) {
        favoriteIDs.insert(location.id)
        saveFavorites()
    }
    
    func removeFavorite(_ location: POPOSLocation) {
        favoriteIDs.remove(location.id)
        saveFavorites()
    }
    
    /// Apply favorites received from iPhone. Saves locally without pushing back.
    func applyFavoritesFromSync(ids: [String], names: [String]) {
        let loadedIDs = Set(ids.compactMap { UUID(uuidString: $0) })
        if loadedIDs.isEmpty, !names.isEmpty {
            let nameToLocation = Dictionary(uniqueKeysWithValues: LocationDataManager.shared.allLocations.map { ($0.name, $0) })
            favoriteIDs = Set(names.compactMap { name in nameToLocation[name]?.id })
        } else {
            favoriteIDs = loadedIDs
        }
        saveFavorites(skipPhoneSync: true)
    }
    
    func getFavoriteLocations() -> [POPOSLocation] {
        var matched = LocationDataManager.shared.allLocations.filter { favoriteIDs.contains($0.id) }
        
        if matched.isEmpty && !favoriteIDs.isEmpty,
           let namesArray = storage.array(forKey: "favoriteLocationNames") as? [String] {
            let nameToLocation = Dictionary(uniqueKeysWithValues: LocationDataManager.shared.allLocations.map { ($0.name, $0) })
            matched = namesArray.compactMap { name in nameToLocation[name] }
            if !matched.isEmpty {
                favoriteIDs = Set(matched.map { $0.id })
                saveFavorites(skipPhoneSync: true)
            }
        }
        
        return matched
    }
    
    func clearAllFavorites() {
        favoriteIDs.removeAll()
        saveFavorites()
    }
    
    private func saveFavorites(skipPhoneSync: Bool = false) {
        let idsArray = favoriteIDs.map { $0.uuidString }
        let favoriteLocations = getFavoriteLocations()
        let namesArray = favoriteLocations.map { $0.name }
        
        storage.set(idsArray, forKey: favoritesKey)
        storage.set(namesArray, forKey: "favoriteLocationNames")
        storage.synchronize()
        
        if !skipPhoneSync {
            WatchConnectivityManager.shared.sendFavoritesIfReachable()
        }
    }
    
    private func loadFavorites() {
        if let idsArray = storage.array(forKey: favoritesKey) as? [String] {
            favoriteIDs = Set(idsArray.compactMap { UUID(uuidString: $0) })
        }
    }
}

// MARK: - Location Data Manager

class LocationDataManager: ObservableObject {
    static let shared = LocationDataManager()
    
    let allLocations: [POPOSLocation]
    
    private init() {
        let baseLocations: [POPOSLocation] = [
            POPOSLocation(name: "100 First", address: "100 First Street, San Francisco, CA", description: "Two-level open space featuring a sun terrace with extensive landscaping, water features, and art sculptures. The ground level arcade connects to Mission Street with a grand staircase leading to the elevated terrace above.", imageName: "popos/100 First/100 First-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Terrace, Indoor, Seating"),
            POPOSLocation(name: "100 Pine", address: "100 Pine Street, San Francisco, CA", description: "Urban garden featuring water fountains, landscaping, and art installations. This space offers a peaceful retreat in the Financial District with accessible pathways connecting to Front Street.", imageName: "popos/100 Pine/100 Pine-1", distance: "0.3 mi", hours: "Daily: 10AM-6PM", amenities: "Garden"),
            POPOSLocation(name: "101 California", address: "101 California Street, San Francisco, CA", description: "Large plaza with beautifully terraced seating and abundant plantings. Located at the corner of California and Davis Streets, this space features over 1,000 linear feet of seating on terraced steps with cushions available for comfort.", imageName: "popos/101 California/101 California-1", distance: "0.5 mi", hours: "Open 24/7", amenities: "Plaza"),
            POPOSLocation(name: "101 Second", address: "101 Second Street, San Francisco, CA", description: "Greenhouse-style indoor park featuring large trees, floor-to-ceiling windows, and art installations. This two-level space includes a café and offers both bench seating and tables with movable chairs.", imageName: "popos/101 Second/101 Second-1", distance: "0.4 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Greenhouse"),
            POPOSLocation(name: "123 Mission", address: "123 Mission Street, San Francisco, CA", description: "Large urban garden plaza featuring extensive landscaping, trees, a waterfall, and art installations. The space includes separate seating areas with 122 linear feet of bench seating and is served by food service.", imageName: "popos/123 Mission/123 Mission-1", distance: "0.3 mi", hours: "Open 24/7", amenities: "Garden"),
            POPOSLocation(name: "135 Main", address: "135 Main Street, San Francisco, CA", description: "Indoor park located in the main lobby with a waterfall on glass creating a white noise effect. Features ample seating including four tables with movable chairs and seven lounge sofas. Open during business hours only.", imageName: "popos/135 Main/135 Main-1", distance: "0.2 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Indoor"),
            POPOSLocation(name: "14 Fremont", address: "14 Fremont Street, San Francisco, CA", description: "Pedestrian walkway connecting Fremont and First Street that opens into an interior plaza. Features succulent planter boxes, extensive seating with tables and benches, and food service. A farmers market often operates here.", imageName: "popos/14 Fremont/14 Fremont-1", distance: "0.5 mi", hours: "Open 24/7", amenities: "Walkway"),
            POPOSLocation(name: "150 California", address: "150 California Street, San Francisco, CA", description: "Sixth-floor view terrace with extensive city and bay views. Features abundant purple plantings, tall trees, an engaging art installation, and various seating options including tables with chairs and ledge seating.", imageName: "popos/150 California/150 California-1", distance: "0.4 mi", hours: "Mon-Fri: 9AM-6PM", amenities: "Terrace"),
            POPOSLocation(name: "160 Spear", address: "160 Spear Street, San Francisco, CA", description: "Well-landscaped outdoor alleyway off Spear Street featuring diverse grasses, trees, and a green wall. Includes ledges around green spaces for seating and movable chairs around tables. Food service available nearby.", imageName: "popos/160 Spear/160 Spear-1", distance: "0.3 mi", hours: "Open 24/7", amenities: "Garden"),
            POPOSLocation(name: "2 Folsom", address: "2 Folsom Street, San Francisco, CA", description: "Large urban garden plaza featuring diverse landscaping and art sculptures. The space includes several distinct seating areas with 76 seats total, creating multiple gathering spots throughout the plaza.", imageName: "popos/2 Folsom/2 Folsom-1", distance: "0.4 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Garden"),
            POPOSLocation(name: "201 Mission", address: "201 Mission St, San Francisco, CA 94105", description: "Urban garden with seating along building setback areas. This hidden space offers a quiet retreat with landscaping and seating that becomes visible as you approach the building entrance.", imageName: "popos/201 Mission/201 Mission-1", distance: "0.3 mi", hours: "Open 24/7", amenities: "Garden"),
            POPOSLocation(name: "201 Spear", address: "201 Spear Street, San Francisco, CA", description: "Plaza with seating along planters, offering views of the Embarcadero area. This space provides a convenient resting spot near the waterfront with linear seating integrated into the landscape design.", imageName: "popos/201 Spear/201 Spear-1", distance: "0.2 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Garden"),
            POPOSLocation(name: "222 Second", address: "222 Second Street, San Francisco, CA", description: "Enclosed greenhouse-style space with operable floor-to-ceiling windows and doors in the street-level lobby. Features warm wood walls, striking art, 63 movable chairs, 15 tables, and over 300 linear feet of seating. Includes café and Wi-Fi.", imageName: "popos/222 Second/222 Second-1", distance: "0.4 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Greenhouse"),
            POPOSLocation(name: "235 Main", address: "235 Main Street, San Francisco, CA", description: "Combined plaza and indoor park at the corner of 2nd and Clementina Streets. The urban garden features bamboo and street trees, while the indoor park includes bushes and interesting paving. Served by a café with various seating options.", imageName: "popos/235 Main/235 Main-1", distance: "0.3 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Plaza, Indoor"),
            POPOSLocation(name: "343 Sansome", address: "343 Sansome Street, San Francisco, CA", description: "Fifteenth-floor view terrace offering excellent views of surrounding buildings, streets, and San Francisco Bay. Features abundant flower planters, shading trees, interesting paving, art including a large sundial, and various seating types.", imageName: "popos/343 Sansome/343 Sansome-1", distance: "0.3 mi", hours: "Mon-Fri: 10AM-5PM", amenities: "Terrace, Seating"),
            POPOSLocation(name: "425 Market", address: "425 Market Street, San Francisco, CA", description: "Open plaza between buildings featuring 15 trees, 12 large planters with flowers, and bench seating. This urban garden provides a green oasis in the Financial District with 8 backed benches and 4 additional benches for comfortable seating.", imageName: "popos/425 Market/425 Market-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Garden"),
            POPOSLocation(name: "456 Montgomery", address: "456 Montgomery Street, San Francisco, CA", description: "Sunken plaza landscaped with flowers and small water fountains. Accessible via escalators, this elegant space features 72 feet of linear seating, 8 movable chairs, and 2 tables. The sunken design creates a sense of separation from street activity.", imageName: "popos/456 Montgomery/456 Montgomery-1", distance: "0.5 mi", hours: "Open 24/7", amenities: "Plaza"),
            POPOSLocation(name: "49 Stevenson", address: "49 Stevenson Street, San Francisco, CA", description: "Pedestrian walkway connecting Stevenson and Jessie Streets with small fountains and an art sculpture. Features marble paving, potted plants, and seating available during the day. The walkway includes planter boxes and water features.", imageName: "popos/49 Stevenson/49 Stevenson-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Walkway"),
            POPOSLocation(name: "50 Beale", address: "50 Beale Street, San Francisco, CA", description: "Large well-landscaped plaza with over 30 trees and large open planters that attract birds. Features 40 bench seats and over 100 linear feet of planter seating, offering multiple seating options throughout the space.", imageName: "popos/50 Beale/50 Beale-1", distance: "0.3 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Plaza"),
            POPOSLocation(name: "543 Howard", address: "543 Howard Street, San Francisco, CA", description: "Public space featuring seating areas and garden landscaping. This accessible space provides a comfortable environment for relaxation and gathering in the SOMA district.", imageName: "popos/543 Howard/543 Howard-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "55 Second", address: "55 Second Street, San Francisco, CA", description: "Large indoor park located inside a historic building with wooden floors, tables with chairs, and comfortable leather chairs on a carpeted section. Features large windows overlooking Stevenson Street, art on walls, and recreational games including giant Connect4, ping pong, and cornhole.", imageName: "popos/55 Second/55 Second-1", distance: "0.3 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Atrium"),
            POPOSLocation(name: "555 California", address: "555 California Street, San Francisco, CA", description: "Elevated urban garden along California Street featuring tall grasses, shrubs, and a central pool surrounded by plants. Includes 24 small wooden bench seats located at the elevated plaza's eastern edge, offering views of the surrounding area.", imageName: "popos/555 California/555 California-1", distance: "0.6 mi", hours: "Open 24/7", amenities: "Garden"),
            POPOSLocation(name: "555 Mission", address: "555 Mission Street, San Francisco, CA", description: "Large plaza featuring 9 trees, permeable gravel, and bushes. Includes 100 linear feet of bench seating and several distinct sitting areas with different styles of seating. The space features art and landscaping elements and is served by food service.", imageName: "popos/555 Mission/555 Mission-1", distance: "0.4 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Plaza"),
            POPOSLocation(name: "560 Mission", address: "560 Mission Street, San Francisco, CA", description: "Large plaza and indoor park featuring a sculpture in a pool of water, a large bamboo grove, and various forms of seating. Includes 64 movable chairs with 15 tables, 134 linear feet of ledge seating, and over 30 linear feet of bench seats. Served by a café.", imageName: "popos/560 Mission/560 Mission-1", distance: "0.4 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Plaza, Indoor"),
            POPOSLocation(name: "611 Folsom", address: "611 Folsom Street, San Francisco, CA", description: "Brick plaza with 7 trees and 6 bushes featuring interesting architectural elements and unconventional use of brick. Includes over 200 feet of deep brick ledge seating, artwork, and trees creating a unique urban environment.", imageName: "popos/611 Folsom/611 Folsom-1", distance: "0.5 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Plaza"),
            POPOSLocation(name: "71 Stevenson", address: "71 Stevenson Street, San Francisco, CA", description: "Pedestrian walkway connecting Stevenson and Jessie Streets with marble paving, potted plants, and a fountain. Features planter boxes and seating with tables outside the café. Multiple restaurants are located along this walkway.", imageName: "popos/71 Stevenson/71 Stevenson-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Walkway"),
            POPOSLocation(name: "Citigroup Center", address: "1 Sansome Street, San Francisco, CA", description: "Atrium built with marble and covered with glass, creating a greenhouse-like environment. Features ample seating at tables with movable chairs and is served by a café and deli. The space provides a bright, airy atmosphere in the Financial District.", imageName: "popos/Citigroup Center/Citigroup Center-1", distance: "0.3 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Atrium"),
            POPOSLocation(name: "Crocker Galleria", address: "50 Post Street, San Francisco, CA", description: "Third-floor sun terrace accessible via a dark hallway from the shopping center. Features 8 large planters with trees and shrubbery around edge planters, with 24 benches measuring 7 feet 8 inches. Food service available in the building below.", imageName: "popos/Crocker Galleria/Crocker Galleria-1", distance: "0.5 mi", hours: "Mon-Sat: 10AM-6PM", amenities: "Terrace"),
            POPOSLocation(name: "Ecker Square", address: "1 Market Street, San Francisco, CA", description: "Plaza located along Mission Street at One Market Plaza entrance. Features some planters with benches and serves as a gathering space near the waterfront. Restaurants and cafés are located within One Market Plaza, open during business hours.", imageName: "popos/Ecker Square/Ecker Square-1", distance: "0.2 mi", hours: "Open 24/7", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "Embarcadero Center", address: "1 Embarcadero Center, San Francisco, CA", description: "Pedestrian mall on ground and second levels along Commercial Street between Drumm and Sansome. Features trees, ferns, arbors, planters, fountains, artwork, and bench seating throughout. Accessible via elaborate staircase systems flanked by waterfalls.", imageName: "popos/Embarcadero Center/Embarcadero Center-1", distance: "0.3 mi", hours: "Open 24/7", amenities: "Walkway"),
            POPOSLocation(name: "Empire Park", address: "648 Commercial Street, San Francisco, CA", description: "Urban garden featuring a water fountain, lots of plants and shade, and a diversity of trees. Includes 15 chairs with tables, 8 bench seats in the park, and 8 along Commercial Street. Gate at sidewalk opens during daylight hours. Food service available along Commercial Street.", imageName: "popos/Empire Park/Empire Park-1", distance: "0.4 mi", hours: "Mon-Fri: 7AM-5:30PM", amenities: "Park"),
            POPOSLocation(name: "Foundry Square I", address: "150 Spear Street, San Francisco, CA", description: "One of three plazas at the intersection of 1st and Howard Streets forming Foundry Square. Features 8 trees, art sculptures, and seating near a café. Includes 20 linear seats and 24 movable chairs.", imageName: "popos/Foundry Square I/Foundry Square I-1", distance: "0.3 mi", hours: "Open 24/7", amenities: "Plaza"),
            POPOSLocation(name: "Foundry Square II", address: "150 Spear Street, San Francisco, CA", description: "One of three plazas at the 1st and Howard intersection forming Foundry Square. Features 8 trees, a sculpture, landscape elements, and seating near food services. Includes 44 movable chairs and 45 linear seats on planter box sides.", imageName: "popos/Foundry Square II/Foundry Square II-1", distance: "0.3 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Plaza"),
            POPOSLocation(name: "Foundry Square III", address: "150 Spear Street, San Francisco, CA", description: "One of three plazas at the 1st and Howard intersection forming Foundry Square. Features 8 trees, palm planters, 44 linear feet of seating on ledges, 21 seats on planter boxes, 7 tables with 28 chairs, and a sculpture. Served by food service.", imageName: "popos/Foundry Square III/Foundry Square III-1", distance: "0.3 mi", hours: "Open 24/7", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "Foundry Square IV", address: "150 Spear Street, San Francisco, CA", description: "Indoor park and outdoor plaza near the main building entrance. Features 8 trees, art garden, seating with 25 movable seats, 6 tables, and 47 linear bench seats. Includes a café area with Wi-Fi and restrooms.", imageName: "popos/Foundry Square IV/Foundry Square IV-1", distance: "0.3 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "Golden Gate University", address: "536 Mission Street, San Francisco, CA", description: "Concrete seating stretches along the passage connecting the recessed entrance of Golden Gate University to the sidewalk on Mission Street. Features over 200 feet of linear bench seating, providing a simple but functional public space.", imageName: "popos/Golden Gate University/Golden Gate University-1", distance: "0.4 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Seating"),
            POPOSLocation(name: "Marathon Plaza", address: "303 Second Street, San Francisco, CA", description: "Large triangular urban garden facing Second Street with a water feature, lush landscaping including real grass lawns and planters, and ample seating. Features 33 tables with 66 movable chairs and over 200 feet of bench seating. Deli and restaurant open to the park provide food and additional seating.", imageName: "popos/Marathon Plaza/Marathon Plaza-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Garden"),
            POPOSLocation(name: "Market Center", address: "555 Market Street, San Francisco, CA", description: "Large plaza featuring 9 trees, permeable gravel, and bushes. Includes 100 linear feet of bench seating and several distinct sitting areas with different styles of seating. The space features art and landscaping elements and is served by food service.", imageName: "popos/Market Center/Market Center-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "Millenium Tower Atrium", address: "301 Mission Street, San Francisco, CA", description: "Atrium and plaza featuring extensive artwork, 4 trees with lights, 10 medium plants, and various types of seating with tables. Includes 41 movable chairs and 24 linear seats. Served by a bar and restaurant on the premises with high windows overhead.", imageName: "popos/Millenium Tower Atrium/Millenium Tower Atrium-1", distance: "0.3 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Atrium, Plaza"),
            POPOSLocation(name: "One Bush Plaza", address: "1 Bush Street, San Francisco, CA", description: "Sunken urban garden featuring willow trees, plantings, and interesting architectural design. Includes a water fountain and is accessed via stairs from Bush Street and curved walkways from Market Street. The sunken design creates a sense of separation from street activity.", imageName: "popos/One Bush Plaza/One Bush Plaza-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "One Kearny", address: "1 Kearny Street, San Francisco, CA", description: "Eleventh-floor rooftop terrace with extensive views of Market Street and rooftop architecture of nearby buildings. Features hedges and other types of plants, 10 six-foot benches with approximately 20 linear seats. Accessible via elevator after signing in at the lobby.", imageName: "popos/One Kearny/One Kearny-1", distance: "0.4 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "Shaw Alley", address: "555 Mission Street, San Francisco, CA", description: "Large plaza featuring 9 trees, permeable gravel, and bushes. Includes 100 linear feet of bench seating and several distinct sitting areas with different styles of seating. The space features art and landscaping elements and is served by food service.", imageName: "popos/Shaw Alley/Shaw Alley-1", distance: "0.4 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "Sky Terrace", address: "201 Mission Street, San Francisco, CA", description: "Urban garden with seating along building setback areas. This hidden space offers a quiet retreat with landscaping and seating that becomes visible as you approach the building entrance.", imageName: "popos/Sky Terrace/Sky Terrace-1", distance: "0.3 mi", hours: "Mon-Fri: 9AM-5PM", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "The Clancy", address: "299 2nd Street, San Francisco, CA", description: "Marriott Courtyard featuring multiple spaces including snippets with street trees, planter boxes with bushes and flowers, and an interior courtyard. Includes benches along sidewalk setbacks and a below-grade snippet with stair entry. Café service available.", imageName: "popos/The Clancy/The Clancy-1", distance: "0.4 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "Transamerica Redwood Park", address: "600 Montgomery Street, San Francisco, CA", description: "Extensively landscaped urban park at the foot of the Transamerica Pyramid featuring many redwood trees, diverse ground cover, flowers, and shrubs. Includes a tall water fountain, sculptures, and ample seating with over 100 linear feet of seating on boxes and room for 30+ on steps. Multiple smaller spaces are defined within the park.", imageName: "popos/Transamerica Redwood Park/Transamerica Redwood Park-1", distance: "0.4 mi", hours: "Mon-Fri: 7AM-5:30PM", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "Daggett Park", address: "1000 16th Street, San Francisco, CA", description: "Vibrant 0.88-acre public park in San Francisco's Showplace Square area. Features a large central lawn, fenced dog park, and unique sculptural play elements. Home to 'Shadow Kingdom,' a public art installation by Adriane Colburn featuring five stainless steel panels that form the shape of a California grizzly bear.", imageName: "popos/Dagget Park/Daggett Park-1", distance: "0.6 mi", hours: "8AM-10PM", type: "Park", amenities: "Dog Park, Art, Seating, Good for kids", accessibility: "Wheelchair accessible entrance, Wheelchair accessible parking lot", rating: 4.4, reviewCount: 46),

            // MARK: - POPOS without bundled imagery
            // These render the "Photo Coming Soon" placeholder until photographed and added to the bundle.
            POPOSLocation(name: "77 Van Ness", address: "77 Van Ness Ave, San Francisco, CA", description: "Front lobby indoor park with tables, chairs, and a featured sculpture. Three tables with nine movable chairs make this a quick stop near Civic Center.", imageName: POPOSLocation.placeholderImageName, distance: "0.6 mi", hours: "Mon-Fri: 8AM-6PM", type: "Indoor Park", latitude: 37.77613, longitude: -122.41971, amenities: "Indoor, Seating, Art, Restrooms", foodService: "No", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "345 California", address: "345 California St, San Francisco, CA", description: "Large plaza fronting California Street, with two snippets on the east and west sides connected by an interior walkway. Served by a sandwich shop and café, with planters, trees, and ample chairs and tables.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.79306, longitude: -122.40046, amenities: "Plaza, Seating, Food", foodService: "Sandwich shop and café", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "250 Howard", address: "250 Howard St, San Francisco, CA", description: "Urban park currently under construction. Check back for landscaping, seating, and amenity details once the space opens.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Under Construction", type: "Urban Park", latitude: 37.790744, longitude: -122.394009, amenities: "Restrooms"),
            POPOSLocation(name: "333 Market", address: "333 Market St, San Francisco, CA", description: "Open plaza with one large tree, shrub planters, and 105 feet of linear seating along the edge. Minimal seating but a useful pause point on Market Street.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.79175429, longitude: -122.39779067, amenities: "Plaza, Food, Restrooms", foodService: "Yes", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "199 Fremont", address: "199 Fremont St, San Francisco, CA", description: "Large urban garden with extensive rock landscaping and artwork. Two adjoined areas — one served by food service — feature 15 trees, large planters, and boulders, with rock planter-box seating throughout.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Open 24/7", type: "Urban Garden", latitude: 37.78967, longitude: -122.39491, amenities: "Garden, Seating, Food, Restrooms", foodService: "Café", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "211 Main", address: "211 Main St, San Francisco, CA", description: "Open plaza with two benches, shrubs, some trees, and a gated children's play area connecting through to Spear Street. About 50 feet of linear seating.", imageName: POPOSLocation.placeholderImageName, distance: "0.3 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.7903972, longitude: -122.39288583, amenities: "Plaza, Restrooms", foodService: "No", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "Commercial Street", address: "235 Pine St, San Francisco, CA", description: "Linear pedestrian park along Commercial Street between Montgomery and Sansome. Features street trees, planters, eight permanent public seats, and many cafés and restaurants — with extra lunchtime seating provided by adjacent businesses.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Open 24/7", type: "Walkway", latitude: 37.79439, longitude: -122.40228, amenities: "Walkway, Seating, Food", foodService: "Yes", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "120 Howard", address: "120 Howard St, San Francisco, CA", description: "Interior courtyard between two buildings with plants running the length of the snippet, served by an espresso cart. A quiet pocket between blocks.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Mon-Fri: 8AM-6PM", type: "Garden", latitude: 37.79107, longitude: -122.39305, amenities: "Garden, Food, Restrooms", foodService: "Cart", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "Rincon Center", address: "121 Spear St, San Francisco, CA", description: "Large indoor courtyard between Rincon Center 1 and 2. Several art sculptures, multiple seating types, decomposed granite paving, trees in the corners, and a café. Seventy-eight seats on benches and chairs, plus additional café seating.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Mon-Fri: 8AM-6PM", type: "Indoor Park", latitude: 37.79208, longitude: -122.39259, amenities: "Indoor, Seating, Art, Food, Restrooms", foodService: "Café", restrooms: "Yes", accessibility: "Indirect"),
            POPOSLocation(name: "525 Market", address: "525 Market St, San Francisco, CA", description: "Two-level open space with granite-wall water fountains at sidewalk level and a landscaped second level with terraced steps, turf, planter ledges, and movable chairs. A green wall and abundant street trees define the edges.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Urban Garden", latitude: 37.79034281, longitude: -122.3997369, amenities: "Garden, Seating, Food, Art", foodService: "Yes", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "600 California", address: "600 California St, San Francisco, CA", description: "Shady snippet on the northwest side of the building, accessed up the stairs from California Street through an artistic gateway. Features sculptural art and adjoins the open space of the adjacent building.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Open 24/7", type: "Snippet", latitude: 37.79277, longitude: -122.40487, amenities: "Seating, Food, Art, Restrooms", foodService: "Café", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "200 California", address: "200 California St, San Francisco, CA", description: "Pedestrian seating area on a widened sidewalk in front of the building. Linear bench-style seating doubles as a planter box, and a small public sculpture sits next to the planter.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Walkway", latitude: 37.79347, longitude: -122.39889, amenities: "Walkway, Seating, Art", foodService: "No", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "Trinity Alley", address: "333 Bush St, San Francisco, CA", description: "Pedestrian alleyway with a living plant wall, trees, tall grasses, and around 50 linear seats with movable tables. Lined with restaurants on either side.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Walkway", latitude: 37.790618, longitude: -122.402717, amenities: "Walkway, Seating, Food, Restrooms", foodService: "Yes", restrooms: "No", accessibility: "Very Direct"),
            POPOSLocation(name: "25 Jessie", address: "25 Jessie St, San Francisco, CA", description: "Urban garden combining a tall art piece with a water feature. Seating runs along the ledges of the raised water feature, with elevated planters and tall trees that draw the eye upward.", imageName: POPOSLocation.placeholderImageName, distance: "0.3 mi", hours: "Open 24/7", type: "Urban Garden", latitude: 37.78961221, longitude: -122.39879604, amenities: "Garden, Seating, Art", accessibility: "Slightly Indirect"),
            POPOSLocation(name: "301 Howard", address: "301 Howard St, San Francisco, CA", description: "Compact landscaped seating area kitty-corner to 301 Howard.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Urban Garden", latitude: 37.78968512, longitude: -122.39426674, amenities: "Garden, Seating"),
            POPOSLocation(name: "444 Market", address: "444 Market St, San Francisco, CA", description: "Plaza with trees that define the space and primarily hard paving underfoot. Includes 8 movable chairs, 4 tables, 7 linear seats attached to tables, around 50 feet of statue-ledge seating, and a solar charging station.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.79167436, longitude: -122.39868154, amenities: "Plaza, Seating, Food, Art, Solar Charging", foodService: "Yes", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "180 Howard", address: "180 Howard St, San Francisco, CA", description: "Cul-de-sac walkway with benches at the end, trees, and a wall of planters with tall grass. About 12 linear seats.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Mon-Fri: 8AM-6PM", type: "Walkway", latitude: 37.79073351, longitude: -122.39221925, amenities: "Walkway, Seating, Food, Restrooms", foodService: "Yes", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "595 Market", address: "595 Market St, San Francisco, CA", description: "Voluntary POPOS at 2nd Street and Stevenson. Most of the space is occupied by a restaurant's private seating; public seating is limited to the steps.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.78900186, longitude: -122.40072729, amenities: "Plaza, Food", foodService: "Yes", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "221 Main", address: "221 Main St, San Francisco, CA", description: "Open plaza with succulents and grasses, planters, and 24 feet of linear seating.", imageName: POPOSLocation.placeholderImageName, distance: "0.3 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.79015362, longitude: -122.39254577, amenities: "Plaza, Seating, Restrooms", foodService: "No", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "50 California", address: "50 California St, San Francisco, CA", description: "Plaza and wrap-around walkway with seating along planters. Good tree cover, 14 movable chairs, 117 linear feet of bench, plus another 30 feet on the other side of the building. Starbucks on premises.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Open 24/7", type: "Snippet", latitude: 37.79380746, longitude: -122.39753052, amenities: "Plaza, Seating, Food, Art", foodService: "Starbucks", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "1 California", address: "1 California St, San Francisco, CA", description: "Wrap-around plaza area with seating near food services. Twelve tables with 46 fixed chairs, 38 linear feet of seating, and two cafés on the premises.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Open 24/7", type: "Snippet", latitude: 37.79335343, longitude: -122.39728414, amenities: "Plaza, Seating, Food", foodService: "Two cafés", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "77 Beale", address: "77 Beale St, San Francisco, CA", description: "Plaza with 20+ planter trees, open planters, a waterfall feature, and 200+ linear feet of planter seating at varying heights. Landscaping draws birds.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.79173693, longitude: -122.39622554, amenities: "Plaza, Seating", foodService: "No", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "1 Post", address: "1 Post St, San Francisco, CA", description: "Snippets surrounding the hexagonal fence of the Montgomery BART Station sunken plaza. Concrete steps with some planter boxes.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Open 24/7", type: "Snippet", latitude: 37.78862256, longitude: -122.40264635, amenities: "Seating"),
            POPOSLocation(name: "555 Market", address: "555 Market St, San Francisco, CA", description: "Extensive landscaping and water features tucked between two high-rises. Diverse plants and grasses with sculptural water elements; seating here is reserved for employees.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Urban Garden", latitude: 37.78975722, longitude: -122.4001579, amenities: "Garden, Art, Restrooms", foodService: "No", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "650 California", address: "650 California St, San Francisco, CA", description: "Open space elevated with the street slope. A large art piece marks one entrance from California Street; seating runs along the ledges of planter boxes wrapping the building.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.79305037, longitude: -122.40520017, amenities: "Plaza, Seating, Restrooms, Art", foodService: "No", restrooms: "Yes", accessibility: "Indirect"),
            POPOSLocation(name: "Hampton Inn", address: "942 Mission St, San Francisco, CA", description: "Rooftop sun and view terrace with 360-degree city views. Six benches with capacity for 74 people, four tables, and six planters. Accessible by elevator after checking in at the front desk.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Mon-Fri: 10AM-5PM", type: "Terrace", latitude: 37.78219483, longitude: -122.407839, amenities: "Terrace, Seating, Restrooms", foodService: "No", restrooms: "Yes", accessibility: "Indirect"),
            POPOSLocation(name: "181 Fremont", address: "181 Fremont St, San Francisco, CA", description: "Indoor park with two trees along the wall, interesting paving, and around 20 movable seats around six tables. Mix of high stools, lounge chairs, and coffee tables. Andytown Coffee on premises and a sculpture outside. Reachable through the lobby to the 7th floor or directly from Salesforce Park.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Mon-Fri: 8AM-6PM", type: "Indoor Park", latitude: 37.789785, longitude: -122.395367, amenities: "Indoor, Seating, Food, Art, Restrooms", foodService: "Andytown Coffee", restrooms: "Yes", accessibility: "Indirect"),
            POPOSLocation(name: "350 Bush", address: "350 Bush St, San Francisco, CA", description: "Connected POPOS with three components: an indoor park at 350 Bush, snippets at 465 Pine, and a view terrace at St. Mary's Square (500 Pine). Planters, indoor seating, and outdoor tables and chairs across all three spaces.", imageName: POPOSLocation.placeholderImageName, distance: "0.6 mi", hours: "Mon-Fri: 7AM-6PM", type: "Indoor Park", latitude: 37.7911099, longitude: -122.40337084, amenities: "Indoor, Garden, Terrace, Seating, Restrooms", foodService: "No", restrooms: "Yes", accessibility: "Direct")
        ]
        
        self.allLocations = applyCoordinatesToLocations(baseLocations)
    }
}

// MARK: - Location Manager

class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var location: CLLocation?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        authorizationStatus = manager.authorizationStatus
    }
    
    func requestLocationPermission() {
        manager.requestWhenInUseAuthorization()
    }
    
    func requestLocation() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            break
        @unknown default:
            break
        }
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        location = locations.first
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Silently handle location errors
    }
}

// MARK: - Distance Calculation

func calculateDistance(from userLocation: CLLocation?, to location: POPOSLocation) -> Double? {
    guard let userLocation = userLocation,
          let lat = location.latitude,
          let lon = location.longitude else {
        return nil
    }
    let locationCoord = CLLocation(latitude: lat, longitude: lon)
    return userLocation.distance(from: locationCoord)
}

func formatDistance(_ meters: Double) -> String {
    let miles = meters / 1609.34
    if miles < 0.1 {
        return String(format: "%.0f ft", meters * 3.28084)
    } else {
        return String(format: "%.1f mi", miles)
    }
}

// MARK: - Location Row View

struct LocationRowView: View {
    let location: POPOSLocation
    let distance: String?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(location.name)
                .font(.headline)
                .foregroundColor(.primary)
                .lineLimit(1)
            
            if let distance = distance {
                HStack(spacing: 4) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Text(distance)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            } else {
                Text(location.address)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            
            Text(location.hours)
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Weekly Hours View

struct WeeklyHoursView: View {
    let location: POPOSLocation
    let dayHours: [String: String]
    @Environment(\.dismiss) private var dismiss
    
    private var currentDayIndex: Int {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: Date())
        // weekday: 1 = Sunday, 2 = Monday, ..., 7 = Saturday
        // dayNames index: 0 = Sunday, 1 = Monday, ..., 6 = Saturday
        return weekday - 1
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text(location.name)
                        .font(.headline)
                        .fontWeight(.bold)
                        .padding(.bottom, 4)
                    
                    let dayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
                    
                    ForEach(Array(dayNames.enumerated()), id: \.element) { index, day in
                        let isCurrentDay = index == currentDayIndex
                        
                        HStack {
                            Text(day)
                                .font(.caption)
                                .fontWeight(isCurrentDay ? .bold : .semibold)
                                .frame(width: 80, alignment: .leading)
                            
                            Spacer()
                            
                            Text(dayHours[day] ?? "Closed")
                                .font(.caption2)
                                .foregroundColor(isCurrentDay ? .primary : .secondary)
                                .fontWeight(isCurrentDay ? .semibold : .regular)
                        }
                        .padding(.vertical, 4)
                        .padding(.horizontal, 4)
                        .background(isCurrentDay ? Color.blue.opacity(0.15) : Color.clear)
                        .cornerRadius(4)
                    }
                }
                .padding()
            }
            .navigationTitle("Hours")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Done")
                }
            }
        }
    }
}

// MARK: - Location Detail View

struct LocationDetailView: View {
    let location: POPOSLocation
    @State private var loadedImage: UIImage?
    @StateObject private var locationManager = LocationManager()
    @Environment(\.openURL) private var openURL
    @State private var showWeeklyHours = false
    @State private var isSendingToPhone = false
    @State private var phoneHandoffResult: PhoneHandoffResult?
    
    private var phoneHandoffTitle: String {
        if isSendingToPhone { return "Sending…" }
        switch phoneHandoffResult {
        case .delivered: return "Sent to iPhone"
        case .queued: return "Will send when iPhone connects"
        case .unavailable: return "iPhone not connected"
        case nil: return "Send to iPhone"
        }
    }
    
    private var phoneHandoffIcon: String {
        switch phoneHandoffResult {
        case .delivered, .queued: return "checkmark.circle.fill"
        case .unavailable: return "exclamationmark.iphone"
        case nil: return "iphone"
        }
    }
    
    private var is24Hours: Bool {
        let hoursLower = location.hours.lowercased()
        return hoursLower.contains("24/7") || hoursLower.contains("open at all times") || hoursLower.contains("open 24/7")
    }
    
    private var isCurrentlyOpen: Bool {
        if is24Hours {
            return true
        }
        
        let calendar = Calendar.current
        let now = Date()
        let currentHour = calendar.component(.hour, from: now)
        let currentMinute = calendar.component(.minute, from: now)
        let currentTime = currentHour * 60 + currentMinute
        
        if let regex = try? NSRegularExpression(pattern: #"([A-Za-z]+)-([A-Za-z]+):\s*([\d:APM\s-]+)"#, options: .caseInsensitive),
           let match = regex.firstMatch(in: location.hours, range: NSRange(location.hours.startIndex..., in: location.hours)) {
            let timeStr = String(location.hours[Range(match.range(at: 3), in: location.hours)!]).trimmingCharacters(in: .whitespaces)
            
            if let timeRange = parseTimeRange(timeStr) {
                return currentTime >= timeRange.start && currentTime <= timeRange.end
            }
        }
        
        return false
    }
    
    private func parseTimeRange(_ timeStr: String) -> (start: Int, end: Int)? {
        let pattern = #"(\d{1,2}):?(\d{2})?\s*(AM|PM)\s*-\s*(\d{1,2}):?(\d{2})?\s*(AM|PM)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: timeStr, range: NSRange(timeStr.startIndex..., in: timeStr)) else {
            return nil
        }
        
        let startHourStr = String(timeStr[Range(match.range(at: 1), in: timeStr)!])
        let startMinStr = match.range(at: 2).location != NSNotFound ? String(timeStr[Range(match.range(at: 2), in: timeStr)!]) : "0"
        let startPeriod = String(timeStr[Range(match.range(at: 3), in: timeStr)!]).uppercased()
        
        let endHourStr = String(timeStr[Range(match.range(at: 4), in: timeStr)!])
        let endMinStr = match.range(at: 5).location != NSNotFound ? String(timeStr[Range(match.range(at: 5), in: timeStr)!]) : "0"
        let endPeriod = String(timeStr[Range(match.range(at: 6), in: timeStr)!]).uppercased()
        
        guard let startHour = Int(startHourStr),
              let startMin = Int(startMinStr),
              let endHour = Int(endHourStr),
              let endMin = Int(endMinStr) else {
            return nil
        }
        
        var startMinutes = startHour % 12 * 60 + startMin
        if startPeriod == "PM" && startHour != 12 {
            startMinutes += 12 * 60
        }
        if startPeriod == "AM" && startHour == 12 {
            startMinutes = startMin
        }
        
        var endMinutes = endHour % 12 * 60 + endMin
        if endPeriod == "PM" && endHour != 12 {
            endMinutes += 12 * 60
        }
        if endPeriod == "AM" && endHour == 12 {
            endMinutes = endMin
        }
        
        return (startMinutes, endMinutes)
    }
    
    // Parse hours into day-by-day breakdown (same logic as phone version)
    private func parseHoursByDay() -> [String: String] {
        let hours = location.hours
        var dayHours: [String: String] = [:]
        
        let dayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        
        // If it's 24/7, set all days to 24/7
        if is24Hours {
            for day in dayNames {
                dayHours[day] = "Open 24/7"
            }
            return dayHours
        }
        
        // Initialize all days as "Closed"
        for day in dayNames {
            dayHours[day] = "Closed"
        }
        
        let dayMap: [String: Int] = [
            "sun": 0, "sunday": 0,
            "mon": 1, "monday": 1, "m": 1,
            "tue": 2, "tuesday": 2, "t": 2,
            "wed": 3, "wednesday": 3, "w": 3,
            "thu": 4, "thursday": 4, "th": 4, "r": 4,
            "fri": 5, "friday": 5, "f": 5,
            "sat": 6, "saturday": 6, "s": 6
        ]
        
        var parsedRange: ClosedRange<Int>? = nil
        var timeString: String = ""
        
        // Try pattern: "Mon-Fri: 8AM-6PM" or "Monday-Friday: 8AM-6PM"
        if let regex = try? NSRegularExpression(pattern: #"([A-Za-z]+)-([A-Za-z]+):\s*([\d:APM\s-]+)"#, options: .caseInsensitive),
           let match = regex.firstMatch(in: hours, range: NSRange(hours.startIndex..., in: hours)) {
            let startDay = String(hours[Range(match.range(at: 1), in: hours)!]).lowercased()
            let endDay = String(hours[Range(match.range(at: 2), in: hours)!]).lowercased()
            timeString = String(hours[Range(match.range(at: 3), in: hours)!]).trimmingCharacters(in: .whitespaces)
            
            if let startIndex = dayMap[startDay], let endIndex = dayMap[endDay] {
                parsedRange = startIndex...endIndex
            }
        }
        // Try pattern: "8AM - 6PM, M-F" or "8AM-6PM, M-F"
        else if let regex = try? NSRegularExpression(pattern: #"([\d:APM\s-]+),\s*([A-Za-z]+)-([A-Za-z]+)"#, options: .caseInsensitive),
                let match = regex.firstMatch(in: hours, range: NSRange(hours.startIndex..., in: hours)) {
            timeString = String(hours[Range(match.range(at: 1), in: hours)!]).trimmingCharacters(in: .whitespaces)
            let startDay = String(hours[Range(match.range(at: 2), in: hours)!]).lowercased()
            let endDay = String(hours[Range(match.range(at: 3), in: hours)!]).lowercased()
            
            if let startIndex = dayMap[startDay], let endIndex = dayMap[endDay] {
                parsedRange = startIndex...endIndex
            }
        }
        // Try pattern: "8AM-6PM M-F" or "10AM-5PM, M-F"
        else if let regex = try? NSRegularExpression(pattern: #"([\d:APM\s-]+)\s+([A-Za-z]+)-([A-Za-z]+)"#, options: .caseInsensitive),
                let match = regex.firstMatch(in: hours, range: NSRange(hours.startIndex..., in: hours)) {
            timeString = String(hours[Range(match.range(at: 1), in: hours)!]).trimmingCharacters(in: .whitespaces)
            let startDay = String(hours[Range(match.range(at: 2), in: hours)!]).lowercased()
            let endDay = String(hours[Range(match.range(at: 3), in: hours)!]).lowercased()
            
            if let startIndex = dayMap[startDay], let endIndex = dayMap[endDay] {
                parsedRange = startIndex...endIndex
            }
        }
        
        // If we successfully parsed a range, set those days to the time, others remain "Closed"
        if let range = parsedRange, !timeString.isEmpty {
            for i in range {
                dayHours[dayNames[i]] = timeString
            }
        } else {
            // If we couldn't parse, show the original hours for all days
            for day in dayNames {
                dayHours[day] = hours
            }
        }
        
        return dayHours
    }
    
    private func findImagePath(imageName: String) -> String? {
        // Extract location name from imageName (e.g., "popos/100 First/100 First-1" -> "100 First")
        let components = imageName.split(separator: "/")
        var locationName: String
        var actualFilename: String?
        
        if components.count >= 2 {
            // Get the folder name (second to last component)
            locationName = String(components[components.count - 2])
            // Get the actual filename (last component) - may differ from folder name
            actualFilename = String(components.last!)
        } else {
            // Fallback: try to extract from filename
            let filename = String(components.last!)
            locationName = filename.replacingOccurrences(of: "-1", with: "").replacingOccurrences(of: "-\\d+$", with: "", options: .regularExpression)
            actualFilename = filename
        }
        
        // Try watchos-images folder first (new location)
        // Method 1: With directory structure, try actual filename first (handles cases like "Dagget Park" folder with "Daggett Park-1" file)
        if let filename = actualFilename {
            if let path = Bundle.main.path(forResource: filename, ofType: "jpg", inDirectory: "watchos-images/\(locationName)") {
                return path
            }
            if let path = Bundle.main.path(forResource: filename, ofType: "jpeg", inDirectory: "watchos-images/\(locationName)") {
                return path
            }
        }
        
        // Method 1b: With directory structure, try folder-based name
        if let path = Bundle.main.path(forResource: "\(locationName)-1", ofType: "jpg", inDirectory: "watchos-images/\(locationName)") {
            return path
        }
        if let path = Bundle.main.path(forResource: "\(locationName)-1", ofType: "jpeg", inDirectory: "watchos-images/\(locationName)") {
            return path
        }
        
        // Method 2: Try with watchos-images prefix (in case structure is flattened)
        if let filename = actualFilename {
            if let path = Bundle.main.path(forResource: "watchos-images/\(locationName)/\(filename)", ofType: "jpg") {
                return path
            }
            if let path = Bundle.main.path(forResource: "watchos-images/\(locationName)/\(filename)", ofType: "jpeg") {
                return path
            }
        }
        if let path = Bundle.main.path(forResource: "watchos-images/\(locationName)/\(locationName)-1", ofType: "jpg") {
            return path
        }
        if let path = Bundle.main.path(forResource: "watchos-images/\(locationName)/\(locationName)-1", ofType: "jpeg") {
            return path
        }
        
        // Method 3: Just the filename in watchos-images directory
        if let filename = actualFilename {
            if let path = Bundle.main.path(forResource: filename, ofType: "jpg", inDirectory: "watchos-images") {
                return path
            }
            if let path = Bundle.main.path(forResource: filename, ofType: "jpeg", inDirectory: "watchos-images") {
                return path
            }
        }
        if let path = Bundle.main.path(forResource: "\(locationName)-1", ofType: "jpg", inDirectory: "watchos-images") {
            return path
        }
        if let path = Bundle.main.path(forResource: "\(locationName)-1", ofType: "jpeg", inDirectory: "watchos-images") {
            return path
        }
        
        // Fallback: try original paths
        let filename = String(components.last!)
        
        if components.count >= 2 {
            let directory = components.dropLast().joined(separator: "/")
            if let path = Bundle.main.path(forResource: filename, ofType: "jpg", inDirectory: directory) {
                return path
            }
            if let path = Bundle.main.path(forResource: filename, ofType: "jpeg", inDirectory: directory) {
                return path
            }
        }
        
        if let path = Bundle.main.path(forResource: "assets/\(imageName)", ofType: "jpg") {
            return path
        }
        if let path = Bundle.main.path(forResource: "assets/\(imageName)", ofType: "jpeg") {
            return path
        }
        
        if let path = Bundle.main.path(forResource: filename, ofType: "jpg") {
            return path
        }
        if let path = Bundle.main.path(forResource: filename, ofType: "jpeg") {
            return path
        }
        
        return nil
    }
    
    private func loadImage() {
        // Locations without bundled imagery render the "Photo Coming Soon" placeholder.
        guard location.hasBundledImage else { return }

        DispatchQueue.global(qos: .userInitiated).async {
            // Use the original imageName directly - findImagePath will handle extracting
            // both the folder name and actual filename correctly
            if let path = findImagePath(imageName: location.imageName),
               let image = UIImage(contentsOfFile: path) {
                // Resize for watch (smaller size to save memory)
                let maxWidth: CGFloat = 300
                let scale = min(1.0, maxWidth / image.size.width)
                let newSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
                
                UIGraphicsBeginImageContextWithOptions(newSize, false, 0.0)
                image.draw(in: CGRect(origin: .zero, size: newSize))
                let resizedImage = UIGraphicsGetImageFromCurrentImageContext()
                UIGraphicsEndImageContext()
                
                DispatchQueue.main.async {
                    self.loadedImage = resizedImage
                }
            }
        }
    }
    
    func getDistanceString() -> String? {
        guard let userLocation = locationManager.location else { return nil }
        guard let distance = calculateDistance(from: userLocation, to: location) else { return nil }
        return formatDistance(distance)
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    // Image — placeholder card for "coming soon" locations,
                    // resolved photo otherwise, or hidden while loading / on failure.
                    if !location.hasBundledImage {
                        LocationImagePlaceholderView()
                            .frame(height: 120)
                            .clipped()
                            .cornerRadius(8)
                    } else if let image = loadedImage {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(height: 120)
                            .clipped()
                            .cornerRadius(8)
                    }
                    // If we have a real photo target but it hasn't loaded yet,
                    // hide the slot (keeps the existing clean look on slow loads).
                    
                    // Name
                    Text(location.name)
                        .font(.headline)
                        .fontWeight(.bold)
                    
                    // Address
                    Text(location.address)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    // Status
                    HStack(spacing: 4) {
                        Image(systemName: "clock.fill")
                            .font(.caption2)
                        Text(is24Hours ? "Open 24/7" : (isCurrentlyOpen ? "Open Now" : "Closed"))
                            .font(.caption)
                    }
                    .foregroundColor(isCurrentlyOpen || is24Hours ? .green : .red)
                    
                    // Distance
                    if let distance = getDistanceString() {
                        HStack(spacing: 4) {
                            Image(systemName: "mappin.circle.fill")
                                .font(.caption2)
                            Text(distance)
                                .font(.caption)
                        }
                        .foregroundColor(.secondary)
                    }
                    
                    // Hours - Tappable with chevron (only if not 24/7)
                    if is24Hours {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Hours")
                                .font(.caption)
                                .fontWeight(.semibold)
                            Text(location.hours)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .padding(.top, 4)
                    } else {
                        Button(action: {
                            showWeeklyHours = true
                        }) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("Hours")
                                        .font(.caption)
                                        .fontWeight(.semibold)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption2)
                                        .foregroundColor(.blue)
                                }
                                Text(location.hours)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 4)
                    }
                    
                    // Description
                    if let description = location.fullDescription ?? (location.description.isEmpty ? nil : location.description) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("About")
                                .font(.caption)
                                .fontWeight(.semibold)
                            Text(description)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .padding(.top, 4)
                    }
                    
                    // Amenities
                    let hasAmenities = (location.type != nil && !location.type!.isEmpty) ||
                                     (location.amenities != nil && !location.amenities!.isEmpty) ||
                                     (location.foodService != nil && !location.foodService!.isEmpty && location.foodService!.lowercased() != "no") ||
                                     (location.restrooms != nil && !location.restrooms!.isEmpty && location.restrooms!.lowercased() != "no") ||
                                     (location.accessibility != nil && !location.accessibility!.isEmpty)
                    
                    if hasAmenities {
                        let amenityTexts: [String] = {
                            var texts: [String] = []
                            if let type = location.type, !type.isEmpty {
                                texts.append(type)
                            }
                            if let amenities = location.amenities, !amenities.isEmpty {
                                texts.append(amenities)
                            }
                            if let food = location.foodService, !food.isEmpty && food.lowercased() != "no" {
                                texts.append("Food: \(food)")
                            }
                            if let restrooms = location.restrooms, !restrooms.isEmpty && restrooms.lowercased() != "no" {
                                texts.append("Restrooms")
                            }
                            if let accessibility = location.accessibility, !accessibility.isEmpty {
                                texts.append("Accessible")
                            }
                            return texts
                        }()
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Amenities")
                                .font(.caption)
                                .fontWeight(.semibold)
                            
                            Text(amenityTexts.joined(separator: " • "))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .padding(.top, 4)
                    }
                }
                .padding()
                
                // Open in Maps Button
                if location.latitude != nil && location.longitude != nil {
                    Button(action: {
                        openInMaps()
                    }) {
                        HStack {
                            Image(systemName: "map.fill")
                            Text("Open in Maps")
                        }
                        .font(.caption)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                    }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                }
                
                // Send to iPhone Button
                Button(action: {
                    sendToPhone()
                }) {
                    HStack {
                        Image(systemName: phoneHandoffIcon)
                        Text(phoneHandoffTitle)
                    }
                    .font(.caption)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
                .disabled(isSendingToPhone)
            }
        }
        .navigationTitle(location.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            loadImage()
        }
        .sheet(isPresented: $showWeeklyHours) {
            WeeklyHoursView(location: location, dayHours: parseHoursByDay())
        }
    }
    
    private func sendToPhone() {
        isSendingToPhone = true
        WatchConnectivityManager.shared.sendLocationToPhone(location) { result in
            isSendingToPhone = false
            phoneHandoffResult = result
            WKInterfaceDevice.current().play(result == .unavailable ? .failure : .success)
        }
    }
    
    private func openInMaps() {
        guard let lat = location.latitude,
              let lon = location.longitude else {
            // Fallback to address if no coordinates
            let encodedAddress = location.address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            if let url = URL(string: "http://maps.apple.com/?q=\(encodedAddress)") {
                openURL(url)
            }
            return
        }
        
        // Create Apple Maps URL with coordinates
        let encodedName = location.name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let url = URL(string: "http://maps.apple.com/?ll=\(lat),\(lon)&q=\(encodedName)") {
            openURL(url)
        }
    }
}


// MARK: - Filter Sheet

struct FilterSheet: View {
    @Binding var sortOption: SortOption
    @Binding var areaFilter: AreaFilter
    @Binding var showOpenNowOnly: Bool
    @Binding var photoFilter: PhotoFilter
    @ObservedObject var locationManager: LocationManager
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            List {
                // Sort Section
                Section(header: Text("Sort By")) {
                    ForEach(SortOption.allCases, id: \.self) { option in
                        Button(action: {
                            sortOption = option
                        }) {
                            HStack {
                                Text(option.title)
                                    .foregroundColor(.primary)
                                Spacer()
                                if sortOption == option {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                    
                    // Show note if distance sorting but no location
                    if sortOption == .distance && locationManager.location == nil {
                        HStack {
                            Image(systemName: "info.circle")
                                .foregroundColor(.orange)
                            Text("Location permission needed")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.top, 4)
                    }
                }
                
                // Area Filter Section
                Section(header: Text("Area")) {
                    ForEach(AreaFilter.allCases, id: \.self) { area in
                        Button(action: {
                            areaFilter = area
                        }) {
                            HStack {
                                Text(area.title)
                                    .foregroundColor(.primary)
                                Spacer()
                                if areaFilter == area {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
                
                // Availability Filter Section
                Section(header: Text("Availability")) {
                    Toggle(isOn: $showOpenNowOnly) {
                        HStack {
                            Image(systemName: "clock.fill")
                                .foregroundColor(.blue)
                            Text("Open Now")
                        }
                    }
                    .tint(.blue)
                }
                
                // Photo Filter Section
                Section(header: Text("Photos")) {
                    ForEach(PhotoFilter.allCases, id: \.self) { filter in
                        Button(action: {
                            photoFilter = filter
                        }) {
                            HStack {
                                Text(filter.title)
                                    .foregroundColor(.primary)
                                Spacer()
                                if photoFilter == filter {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
            }
            .listSectionSpacing(.compact)
            .contentMargins(.vertical, 2, for: .scrollContent)
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityLabel("Done")
                }
            }
        }
    }
}

// MARK: - All Locations View

struct AllLocationsView: View {
    @StateObject private var locationManager = LocationManager()
    @State private var showFilterSheet = false
    @State private var showSettingsSheet = false
    @State private var sortOption: SortOption = .distance
    @State private var areaFilter: AreaFilter = .all
    @State private var showOpenNowOnly = false
    @State private var photoFilter: PhotoFilter = .all
    
    let allLocations = LocationDataManager.shared.allLocations
    
    var filteredLocations: [POPOSLocation] {
        var locations = allLocations
        
        // Apply area filter
        if areaFilter != .all {
            locations = locations.filter { location in
                getAreaForLocation(location) == areaFilter
            }
        }
        
        // Apply availability filter
        if showOpenNowOnly {
            locations = locations.filter { location in
                isLocationOpenNow(location)
            }
        }
        
        // Apply photo filter
        if photoFilter != .all {
            locations = locations.filter { location in
                photoFilter == .withPhotos ? location.hasBundledImage : !location.hasBundledImage
            }
        }
        
        // Apply sorting
        switch sortOption {
        case .distance:
            // Sort by distance if location permission granted
            if let userLocation = locationManager.location {
                locations = locations.sorted { loc1, loc2 in
                    let dist1 = calculateDistance(from: userLocation, to: loc1) ?? Double.infinity
                    let dist2 = calculateDistance(from: userLocation, to: loc2) ?? Double.infinity
                    return dist1 < dist2
                }
            } else {
                // If no location, fall back to alphabetical
                locations = locations.sorted { $0.name < $1.name }
            }
        case .alphabetical:
            locations = locations.sorted { $0.name < $1.name }
        }
        
        return locations
    }
    
    var hasActiveFilters: Bool {
        return areaFilter != .all || showOpenNowOnly || photoFilter != .all
    }
    
    func getDistanceString(for location: POPOSLocation) -> String? {
        guard let userLocation = locationManager.location else { return nil }
        guard let distance = calculateDistance(from: userLocation, to: location) else { return nil }
        return formatDistance(distance)
    }
    
    var body: some View {
        NavigationStack {
            List {
                ForEach(filteredLocations) { location in
                    NavigationLink(destination: LocationDetailView(location: location)) {
                        LocationRowView(
                            location: location,
                            distance: getDistanceString(for: location)
                        )
                    }
                }
            }
            .navigationTitle("POPOS")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: {
                        showSettingsSheet = true
                    }) {
                        Image(systemName: "gearshape")
                            .foregroundColor(.primary)
                    }
                    .accessibilityLabel("Settings")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: {
                        showFilterSheet = true
                    }) {
                        Image(systemName: "slider.horizontal.3")
                            .foregroundColor(hasActiveFilters ? .blue : .primary)
                    }
                    .accessibilityLabel("Filters")
                }
            }
            .sheet(isPresented: $showFilterSheet) {
                FilterSheet(
                    sortOption: $sortOption,
                    areaFilter: $areaFilter,
                    showOpenNowOnly: $showOpenNowOnly,
                    photoFilter: $photoFilter,
                    locationManager: locationManager
                )
            }
            .sheet(isPresented: $showSettingsSheet) {
                WatchSettingsRootView()
            }
        }
        .onAppear {
            locationManager.requestLocationPermission()
        }
    }
}


// MARK: - Main Content View

struct ContentView: View {
    var body: some View {
        AllLocationsView()
    }
}


#Preview {
    ContentView()
}
