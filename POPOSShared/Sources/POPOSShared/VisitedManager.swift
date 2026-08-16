import Foundation
import Combine

public final class VisitedManager: ObservableObject {
    public static let shared = VisitedManager()

    @Published private(set) public var visitedIDs: Set<UUID> = []
    
    private let visitedKey = "visitedLocationIDs"
    
    private init() {
        loadVisited()
    }
    
    public func isVisited(_ location: POPOSLocation) -> Bool {
        return visitedIDs.contains(location.id)
    }
    
    public func toggleVisited(_ location: POPOSLocation) {
        if visitedIDs.contains(location.id) {
            visitedIDs.remove(location.id)
        } else {
            visitedIDs.insert(location.id)
        }
        saveVisited()
    }
    
    public func markVisited(_ location: POPOSLocation) {
        visitedIDs.insert(location.id)
        saveVisited()
    }
    
    public func unmarkVisited(_ location: POPOSLocation) {
        visitedIDs.remove(location.id)
        saveVisited()
    }
    
    public func getVisitedLocations() -> [POPOSLocation] {
        let matched = LocationDataManager.shared.allLocations.filter { visitedIDs.contains($0.id) }
        return LocationOverrides.publicCatalog(from: matched)
    }
    
    public func clearAllVisited() {
        visitedIDs.removeAll()
        saveVisited()
    }
    
    private func saveVisited() {
        let idsArray = visitedIDs.map { $0.uuidString }
        UserDefaults.standard.set(idsArray, forKey: visitedKey)
    }
    
    private func loadVisited() {
        if let idsArray = UserDefaults.standard.array(forKey: visitedKey) as? [String] {
            visitedIDs = Set(idsArray.compactMap { UUID(uuidString: $0) })
        }
    }
}
