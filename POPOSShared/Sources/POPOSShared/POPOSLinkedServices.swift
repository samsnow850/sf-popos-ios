import Foundation

/// Optional hooks so the iOS app can wire Watch sync, Firestore, etc. without POPOSShared importing those modules.
public enum POPOSLinkedServices {
    /// Called at the end of `FavoritesManager.saveFavorites` with the same `skipWatchSync` flag as before.
    public static var afterFavoritesSaved: ((_ skipWatchSync: Bool) -> Void)?
    /// Called after favorite IDs change from user actions (`toggle`, `add`, `remove`, `clear`).
    public static var afterFavoritesIDsChanged: (() -> Void)?
}
