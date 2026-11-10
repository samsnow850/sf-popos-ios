//
//  SceneDelegate.swift
//  SF POPOS
//
//  Created for handling scene lifecycle and shortcuts
//

import UIKit
import SwiftUI
import GoogleSignIn

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    var savedShortCutItem: UIApplicationShortcutItem?
    
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        // Process the quick action if the user selected one to launch the app
        if let shortcutItem = connectionOptions.shortcutItem {
            // Save it off for later when we become active
            savedShortCutItem = shortcutItem
        }
    }
    
    func sceneDidBecomeActive(_ scene: UIScene) {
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

        // Handle saved shortcut item when scene becomes active
        if let shortcutItem = savedShortCutItem {
            savedShortCutItem = nil
            // Delay to ensure UI is ready - MainTabView needs time to initialize
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                _ = ShortcutManager.shared.handleShortcut(shortcutItem)
            }
        }
    }
    
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        // Handle shortcut when app is already running
        // No delay needed since app is already active
        let handled = ShortcutManager.shared.handleShortcut(shortcutItem)
        completionHandler(handled)
    }
    
    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let url = URLContexts.first?.url else { return }
        GIDSignIn.sharedInstance.handle(url)
    }
}

