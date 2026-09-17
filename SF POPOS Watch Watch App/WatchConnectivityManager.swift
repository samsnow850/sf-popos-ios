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
    static let handoffLocationName = "handoffLocationName"
    static let handoffLocationAddress = "handoffLocationAddress"
    static let handoffID = "handoffID"
}

/// Result of asking the iPhone to open a location.
enum PhoneHandoffResult {
    /// Phone app is reachable and acknowledged the location.
    case delivered
    /// Phone isn't reachable right now; WatchConnectivity will deliver it when it is.
    case queued
    /// No paired iPhone / session not active.
    case unavailable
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
    
    /// Sends a location to the paired iPhone so it can offer to open it.
    /// Uses a live message when the phone is reachable, otherwise queues it with `transferUserInfo`.
    func sendLocationToPhone(_ location: POPOSLocation, completion: @escaping (PhoneHandoffResult) -> Void) {
        guard let session = session, session.activationState == .activated else {
            completion(.unavailable)
            return
        }
        let payload: [String: Any] = [
            WatchConnectivityKeys.handoffLocationName: location.name,
            WatchConnectivityKeys.handoffLocationAddress: location.address,
            // Lets the phone ignore the same handoff if it arrives both as a message and a queued transfer.
            WatchConnectivityKeys.handoffID: UUID().uuidString
        ]
        
        guard session.isReachable else {
            session.transferUserInfo(payload)
            completion(.queued)
            return
        }
        
        session.sendMessage(payload, replyHandler: { _ in
            DispatchQueue.main.async { completion(.delivered) }
        }, errorHandler: { error in
            print("WatchConnectivity: sendMessage failed, queuing instead: \(error)")
            session.transferUserInfo(payload)
            DispatchQueue.main.async { completion(.queued) }
        })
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
