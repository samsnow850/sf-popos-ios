//
//  CustomAppDelegate.swift
//  SF POPOS
//
//  Created for remote push notifications support
//

import SwiftUI
import UserNotifications
import WidgetKit
import FirebaseCore
import FirebaseMessaging
import GoogleSignIn

class CustomAppDelegate: NSObject, UIApplicationDelegate, ObservableObject {
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        // Configure Firebase
        FirebaseApp.configure()
        
        // Configure Google Sign-In
        guard let clientID = FirebaseApp.app()?.options.clientID else {
            fatalError("No client ID found in Firebase configuration")
        }
        let config = GIDConfiguration(clientID: clientID)
        GIDSignIn.sharedInstance.configuration = config
        
        PushNotificationManager.shared.configure()
        
        // Setting the notification delegate (already set in NotificationManager, but ensuring it's set here too)
        UNUserNotificationCenter.current().delegate = NotificationManager.shared.notificationDelegate
        
        // Clear badge on app launch
        NotificationManager.shared.clearBadge()
        
        // Configure app shortcuts
        configureShortcuts(application: application)
        
        // Activate Watch Connectivity so favorites sync with Watch app
        WatchConnectivityManager.shared.activate()

        POPOSLinkedServices.afterFavoritesSaved = { skipWatchSync in
            if !skipWatchSync {
                WatchConnectivityManager.shared.sendFavoritesIfReachable()
            }
            // Favorites were just written to the shared app group; let the home screen catch up.
            WidgetCenter.shared.reloadTimelines(ofKind: POPOSWidgetKind.savedSpaces)
        }
        POPOSLinkedServices.afterFavoritesIDsChanged = {
            if AuthManager.shared.isAuthenticated {
                FavoritesSyncManager.shared.syncFavoritesToFirestore()
            }
        }

        LocationOverrideManager.shared.fetchOverrides()

        // Photo metadata only; no image bytes are fetched until a view asks for one.
        POPOSNetworkMonitor.shared.start()
        POPOSImageMetadataService.shared.refresh()
        PlaceRatingsManager.shared.startListening()

        // Index POPOS entities so Spotlight / Siri can resolve place names.
        POPOSEntityIndexer.reindexIfNeeded()

        return true
    }
    
    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey : Any] = [:]) -> Bool {
        return GIDSignIn.sharedInstance.handle(url)
    }
    
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let sceneConfiguration = UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
        sceneConfiguration.delegateClass = SceneDelegate.self
        return sceneConfiguration
    }
    
    private func configureShortcuts(application: UIApplication) {
        let mapShortcut = UIApplicationShortcutItem(
            type: ShortcutAction.map.rawValue,
            localizedTitle: "Map",
            localizedSubtitle: "View POPOS on map",
            icon: UIApplicationShortcutIcon(systemImageName: "map.fill"),
            userInfo: nil
        )
        
        let favoritesShortcut = UIApplicationShortcutItem(
            type: ShortcutAction.favorites.rawValue,
            localizedTitle: "Favorites",
            localizedSubtitle: "View your favorite POPOS",
            icon: UIApplicationShortcutIcon(systemImageName: "heart.fill"),
            userInfo: nil
        )
        
        let contactShortcut = UIApplicationShortcutItem(
            type: ShortcutAction.contactSupport.rawValue,
            localizedTitle: "settings.contact_us".localized,
            localizedSubtitle: nil,
            icon: UIApplicationShortcutIcon(systemImageName: "envelope"),
            userInfo: nil
        )
        
        application.shortcutItems = [mapShortcut, favoritesShortcut, contactShortcut]
    }
    
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Messaging.messaging().apnsToken = deviceToken
        PushNotificationManager.shared.syncAuthorization()
    }
    
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        // Handle registration failure
        print("Failed to register for remote notifications: \(error.localizedDescription)")
    }
}

