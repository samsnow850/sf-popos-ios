import Foundation
import Combine

public final class FavoritesManager: ObservableObject {
    public static let shared = FavoritesManager()

    @Published private(set) public var favoriteIDs: Set<UUID> = []

    public var favoriteIDsSet: Set<UUID> {
        get { favoriteIDs }
        set { favoriteIDs = newValue }
    }

    private let favoritesKey = "favoriteLocationIDs"

    private init() {
        loadFavorites()
    }

    public func isFavorite(_ location: POPOSLocation) -> Bool {
        favoriteIDs.contains(location.id)
    }

    public func toggleFavorite(_ location: POPOSLocation) {
        if favoriteIDs.contains(location.id) {
            favoriteIDs.remove(location.id)
        } else {
            favoriteIDs.insert(location.id)
        }
        saveFavorites()
        POPOSLinkedServices.afterFavoritesIDsChanged?()
    }

    public func addFavorite(_ location: POPOSLocation) {
        favoriteIDs.insert(location.id)
        saveFavorites()
        POPOSLinkedServices.afterFavoritesIDsChanged?()
    }

    public func removeFavorite(_ location: POPOSLocation) {
        favoriteIDs.remove(location.id)
        saveFavorites()
        POPOSLinkedServices.afterFavoritesIDsChanged?()
    }

    public func getFavoriteLocations() -> [POPOSLocation] {
        var matched = LocationDataManager.shared.allLocations.filter { favoriteIDs.contains($0.id) }

        if matched.isEmpty && !favoriteIDs.isEmpty {
            if let namesArray = UserDefaults.standard.array(forKey: "favoriteLocationNames") as? [String] {
                let nameToLocation = Dictionary(uniqueKeysWithValues: LocationDataManager.shared.allLocations.map { ($0.name, $0) })
                matched = namesArray.compactMap { name in
                    nameToLocation[name]
                }

                if !matched.isEmpty {
                    favoriteIDs = Set(matched.map { $0.id })
                    saveFavorites()
                }
            }
        }

        return matched.map { LocationOverrides.resolved($0) }
    }

    /// Favorites that should appear in the app (hidden places stay saved, but not listed).
    public func getVisibleFavoriteLocations() -> [POPOSLocation] {
        getFavoriteLocations().filter { !LocationOverrides.isHidden($0) }
    }

    public func clearAllFavorites() {
        favoriteIDs.removeAll()
        saveFavorites()
        POPOSLinkedServices.afterFavoritesIDsChanged?()
    }

    /// Apply favorites received from Watch (or other sync). Saves locally without pushing back to Watch.
    public func applyFavoritesFromSync(ids: [String], names: [String]) {
        let loadedIDs = Set(ids.compactMap { UUID(uuidString: $0) })
        if loadedIDs.isEmpty, !names.isEmpty {
            let nameToLocation = Dictionary(uniqueKeysWithValues: LocationDataManager.shared.allLocations.map { ($0.name, $0) })
            favoriteIDs = Set(names.compactMap { name in nameToLocation[name]?.id })
        } else {
            favoriteIDs = loadedIDs
        }
        saveFavorites(skipWatchSync: true)
    }

    private func saveFavorites(skipWatchSync: Bool = false) {
        let idsArray = favoriteIDs.map { $0.uuidString }
        UserDefaults.standard.set(idsArray, forKey: favoritesKey)

        let favoriteLocations = getFavoriteLocations()
        let namesArray = favoriteLocations.map { $0.name }
        UserDefaults.standard.set(namesArray, forKey: "favoriteLocationNames")

        let appGroupName = "group.com.sfpopos.app"
        if let appGroupDefaults = UserDefaults(suiteName: appGroupName) {
            appGroupDefaults.set(idsArray, forKey: favoritesKey)
            appGroupDefaults.set(namesArray, forKey: "favoriteLocationNames")
        }

        POPOSLinkedServices.afterFavoritesSaved?(skipWatchSync)
    }

    private func loadFavorites() {
        let appGroupName = "group.com.sfpopos.app"
        let idsArray: [String]?

        if let appGroup = UserDefaults(suiteName: appGroupName),
           let ids = appGroup.array(forKey: favoritesKey) as? [String], !ids.isEmpty {
            idsArray = ids
        } else if let ids = UserDefaults.standard.array(forKey: favoritesKey) as? [String] {
            idsArray = ids
        } else {
            idsArray = nil
        }

        guard let idsArray = idsArray else { return }

        let loadedIDs = Set(idsArray.compactMap { UUID(uuidString: $0) })
        favoriteIDs = loadedIDs

        let namesArray = (UserDefaults(suiteName: appGroupName)?.array(forKey: "favoriteLocationNames") ??
            UserDefaults.standard.array(forKey: "favoriteLocationNames")) as? [String]

        let matchingLocations = LocationDataManager.shared.allLocations.filter { loadedIDs.contains($0.id) }

        if matchingLocations.isEmpty && !loadedIDs.isEmpty, let namesArray = namesArray, !namesArray.isEmpty {
            let nameToLocation = Dictionary(uniqueKeysWithValues: LocationDataManager.shared.allLocations.map { ($0.name, $0) })
            let newIDs = Set(namesArray.compactMap { name in nameToLocation[name]?.id })
            if !newIDs.isEmpty {
                favoriteIDs = newIDs
                saveFavorites(skipWatchSync: true)
                return
            }
        }

        if let namesArray = namesArray, !namesArray.isEmpty {
            let nameToLocation = Dictionary(uniqueKeysWithValues: LocationDataManager.shared.allLocations.map { ($0.name, $0) })
            let newIDs = Set(namesArray.compactMap { name in nameToLocation[name]?.id })
            if !newIDs.isEmpty && newIDs != loadedIDs && matchingLocations.count < newIDs.count {
                favoriteIDs = newIDs
                saveFavorites(skipWatchSync: true)
            }
        }
    }
}
