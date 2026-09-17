//
//  NotificationManager.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import UIKit
import UserNotifications

// Notification Center Delegate to handle foreground notifications
class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        // Watch handoffs are confirmed with an in-app alert while in the foreground
        if notification.request.content.categoryIdentifier == WidgetURLHandler.watchHandoffCategory {
            completionHandler([])
            return
        }
        // Show notification even when app is in foreground
        if #available(iOS 14.0, *) {
            completionHandler([.banner, .sound, .badge])
        } else {
            completionHandler([.alert, .sound, .badge])
        }
    }
    
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        // Handle when user interacts with a notification
        print("User interacted with notification: \(response.notification.request.content.title)")
        if let name = response.notification.request.content.userInfo[WidgetURLHandler.watchHandoffNameKey] as? String {
            DispatchQueue.main.async {
                WidgetURLHandler.shared.receiveWatchHandoff(locationName: name, notify: false)
            }
        }
        // Clear the badge when user interacts with notification
        NotificationManager.shared.clearBadge()
        completionHandler()
    }
}

// Notification Manager for notifications
class NotificationManager: ObservableObject {
    static let shared = NotificationManager()
    private let welcomeNotificationSentKey = "welcomeNotificationSent"
    private let lastAppOpenKey = "lastAppOpenTime"
    private let lastReEngagementNotificationKey = "lastReEngagementNotificationTime"
    @Published var showDisabledAlert = false
    @Published var showEnabledAlert = false
    let notificationDelegate = NotificationDelegate()
    
    // Re-engagement notification messages - different types to avoid repetition
    var reEngagementMessages: [(title: String, body: String)] {
        return [
        ("Hey there! 👋", "It looks like you haven't used the app in a while. Are you still interested in discovering super secret hidden gems in San Francisco?"),
        ("Missing you! 🗺️", "Haven't seen you in a while! Ready to explore some amazing POPOS and hidden spaces in SF?"),
        ("New adventures await! 🌉", "It's been a while since you last opened the app. Want to find some cool secret spots in San Francisco?"),
        ("POPOS are calling! 📍", "Hey! You haven't checked in lately. Still up for discovering hidden gems around the city?"),
        ("Time to explore! 🏙️", "It looks like you haven't been around. Ready to find some amazing secret spaces in San Francisco?"),
        ("Come back! 🎯", "We miss you! Want to discover more super cool hidden gems and POPOS in SF?")
        ]
    }
    
    private init() {
        // Set up notification delegate
        UNUserNotificationCenter.current().delegate = notificationDelegate
    }
    
    // Send welcome notification if permission granted and not already sent (first time only)
    func sendWelcomeNotificationIfNeeded() {
        // Check if already sent
        if UserDefaults.standard.bool(forKey: welcomeNotificationSentKey) {
            return
        }
        
        // Check notification authorization status
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized else {
                return
            }
            
            // Create and send the welcome notification
            let content = UNMutableNotificationContent()
            content.title = "notification.welcome.title".localized
            content.body = "notification.welcome.body".localized
            content.sound = .default
            content.badge = 1
            
            // Schedule notification to appear immediately (with a small delay to ensure it shows)
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1.0, repeats: false)
            let request = UNNotificationRequest(identifier: "welcome-notification", content: content, trigger: trigger)
            
