import Foundation

// Coordinate mapping for locations with images - matches to provided data
public func getCoordinatesForLocation(name: String, address: String) -> (lat: Double?, lon: Double?) {
    // Direct mapping based on the provided data - only locations we have images for
    let coordinateMap: [String: (lat: Double, lon: Double)] = [
        // Match our location names to coordinates from provided data
        "135 Main": (37.79142819, -122.394112), // 135 Main St
        "55 Second": (37.789, -122.400283), // 55 Second St - A, B, C
        "Millenium Tower Atrium": (37.79052, -122.39656), // Millenium Tower Plaza
        "425 Market": (37.79111153, -122.3985102), // 425 Market St
        "555 Mission": (37.7884, -122.39891), // 555 Mission St
        "Foundry Square I": (37.7882, -122.3961), // Foundry Square SW (indoor/outdoor)
        "Foundry Square II": (37.7882, -122.3961), // Foundry Square SW
        "Foundry Square III": (37.78854, -122.39631), // Foundry Square NW
        "Foundry Square IV": (37.78852, -122.39566), // Foundry Square SE
        "235 Main": (37.78618, -122.39721), // 235 Second St
        "560 Mission": (37.78892, -122.39908), // 560 Mission St
        "343 Sansome": (37.79374, -122.40146), // 343 Sansome
        "Empire Park": (37.79428, -122.40384), // Empire Park
        "100 California": (37.79358, -122.39797), // 100 California St
        "1 Kearny": (37.78784, -122.40376), // 1 Kearny St
        "One Kearny": (37.78784, -122.40376), // 1 Kearny St
        "123 Mission": (37.79219, -122.39423), // 123 Mission St
        "150 California": (37.79361, -122.39864), // 150 California St
        "100 First": (37.7891, -122.39797), // 100 1st St
        "200 California": (37.79347, -122.39889), // 200 California St
        "49 Stevenson": (37.78993, -122.39938), // 49 Stevenson St
        "Marathon Plaza": (37.78522, -122.3957), // Marathon Plaza
        "2 Folsom": (37.79122985, -122.3912118), // Gap Building / 2 Folsom St
        "1 Market": (37.793, -122.39372), // 1 Market St
        "Ecker Square": (37.793, -122.39372), // 1 Market St
        "71 Stevenson": (37.78902357, -122.3997831), // 71 Stevenson St
        "14 Fremont": (37.79076641, -122.397889), // 14 Fremont St
        "456 Montgomery": (37.79363998, -122.4027974), // 456 Montomery St
        "Citigroup Center": (37.79047982, -122.4007979), // Citygroup Center
        "160 Spear": (37.79154685, -122.3933711), // Spear Street Plaza
        "201 Mission": (37.790944, -122.395111), // 201 Mission St
        "201 Spear": (37.79094499, -122.3916276), // 201 Spear St
        "Crocker Galleria": (37.78927548, -122.4028214), // Crocker Galleria
        "Transamerica Redwood Park": (37.79505236, -122.402168), // Redwood Park
        "50 California": (37.79380746, -122.3975305), // 50 California St
        "100 Pine": (37.79273921, -122.3991592), // 100 Pine St
        "Golden Gate University": (37.78915139, -122.3986814), // Golden Gate University
        "1 California": (37.79335343, -122.3972841), // 1 California St
        "50 Beale": (37.79160342, -122.3969164), // 50 Beale St
        "555 California": (37.7924598, -122.4039511), // 555 California St
        "611 Folsom": (37.78516765, -122.3967306), // 611 Folsom St
        "One Bush Plaza": (37.79098054, -122.4004526), // 1 Bush Street
        "222 Second": (37.78638, -122.39823), // 222 2nd St
        "350 Mission": (37.791, -122.396685), // 350 Mission St
        "101 California": (37.793249, -122.398), // 101 California St
        "Embarcadero Center": (37.79446, -122.40125), // Embarcadero Center West 1, 2, & 3
        "Market Center": (37.79111153, -122.3985102), // Using 425 Market coordinates as fallback
        "Sky Terrace": (37.78473, -122.40652), // Westfield Sky Terrace
        "The Clancy": (37.78577, -122.39684), // Marriott Courtyard - A (Starbucks)
        "101 Second": (37.78803, -122.39953), // 101 2nd St
        "543 Howard": (37.78967, -122.39491), // 199 Fremont St (closest match)
        "Shaw Alley": (37.790618, -122.402717), // Trinity Alley (closest match)
        "Daggett Park": (37.7668103, -122.3963253) // Daggett Park
    ]
    
    // Normalize name for matching (remove common suffixes)
    let normalizedName = name
        .replacingOccurrences(of: " St", with: "", options: .caseInsensitive)
        .replacingOccurrences(of: " Street", with: "", options: .caseInsensitive)
        .replacingOccurrences(of: " Ave", with: "", options: .caseInsensitive)
        .trimmingCharacters(in: .whitespaces)
    
    // Try exact name match first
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
    
    // Try address match
    for (key, coords) in coordinateMap {
        if address.localizedCaseInsensitiveContains(key) {
            return (coords.lat, coords.lon)
        }
    }
    
    return (nil, nil)
}

// Apply hardcoded coordinates to locations.
// If the location was constructed with explicit lat/lon (e.g. newer POPOS records that
// ship without bundled photos), keep those — the lookup is only a backstop for legacy entries.
public func applyCoordinatesToLocations(_ baseLocations: [POPOSLocation]) -> [POPOSLocation] {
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
