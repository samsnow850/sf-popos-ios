//
//  WatchConnectivityManager.swift
//  SF POPOS Watch Watch App
//
//  Talks to the iPhone app: favorites in both directions, live admin patches and ratings from the phone,
//  and "show this place on iPhone" handoffs.
//

import Foundation
import POPOSShared
import WatchConnectivity

private enum WatchConnectivityKeys {
    static let favoriteLocationIDs = "favoriteLocationIDs"
    static let favoriteLocationNames = "favoriteLocationNames"
    static let handoffLocationName = "handoffLocationName"
    static let handoffLocationAddress = "handoffLocationAddress"
    static let handoffID = "handoffID"
    // Pushed by the iPhone (3.5).
    static let overrides = "locationOverrides"
    static let ratings = "placeRatings"
    static let syncedAt = "syncedAt"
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
        guard let session else { return }
        session.delegate = self
        session.activate()
    }

    /// Sends the Watch's favorites to the iPhone.
    func sendFavoritesIfReachable() {
        guard let session, session.activationState == .activated else { return }
        let favorites = FavoritesManager.shared.getFavoriteLocations()
        // The phone only reads the favorite keys from a Watch context; its own keys stay untouched.
        let context: [String: Any] = [
            WatchConnectivityKeys.favoriteLocationIDs: favorites.map { $0.id.uuidString },
            WatchConnectivityKeys.favoriteLocationNames: favorites.map { $0.name }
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
        guard let session, session.activationState == .activated else {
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

    private func apply(_ context: [String: Any]) {
        Task { @MainActor in
            if let ids = context[WatchConnectivityKeys.favoriteLocationIDs] as? [String],
               let names = context[WatchConnectivityKeys.favoriteLocationNames] as? [String] {
                FavoritesManager.shared.applyFavoritesFromSync(ids: ids, names: names)
                WatchStore.shared.favoritesChangedFromSync()
            }
            let overrides = context[WatchConnectivityKeys.overrides] as? [String: [String: Any]]
            let ratings = context[WatchConnectivityKeys.ratings] as? [String: [String: Any]]
            if overrides != nil || ratings != nil {
                let syncedAt = context[WatchConnectivityKeys.syncedAt] as? Date ?? Date()
                WatchStore.shared.applySync(overrides: overrides, ratings: ratings, syncedAt: syncedAt)
            }
        }
    }
}

extension WatchConnectivityManager: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if let error {
            print("WatchConnectivity: activation failed: \(error)")
            return
        }
        if activationState == .activated {
            // The phone's last context is available immediately, even before it next sends anything.
            apply(session.receivedApplicationContext)
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        apply(applicationContext)
    }
}
