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
        
        // Register this device to receive push notifications from Apple
        // This registers the device with APNs, but doesn't set up push notifications by itself
        application.registerForRemoteNotifications()
        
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
        
        let feedbackShortcut = UIApplicationShortcutItem(
            type: ShortcutAction.feedback.rawValue,
            localizedTitle: "Leave Feedback",
            localizedSubtitle: "Tell us why you're deleting",
            icon: UIApplicationShortcutIcon(systemImageName: "exclamationmark.bubble.fill"),
            userInfo: nil
        )
        
        application.shortcutItems = [mapShortcut, favoritesShortcut, feedbackShortcut]
    }
    
    func applicationDidBecomeActive(_ application: UIApplication) {
        // Clear badge when app becomes active (user opens the app)
        NotificationManager.shared.clearBadge()
        
        // Track that the app was opened
        NotificationManager.shared.updateLastAppOpenTime()

        AuthManager.shared.validateSignedInAccount { _ in }
        LocationOverrideManager.shared.fetchOverrides()
        POPOSImageMetadataService.shared.refresh()
        
        // Check if user has been inactive and schedule re-engagement notification if needed
        // This runs in the background so it doesn't block the UI
        DispatchQueue.global(qos: .utility).async {
            NotificationManager.shared.checkAndScheduleReEngagementNotification()
        }
    }
    
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        // Once the device is registered for push notifications, Apple will send the token here
        // This is where you would forward the token to your push server
        // For testing, we'll print it so you can use it in Apple's Push Notification Console
        
        let stringifiedToken = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
        print("========================================")
        print("DEVICE TOKEN FOR PUSH NOTIFICATIONS:")
        print(stringifiedToken)
        print("========================================")
        print("Copy this token and use it in Apple's Push Notification Console")
        print("at developer.apple.com to send test notifications")
        print("========================================")
    }
    
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        // Handle registration failure
        print("Failed to register for remote notifications: \(error.localizedDescription)")
    }
}

