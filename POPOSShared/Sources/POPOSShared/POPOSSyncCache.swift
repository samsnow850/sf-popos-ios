import Foundation

/// A cached Google rating for one place (the iPhone syncs these to the Apple Watch).
public struct POPOSCachedRating: Equatable, Sendable {
    public let rating: Double
    public let reviewCount: Int
    public init(rating: Double, reviewCount: Int) {
        self.rating = rating
        self.reviewCount = reviewCount
    }
}

/// Data the iPhone pushes to the Apple Watch (live admin patches, ratings, last-sync time).
/// It is stored in the shared app group so the Watch app and its complications read the same copy.
public enum POPOSSyncCache {
    public static let appGroup = "group.com.sfpopos.app"

    private static let overridesKey = "watch.sync.overrides"
    private static let ratingsKey = "watch.sync.ratings"
    private static let lastSyncKey = "watch.sync.lastSyncedAt"

    private static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }

    // MARK: Overrides

    public static func saveOverrides(_ raw: [String: [String: Any]]) {
        defaults.set(raw, forKey: overridesKey)
    }

    /// Loads the cached overrides into `LocationOverrides` (call at launch and after each sync).
    public static func applyCachedOverrides() {
        let raw = defaults.dictionary(forKey: overridesKey) as? [String: [String: Any]] ?? [:]
        LocationOverrides.byLocationName = raw.mapValues { LocationOverrideData.fromFirestore($0) }
    }

    // MARK: Ratings

    public static func saveRatings(_ raw: [String: [String: Any]]) {
        defaults.set(raw, forKey: ratingsKey)
    }

    public static func ratings() -> [String: POPOSCachedRating] {
        let raw = defaults.dictionary(forKey: ratingsKey) as? [String: [String: Any]] ?? [:]
        var result: [String: POPOSCachedRating] = [:]
        for (name, value) in raw {
            let rating = (value["rating"] as? Double) ?? Double(value["rating"] as? Int ?? 0)
            let count = value["count"] as? Int ?? 0
            if rating > 0, count > 0 { result[name] = POPOSCachedRating(rating: rating, reviewCount: count) }
        }
        return result
    }

    // MARK: Sync time

    public static var lastSyncedAt: Date? {
        get { defaults.object(forKey: lastSyncKey) as? Date }
        set { defaults.set(newValue, forKey: lastSyncKey) }
    }
}
