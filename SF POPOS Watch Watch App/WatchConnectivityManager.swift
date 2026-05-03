//
//  WatchConnectivityManager.swift
//  SF POPOS Watch Watch App
//
//  Syncs favorites with the iPhone app.
//

import Foundation
import WatchConnectivity

private enum WatchConnectivityKeys {
    static let favoriteLocationIDs = "favoriteLocationIDs"
    static let favoriteLocationNames = "favoriteLocationNames"
}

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
    
    func sendFavoritesIfReachable() {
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
            sendFavoritesIfReachable()
        }
    }
    
    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        DispatchQueue.main.async {
            guard let ids = applicationContext[WatchConnectivityKeys.favoriteLocationIDs] as? [String],
                  let names = applicationContext[WatchConnectivityKeys.favoriteLocationNames] as? [String] else {
                return
            }
            FavoritesManager.shared.applyFavoritesFromSync(ids: ids, names: names)
        }
    }
}
