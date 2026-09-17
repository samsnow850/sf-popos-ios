//
//  WatchConnectivityManager.swift
//  SF POPOS
//
//  Syncs favorites (and optional Surprise Me / last-used) between iPhone and Watch.
//

import Foundation
import WatchConnectivity

#if os(iOS)
/// Manages WCSession for the iOS app. Sends favorites to Watch when they change;
/// applies received context from Watch to FavoritesManager.
final class WatchConnectivityManager: NSObject, ObservableObject {
    static let shared = WatchConnectivityManager()
    
    private let session: WCSession? = WCSession.isSupported() ? WCSession.default : nil
    
    private override init() {
        super.init()
    }
    
    func activate() {
        guard let session = session else { return }
        session.delegate = self
        session.activate()
    }
    
    /// Call after FavoritesManager saves so Watch gets the latest list when reachable.
    func sendFavoritesIfReachable() {
        guard let session = session, session.activationState == .activated else { return }
        guard session.isReachable else {
            updateApplicationContext()
            return
        }
        updateApplicationContext()
    }
    
    private func updateApplicationContext() {
        guard let session = session, session.activationState == .activated else { return }
        let ids = FavoritesManager.shared.favoriteIDs.map { $0.uuidString }
        let names = FavoritesManager.shared.getFavoriteLocations().map { $0.name }
        let context: [String: Any] = [
            WatchConnectivityKeys.favoriteLocationIDs: ids,
            WatchConnectivityKeys.favoriteLocationNames: names
        ]
        do {
            try session.updateApplicationContext(context)
        } catch {
            print("WatchConnectivity: failed to update application context: \(error)")
        }
    }
}

extension WatchConnectivityManager: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if let error = error {
            print("WatchConnectivity: activation failed: \(error)")
            return
        }
        if activationState == .activated {
            updateApplicationContext()
        }
    }
    
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) {}
    
    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        DispatchQueue.main.async {
            self.applyReceivedContext(applicationContext)
        }
    }
    
    private func applyReceivedContext(_ context: [String: Any]) {
        guard let ids = context[WatchConnectivityKeys.favoriteLocationIDs] as? [String],
              let names = context[WatchConnectivityKeys.favoriteLocationNames] as? [String] else {
            return
        }
        FavoritesManager.shared.applyFavoritesFromSync(ids: ids, names: names)
    }
    
    // MARK: Location handoff from Watch
    
    func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        let handled = handleLocationHandoff(message)
        replyHandler(["received": handled])
    }
    
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        _ = handleLocationHandoff(message)
    }
    
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        _ = handleLocationHandoff(userInfo)
    }
    
    /// Watch location IDs are generated locally, so the handoff is matched by name.
    private func handleLocationHandoff(_ payload: [String: Any]) -> Bool {
        guard let name = payload[WatchConnectivityKeys.handoffLocationName] as? String else { return false }
        let handoffID = payload[WatchConnectivityKeys.handoffID] as? String
        DispatchQueue.main.async {
            WidgetURLHandler.shared.receiveWatchHandoff(locationName: name, handoffID: handoffID)
        }
        return true
    }
}
#endif

#if os(iOS)
// Keys must match the Watch app's WatchConnectivityManager.
private enum WatchConnectivityKeys {
    static let favoriteLocationIDs = "favoriteLocationIDs"
    static let favoriteLocationNames = "favoriteLocationNames"
    static let handoffLocationName = "handoffLocationName"
    static let handoffID = "handoffID"
}
#endif