            UNUserNotificationCenter.current().add(request) { error in
                if error == nil {
                    // Mark as sent
                    UserDefaults.standard.set(true, forKey: self.welcomeNotificationSentKey)
                }
            }
        }
    }
    
    // Send test notification every time permissions are enabled
    func sendTestNotification() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized else {
                print("Notification permission not authorized. Status: \(settings.authorizationStatus.rawValue)")
                return
            }
            
            // Create and send the test notification
            let content = UNMutableNotificationContent()
            content.title = "Notifications enabled! 🎉"
            content.body = "You'll now receive helpful POPOS reminders"
            content.sound = .default
            content.badge = 1
            
            // Schedule notification to appear immediately (increased delay slightly to ensure it processes)
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1.0, repeats: false)
            let identifier = "test-notification-\(UUID().uuidString)"
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
            
            UNUserNotificationCenter.current().add(request) { error in
                if let error = error {
                    print("Error sending test notification: \(error.localizedDescription)")
                } else {
                    print("Test notification scheduled successfully with identifier: \(identifier)")
                }
            }
        }
    }
    
    // Check if notifications were enabled or disabled and show appropriate alert
    // Only show alerts when toggling in settings, not during onboarding or first launch
    func checkNotificationStatus(previousStatus: Bool, currentStatus: Bool, isFromSettings: Bool = false) {
        // Only show alerts if this is from settings (user manually toggling)
        guard isFromSettings else { return }
        
        DispatchQueue.main.async {
            // If status changed from disabled to enabled, show enabled alert
            if !previousStatus && currentStatus {
                self.showEnabledAlert = true
            }
            // If status changed from enabled to disabled, show disabled alert
            else if previousStatus && !currentStatus {
                self.showDisabledAlert = true
            }
        }
    }
    
    // Send welcome notification when map is first opened
    func sendMapWelcomeNotificationIfNeeded() {
        let mapWelcomeKey = "mapWelcomeNotificationSent"
        
        // Check if already sent
        if UserDefaults.standard.bool(forKey: mapWelcomeKey) {
            return
        }
        
        // Check notification authorization status
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized else {
                return
            }
            
            // Create and send the welcome notification
            let content = UNMutableNotificationContent()
            content.title = "notification.welcome.title".localized
            content.body = "notification.welcome.body".localized
            content.sound = .default
            content.badge = 1
            
            // Schedule notification to appear immediately
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1.0, repeats: false)
            let request = UNNotificationRequest(identifier: "map-welcome-notification", content: content, trigger: trigger)
            
            UNUserNotificationCenter.current().add(request) { error in
                if error == nil {
                    // Mark as sent
                    UserDefaults.standard.set(true, forKey: mapWelcomeKey)
                }
            }
        }
    }
    
    // Clear the app badge count
    func clearBadge() {
        DispatchQueue.main.async {
            if #available(iOS 16.0, *) {
                UNUserNotificationCenter.current().setBadgeCount(0)
            } else {
                UIApplication.shared.applicationIconBadgeNumber = 0
            }
        }
        // Also clear delivered notifications to remove badge
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }
    
    // MARK: - Re-engagement Notifications
    
    /// Track when the app was last opened
    func updateLastAppOpenTime() {
        UserDefaults.standard.set(Date(), forKey: lastAppOpenKey)
        
        // Cancel any pending re-engagement notifications since user is now active
        cancelPendingReEngagementNotifications()
    }
    
    /// Cancel any pending re-engagement notifications
    private func cancelPendingReEngagementNotifications() {
        UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
            let reEngagementIdentifiers = requests
                .filter { $0.identifier.hasPrefix("re-engagement-") }
                .map { $0.identifier }
            
            if !reEngagementIdentifiers.isEmpty {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: reEngagementIdentifiers)
            }
        }
    }
    
    /// Get the last app open time
    func getLastAppOpenTime() -> Date? {
        return UserDefaults.standard.object(forKey: lastAppOpenKey) as? Date
    }
    
    /// Check if user has been inactive and schedule re-engagement notification if needed
    func checkAndScheduleReEngagementNotification() {
        // Check notification authorization status first
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            guard let self = self else { return }
            
            // Only proceed if notifications are authorized
            guard settings.authorizationStatus == .authorized else {
                return
            }
            
            // Get last app open time
            guard let lastOpenTime = self.getLastAppOpenTime() else {
                // First time opening, just track it
                self.updateLastAppOpenTime()
                return
            }
            
            // Calculate days since last open
            let daysSinceLastOpen = Calendar.current.dateComponents([.day], from: lastOpenTime, to: Date()).day ?? 0
            
            // Only send notification if it's been at least 7 days (1 week)
            guard daysSinceLastOpen >= 7 else {
                return
            }
            
            // Check when we last sent a re-engagement notification
            if let lastNotificationTime = UserDefaults.standard.object(forKey: self.lastReEngagementNotificationKey) as? Date {
                // Don't send another notification if we sent one in the last 14 days (avoid spamming)
                let daysSinceLastNotification = Calendar.current.dateComponents([.day], from: lastNotificationTime, to: Date()).day ?? 0
                if daysSinceLastNotification < 14 {
                    return
                }
            }
            
            // Schedule the notification
            self.scheduleReEngagementNotification()
        }
    }
    
    /// Schedule a re-engagement notification with a random message
    private func scheduleReEngagementNotification() {
        // Pick a random message from our collection
        let message = reEngagementMessages.randomElement() ?? reEngagementMessages[0]
        
        let content = UNMutableNotificationContent()
        content.title = message.title
        content.body = message.body
        content.sound = .default
        content.badge = 1
        
        // Determine delay based on how long they've been away
        // If it's been 14+ days, send notification sooner (1 day)
        // If it's been 7-13 days, send notification in 2 days
        guard let lastOpenTime = getLastAppOpenTime() else { return }
        let daysSinceLastOpen = Calendar.current.dateComponents([.day], from: lastOpenTime, to: Date()).day ?? 0
        let daysUntilNotification = daysSinceLastOpen >= 14 ? 1 : 2
        
        // Schedule notification
        let triggerDate = Calendar.current.date(byAdding: .day, value: daysUntilNotification, to: Date()) ?? Date().addingTimeInterval(TimeInterval(daysUntilNotification * 24 * 60 * 60))
        let triggerComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: triggerDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: false)
        
        let identifier = "re-engagement-\(UUID().uuidString)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request) { [weak self] error in
            if error == nil {
                // Mark that we've scheduled a re-engagement notification
                UserDefaults.standard.set(Date(), forKey: self?.lastReEngagementNotificationKey ?? "lastReEngagementNotificationTime")
            }
        }
    }
}
