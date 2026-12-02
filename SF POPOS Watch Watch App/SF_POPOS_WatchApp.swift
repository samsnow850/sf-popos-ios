//
//  SF_POPOS_WatchApp.swift
//  SF POPOS Watch Watch App
//

import POPOSShared
import SwiftUI

@main
struct SF_POPOS_Watch_Watch_AppApp: App {
    init() {
        // Favorites saved on the Watch go to the iPhone (changes that came from the iPhone don't echo back).
        POPOSLinkedServices.afterFavoritesSaved = { skipWatchSync in
            guard !skipWatchSync else { return }
            WatchConnectivityManager.shared.sendFavoritesIfReachable()
        }
        WatchConnectivityManager.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environmentObject(WatchStore.shared)
        }
    }
}
