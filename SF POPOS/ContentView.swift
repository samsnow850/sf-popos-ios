//
//  ContentView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//

import SwiftUI
import UIKit
import MapKit
import CoreLocation
import UserNotifications
import FirebaseFirestore

// Notification Center Delegate to handle foreground notifications
class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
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

struct CenteredLargeTitleModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(NavigationBarAccessor())
    }
}

struct NavigationBarAccessor: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        let controller = UIViewController()
        return controller
    }
    
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let window = windowScene.windows.first {
                findAndCenterLargeTitle(in: window)
            }
        }
    }
    
    private func findAndCenterLargeTitle(in view: UIView) {
        if let label = view as? UILabel,
           label.font.pointSize >= 30,
           (label.text == "SF POPOS" || label.text == "app.title".localized) {
            label.textAlignment = .center
            return
        }
        for subview in view.subviews {
            findAndCenterLargeTitle(in: subview)
        }
    }
}

extension View {
    func centeredLargeTitle() -> some View {
        self.modifier(CenteredLargeTitleModifier())
    }
}

struct POPOSLocation: Identifiable, Hashable {
    let id: UUID
    let name: String
    let address: String
    let description: String
    let imageName: String // Base path for images (e.g., "popos/100 First/100 First")
    let distance: String // Mock distance
    let hours: String
    let type: String? // Type from CSV (e.g., "Indoor Park", "Plaza", "Sky Terrace")
    let latitude: Double?
    let longitude: Double?
    let fullDescription: String? // Full description from CSV
    let amenities: String? // Special amenities
    let foodService: String? // Food service info
    let restrooms: String? // Restroom info
    let accessibility: String? // Accessibility info
    let rating: Double? // Rating (e.g., 4.4)
    let reviewCount: Int? // Number of reviews (e.g., 46)
    
    init(id: UUID? = nil, name: String, address: String, description: String, imageName: String, distance: String, hours: String, type: String? = nil, latitude: Double? = nil, longitude: Double? = nil, fullDescription: String? = nil, amenities: String? = nil, foodService: String? = nil, restrooms: String? = nil, accessibility: String? = nil, rating: Double? = nil, reviewCount: Int? = nil) {
        // Generate deterministic ID from name if not provided
        // This ensures IDs are consistent between app launches and with the widget
        if let id = id {
            self.id = id
        } else {
            self.id = Self.uuid(from: name)
        }
        self.name = name
        self.address = address
        self.description = description
        self.imageName = imageName
        self.distance = distance
        self.hours = hours
        self.type = type
        self.latitude = latitude
        self.longitude = longitude
        self.fullDescription = fullDescription
        self.amenities = amenities
        self.foodService = foodService
        self.restrooms = restrooms
        self.accessibility = accessibility
        self.rating = rating
        self.reviewCount = reviewCount
    }
    
    // Helper to generate deterministic UUID from string
    // Uses a stable hash function that's consistent across app launches
    private static func uuid(from string: String) -> UUID {
        // Use a stable hash function (DJB hash) that's consistent across runs
        let data = string.data(using: .utf8) ?? Data()
        var hash1: UInt64 = 5381
        var hash2: UInt64 = 5381
        
        // Process data in two passes for better distribution
        for (index, byte) in data.enumerated() {
            if index % 2 == 0 {
                hash1 = ((hash1 << 5) &+ hash1) &+ UInt64(byte)
            } else {
                hash2 = ((hash2 << 5) &+ hash2) &+ UInt64(byte)
            }
        }
        
        // Combine hashes and convert to UUID format: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
        let uuidString = String(format: "%08llx-%04llx-%04llx-%04llx-%012llx",
                                hash1 & 0xFFFFFFFF,                    // 8 hex digits
                                (hash1 >> 32) & 0xFFFF,               // 4 hex digits
                                ((hash2 & 0x0FFF) | 0x5000),          // Version 5 (4 hex digits)
                                ((hash2 >> 12) & 0x3FFF) | 0x8000,    // Variant (4 hex digits)
                                hash2 >> 16)                           // 12 hex digits
        return UUID(uuidString: uuidString) ?? UUID()
    }
    
    // Get all image paths for this location
    func getAllImagePaths() -> [String] {
        // Extract base path (e.g., "popos/100 First/100 First" from "popos/100 First/100 First-1")
        let components = imageName.split(separator: "/")
        guard components.count >= 2 else { return [imageName] }
        
        let directory = components.dropLast().joined(separator: "/")
        let lastComponent = String(components.last!)
        
        // Extract base name (remove "-1" suffix if present)
        let baseName = lastComponent.replacingOccurrences(of: "-\\d+$", with: "", options: .regularExpression)
        let basePath = "\(directory)/\(baseName)"
        
        var images: [String] = []
        var index = 1
        
        // Helper function to check if image exists using multiple methods
        func imageExists(imagePath: String) -> Bool {
            let pathComponents = imagePath.split(separator: "/")
            let filename = String(pathComponents.last!)
            
            // Method 1: With full directory structure
            if pathComponents.count >= 2 {
                let dir = pathComponents.dropLast().joined(separator: "/")
                if Bundle.main.path(forResource: filename, ofType: "jpg", inDirectory: dir) != nil ||
                   Bundle.main.path(forResource: filename, ofType: "jpeg", inDirectory: dir) != nil {
                    return true
                }
            }
            
            // Method 2: Try with assets/ prefix
            if Bundle.main.path(forResource: "assets/\(imagePath)", ofType: "jpg") != nil ||
               Bundle.main.path(forResource: "assets/\(imagePath)", ofType: "jpeg") != nil {
                return true
            }
            
            // Method 3: Just the filename
            if Bundle.main.path(forResource: filename, ofType: "jpg") != nil ||
               Bundle.main.path(forResource: filename, ofType: "jpeg") != nil {
                return true
            }
            
            // Method 4: Full path as resource name
            if Bundle.main.path(forResource: imagePath, ofType: "jpg") != nil ||
               Bundle.main.path(forResource: imagePath, ofType: "jpeg") != nil {
                return true
            }
            
            return false
        }
        
        // Try to find all numbered images (up to 20)
        while index <= 20 {
            let imagePath = "\(basePath)-\(index)"
            if imageExists(imagePath: imagePath) {
                images.append(imagePath)
                index += 1
            } else {
                // If we can't find this one, stop looking
                break
            }
        }
        
        return images.isEmpty ? [imageName] : images
    }
}

// Extension for localized description
extension POPOSLocation {
    // Localized description - falls back to original if translation not found
    var localizedDescription: String {
        // Create a key from the location name (sanitize for use as key)
        let key = "popos.\(name.replacingOccurrences(of: " ", with: "_").lowercased()).description"
        // Use LanguageManager to get the correct bundle for localization
        let bundle = LanguageManager.shared.bundle
        let localized = NSLocalizedString(key, bundle: bundle, comment: "")
        // If the localized string is the same as the key, it means no translation was found
        if localized == key {
            return description
        }
        return localized
    }
    
    // Localized name - falls back to original if translation not found
    var localizedName: String {
        let key = "popos.\(name.replacingOccurrences(of: " ", with: "_").lowercased()).name"
        // Use LanguageManager to get the correct bundle for localization
        let bundle = LanguageManager.shared.bundle
        let localized = NSLocalizedString(key, bundle: bundle, comment: "")
        if localized == key {
            return name
        }
        return localized
    }
    
    // Localized amenities - localizes each amenity in the comma-separated list
    var localizedAmenities: String? {
        guard let amenities = amenities else { return nil }
        
        // Use LanguageManager to get the correct bundle for localization
        let bundle = LanguageManager.shared.bundle
        
        // Split by comma and localize each amenity
        let amenityList = amenities.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let localizedList = amenityList.map { amenity -> String in
            let key = "amenity.\(amenity.lowercased().replacingOccurrences(of: " ", with: "_"))"
            let localized = NSLocalizedString(key, bundle: bundle, comment: "")
            if localized == key {
                return amenity
            }
            return localized
        }
        
        return localizedList.joined(separator: ", ")
    }
    
    // Localized type - falls back to original if translation not found
    var localizedType: String? {
        guard let type = type else { return nil }
        let key = "amenity.\(type.lowercased().replacingOccurrences(of: " ", with: "_"))"
        // Use LanguageManager to get the correct bundle for localization
        let bundle = LanguageManager.shared.bundle
        let localized = NSLocalizedString(key, bundle: bundle, comment: "")
        if localized == key {
            return type
        }
        return localized
    }

    // Sentinel value used by POPOS records that do not yet ship with bundled photos.
    // The image card UI swaps in `LocationImagePlaceholderView` when this is set.
    static let placeholderImageName = "placeholder/coming_soon"

    // True if this location ships with an actual bundled image asset.
    var hasBundledImage: Bool {
        return !imageName.isEmpty && imageName != Self.placeholderImageName
    }
}

// Lightweight "Image Coming Soon" card used in place of the photo for POPOS
// locations that don't yet have bundled imagery. Designed to match the existing
// 12pt rounded card aesthetic so it slots in cleanly on the home, favorites, and detail views.
struct LocationImagePlaceholderView: View {
    var iconSize: CGFloat = 38
    var showSubtitle: Bool = true

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(.systemGray5), Color(.systemGray4)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 8) {
                Image(systemName: "photo.fill")
                    .font(.system(size: iconSize, weight: .light))
                    .foregroundStyle(.secondary)

                Text("popos.image.coming_soon".localized)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.secondary)

                if showSubtitle {
                    Text("popos.image.coming_soon.subtitle".localized)
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
            }
        }
    }
}

// Coordinate mapping for locations with images - matches to provided data
func getCoordinatesForLocation(name: String, address: String) -> (lat: Double?, lon: Double?) {
    // Direct mapping based on the provided data - only locations we have images for
    let coordinateMap: [String: (lat: Double, lon: Double)] = [
        // Match our location names to coordinates from provided data
        "135 Main": (37.79142819, -122.394112), // 135 Main St
        "55 Second": (37.789, -122.400283), // 55 Second St - A, B, C
        "Millenium Tower Atrium": (37.79052, -122.39656), // Millenium Tower Plaza
        "425 Market": (37.79111153, -122.3985102), // 425 Market St
        "555 Mission": (37.7884, -122.39891), // 555 Mission St
        "Foundry Square I": (37.7882, -122.3961), // Foundry Square SW (indoor/outdoor)
        "Foundry Square II": (37.7882, -122.3961), // Foundry Square SW
        "Foundry Square III": (37.78854, -122.39631), // Foundry Square NW
        "Foundry Square IV": (37.78852, -122.39566), // Foundry Square SE
        "235 Main": (37.78618, -122.39721), // 235 Second St
        "560 Mission": (37.78892, -122.39908), // 560 Mission St
        "343 Sansome": (37.79374, -122.40146), // 343 Sansome
        "Empire Park": (37.79428, -122.40384), // Empire Park
        "100 California": (37.79358, -122.39797), // 100 California St
        "1 Kearny": (37.78784, -122.40376), // 1 Kearny St
        "One Kearny": (37.78784, -122.40376), // 1 Kearny St
        "123 Mission": (37.79219, -122.39423), // 123 Mission St
        "150 California": (37.79361, -122.39864), // 150 California St
        "100 First": (37.7891, -122.39797), // 100 1st St
        "200 California": (37.79347, -122.39889), // 200 California St
        "49 Stevenson": (37.78993, -122.39938), // 49 Stevenson St
        "Marathon Plaza": (37.78522, -122.3957), // Marathon Plaza
        "2 Folsom": (37.79122985, -122.3912118), // Gap Building / 2 Folsom St
        "1 Market": (37.793, -122.39372), // 1 Market St
        "Ecker Square": (37.793, -122.39372), // 1 Market St
        "71 Stevenson": (37.78902357, -122.3997831), // 71 Stevenson St
        "14 Fremont": (37.79076641, -122.397889), // 14 Fremont St
        "456 Montgomery": (37.79363998, -122.4027974), // 456 Montomery St
        "Citigroup Center": (37.79047982, -122.4007979), // Citygroup Center
        "160 Spear": (37.79154685, -122.3933711), // Spear Street Plaza
        "201 Mission": (37.790944, -122.395111), // 201 Mission St
        "201 Spear": (37.79094499, -122.3916276), // 201 Spear St
        "Crocker Galleria": (37.78927548, -122.4028214), // Crocker Galleria
        "Transamerica Redwood Park": (37.79505236, -122.402168), // Redwood Park
        "50 California": (37.79380746, -122.3975305), // 50 California St
        "100 Pine": (37.79273921, -122.3991592), // 100 Pine St
        "Golden Gate University": (37.78915139, -122.3986814), // Golden Gate University
        "1 California": (37.79335343, -122.3972841), // 1 California St
        "50 Beale": (37.79160342, -122.3969164), // 50 Beale St
        "555 California": (37.7924598, -122.4039511), // 555 California St
        "611 Folsom": (37.78516765, -122.3967306), // 611 Folsom St
        "One Bush Plaza": (37.79098054, -122.4004526), // 1 Bush Street
        "222 Second": (37.78638, -122.39823), // 222 2nd St
        "350 Mission": (37.791, -122.396685), // 350 Mission St
        "101 California": (37.793249, -122.398), // 101 California St
        "Embarcadero Center": (37.79446, -122.40125), // Embarcadero Center West 1, 2, & 3
        "Market Center": (37.79111153, -122.3985102), // Using 425 Market coordinates as fallback
        "Sky Terrace": (37.78473, -122.40652), // Westfield Sky Terrace
        "The Clancy": (37.78577, -122.39684), // Marriott Courtyard - A (Starbucks)
        "101 Second": (37.78803, -122.39953), // 101 2nd St
        "543 Howard": (37.78967, -122.39491), // 199 Fremont St (closest match)
        "Shaw Alley": (37.790618, -122.402717), // Trinity Alley (closest match)
        "Daggett Park": (37.7668103, -122.3963253) // Daggett Park
    ]
    
    // Normalize name for matching (remove common suffixes)
    let normalizedName = name
        .replacingOccurrences(of: " St", with: "", options: .caseInsensitive)
        .replacingOccurrences(of: " Street", with: "", options: .caseInsensitive)
        .replacingOccurrences(of: " Ave", with: "", options: .caseInsensitive)
        .trimmingCharacters(in: .whitespaces)
    
    // Try exact name match first
    for (key, coords) in coordinateMap {
        let normalizedKey = key
            .replacingOccurrences(of: " St", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: " Street", with: "", options: .caseInsensitive)
        
        if normalizedName.localizedCaseInsensitiveContains(normalizedKey) || 
           normalizedKey.localizedCaseInsensitiveContains(normalizedName) ||
           name.localizedCaseInsensitiveContains(key) || 
           key.localizedCaseInsensitiveContains(name) {
            return (coords.lat, coords.lon)
        }
    }
    
    // Try address match
    for (key, coords) in coordinateMap {
        if address.localizedCaseInsensitiveContains(key) {
            return (coords.lat, coords.lon)
        }
    }
    
    return (nil, nil)
}

// Apply hardcoded coordinates to locations.
// If the location was constructed with explicit lat/lon (e.g. newer POPOS records that
// ship without bundled photos), keep those — the lookup is only a backstop for legacy entries.
func applyCoordinatesToLocations(_ baseLocations: [POPOSLocation]) -> [POPOSLocation] {
    return baseLocations.map { location in
        // Inline lat/lon (when supplied) wins over the fuzzy lookup table; the lookup
        // is only a backstop for legacy entries that pre-date inline coordinates.
        // This avoids partial-name false positives like "1 California" matching "100 California".
        let coords = getCoordinatesForLocation(name: location.name, address: location.address)
        let resolvedLat = location.latitude ?? coords.lat
        let resolvedLon = location.longitude ?? coords.lon

        return POPOSLocation(
            id: location.id,
            name: location.name,
            address: location.address,
            description: location.description,
            imageName: location.imageName,
            distance: location.distance,
            hours: location.hours,
            type: location.type,
            latitude: resolvedLat,
            longitude: resolvedLon,
            fullDescription: location.fullDescription,
            amenities: location.amenities,
            foodService: location.foodService,
            restrooms: location.restrooms,
            accessibility: location.accessibility,
            rating: location.rating,
            reviewCount: location.reviewCount
        )
    }
}

// Shared Location Data Manager
class LocationDataManager: ObservableObject {
    static let shared = LocationDataManager()
    
    let allLocations: [POPOSLocation]
    
    private init() {
        let baseLocations: [POPOSLocation] = [
            POPOSLocation(name: "100 First", address: "100 First Street, San Francisco, CA", description: "Two-level open space featuring a sun terrace with extensive landscaping, water features, and art sculptures. The ground level arcade connects to Mission Street with a grand staircase leading to the elevated terrace above.", imageName: "popos/100 First/100 First-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Terrace, Indoor, Seating"),
            POPOSLocation(name: "100 Pine", address: "100 Pine Street, San Francisco, CA", description: "Urban garden featuring water fountains, landscaping, and art installations. This space offers a peaceful retreat in the Financial District with accessible pathways connecting to Front Street.", imageName: "popos/100 Pine/100 Pine-1", distance: "0.3 mi", hours: "Daily: 10AM-6PM", amenities: "Garden"),
            POPOSLocation(name: "101 California", address: "101 California Street, San Francisco, CA", description: "Large plaza with beautifully terraced seating and abundant plantings. Located at the corner of California and Davis Streets, this space features over 1,000 linear feet of seating on terraced steps with cushions available for comfort.", imageName: "popos/101 California/101 California-1", distance: "0.5 mi", hours: "Open 24/7", amenities: "Plaza"),
            POPOSLocation(name: "101 Second", address: "101 Second Street, San Francisco, CA", description: "Greenhouse-style indoor park featuring large trees, floor-to-ceiling windows, and art installations. This two-level space includes a café and offers both bench seating and tables with movable chairs.", imageName: "popos/101 Second/101 Second-1", distance: "0.4 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Greenhouse"),
            POPOSLocation(name: "123 Mission", address: "123 Mission Street, San Francisco, CA", description: "Large urban garden plaza featuring extensive landscaping, trees, a waterfall, and art installations. The space includes separate seating areas with 122 linear feet of bench seating and is served by food service.", imageName: "popos/123 Mission/123 Mission-1", distance: "0.3 mi", hours: "Open 24/7", amenities: "Garden"),
            POPOSLocation(name: "135 Main", address: "135 Main Street, San Francisco, CA", description: "Indoor park located in the main lobby with a waterfall on glass creating a white noise effect. Features ample seating including four tables with movable chairs and seven lounge sofas. Open during business hours only.", imageName: "popos/135 Main/135 Main-1", distance: "0.2 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Indoor"),
            POPOSLocation(name: "14 Fremont", address: "14 Fremont Street, San Francisco, CA", description: "Pedestrian walkway connecting Fremont and First Street that opens into an interior plaza. Features succulent planter boxes, extensive seating with tables and benches, and food service. A farmers market often operates here.", imageName: "popos/14 Fremont/14 Fremont-1", distance: "0.5 mi", hours: "Open 24/7", amenities: "Walkway"),
            POPOSLocation(name: "150 California", address: "150 California Street, San Francisco, CA", description: "Sixth-floor view terrace with extensive city and bay views. Features abundant purple plantings, tall trees, an engaging art installation, and various seating options including tables with chairs and ledge seating.", imageName: "popos/150 California/150 California-1", distance: "0.4 mi", hours: "Mon-Fri: 9AM-6PM", amenities: "Terrace"),
            POPOSLocation(name: "160 Spear", address: "160 Spear Street, San Francisco, CA", description: "Well-landscaped outdoor alleyway off Spear Street featuring diverse grasses, trees, and a green wall. Includes ledges around green spaces for seating and movable chairs around tables. Food service available nearby.", imageName: "popos/160 Spear/160 Spear-1", distance: "0.3 mi", hours: "Open 24/7", amenities: "Garden"),
            POPOSLocation(name: "2 Folsom", address: "2 Folsom Street, San Francisco, CA", description: "Large urban garden plaza featuring diverse landscaping and art sculptures. The space includes several distinct seating areas with 76 seats total, creating multiple gathering spots throughout the plaza.", imageName: "popos/2 Folsom/2 Folsom-1", distance: "0.4 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Garden"),
            POPOSLocation(name: "201 Mission", address: "201 Mission St, San Francisco, CA 94105", description: "Urban garden with seating along building setback areas. This hidden space offers a quiet retreat with landscaping and seating that becomes visible as you approach the building entrance.", imageName: "popos/201 Mission/201 Mission-1", distance: "0.3 mi", hours: "Open 24/7", amenities: "Garden"),
            POPOSLocation(name: "201 Spear", address: "201 Spear Street, San Francisco, CA", description: "Plaza with seating along planters, offering views of the Embarcadero area. This space provides a convenient resting spot near the waterfront with linear seating integrated into the landscape design.", imageName: "popos/201 Spear/201 Spear-1", distance: "0.2 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Garden"),
            POPOSLocation(name: "222 Second", address: "222 Second Street, San Francisco, CA", description: "Enclosed greenhouse-style space with operable floor-to-ceiling windows and doors in the street-level lobby. Features warm wood walls, striking art, 63 movable chairs, 15 tables, and over 300 linear feet of seating. Includes café and Wi-Fi.", imageName: "popos/222 Second/222 Second-1", distance: "0.4 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Greenhouse"),
            POPOSLocation(name: "235 Main", address: "235 Main Street, San Francisco, CA", description: "Combined plaza and indoor park at the corner of 2nd and Clementina Streets. The urban garden features bamboo and street trees, while the indoor park includes bushes and interesting paving. Served by a café with various seating options.", imageName: "popos/235 Main/235 Main-1", distance: "0.3 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Plaza, Indoor"),
            POPOSLocation(name: "343 Sansome", address: "343 Sansome Street, San Francisco, CA", description: "Fifteenth-floor view terrace offering excellent views of surrounding buildings, streets, and San Francisco Bay. Features abundant flower planters, shading trees, interesting paving, art including a large sundial, and various seating types.", imageName: "popos/343 Sansome/343 Sansome-1", distance: "0.3 mi", hours: "Mon-Fri: 10AM-5PM", amenities: "Terrace, Seating"),
            POPOSLocation(name: "425 Market", address: "425 Market Street, San Francisco, CA", description: "Open plaza between buildings featuring 15 trees, 12 large planters with flowers, and bench seating. This urban garden provides a green oasis in the Financial District with 8 backed benches and 4 additional benches for comfortable seating.", imageName: "popos/425 Market/425 Market-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Garden"),
            POPOSLocation(name: "456 Montgomery", address: "456 Montgomery Street, San Francisco, CA", description: "Sunken plaza landscaped with flowers and small water fountains. Accessible via escalators, this elegant space features 72 feet of linear seating, 8 movable chairs, and 2 tables. The sunken design creates a sense of separation from street activity.", imageName: "popos/456 Montgomery/456 Montgomery-1", distance: "0.5 mi", hours: "Open 24/7", amenities: "Plaza"),
            POPOSLocation(name: "49 Stevenson", address: "49 Stevenson Street, San Francisco, CA", description: "Pedestrian walkway connecting Stevenson and Jessie Streets with small fountains and an art sculpture. Features marble paving, potted plants, and seating available during the day. The walkway includes planter boxes and water features.", imageName: "popos/49 Stevenson/49 Stevenson-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Walkway"),
            POPOSLocation(name: "50 Beale", address: "50 Beale Street, San Francisco, CA", description: "Large well-landscaped plaza with over 30 trees and large open planters that attract birds. Features 40 bench seats and over 100 linear feet of planter seating, offering multiple seating options throughout the space.", imageName: "popos/50 Beale/50 Beale-1", distance: "0.3 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Plaza"),
            POPOSLocation(name: "543 Howard", address: "543 Howard Street, San Francisco, CA", description: "Public space featuring seating areas and garden landscaping. This accessible space provides a comfortable environment for relaxation and gathering in the SOMA district.", imageName: "popos/543 Howard/543 Howard-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "55 Second", address: "55 Second Street, San Francisco, CA", description: "Large indoor park located inside a historic building with wooden floors, tables with chairs, and comfortable leather chairs on a carpeted section. Features large windows overlooking Stevenson Street, art on walls, and recreational games including giant Connect4, ping pong, and cornhole.", imageName: "popos/55 Second/55 Second-1", distance: "0.3 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Atrium"),
            POPOSLocation(name: "555 California", address: "555 California Street, San Francisco, CA", description: "Elevated urban garden along California Street featuring tall grasses, shrubs, and a central pool surrounded by plants. Includes 24 small wooden bench seats located at the elevated plaza's eastern edge, offering views of the surrounding area.", imageName: "popos/555 California/555 California-1", distance: "0.6 mi", hours: "Open 24/7", amenities: "Garden"),
            POPOSLocation(name: "555 Mission", address: "555 Mission Street, San Francisco, CA", description: "Large plaza featuring 9 trees, permeable gravel, and bushes. Includes 100 linear feet of bench seating and several distinct sitting areas with different styles of seating. The space features art and landscaping elements and is served by food service.", imageName: "popos/555 Mission/555 Mission-1", distance: "0.4 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Plaza"),
            POPOSLocation(name: "560 Mission", address: "560 Mission Street, San Francisco, CA", description: "Large plaza and indoor park featuring a sculpture in a pool of water, a large bamboo grove, and various forms of seating. Includes 64 movable chairs with 15 tables, 134 linear feet of ledge seating, and over 30 linear feet of bench seats. Served by a café.", imageName: "popos/560 Mission/560 Mission-1", distance: "0.4 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Plaza, Indoor"),
            POPOSLocation(name: "611 Folsom", address: "611 Folsom Street, San Francisco, CA", description: "Brick plaza with 7 trees and 6 bushes featuring interesting architectural elements and unconventional use of brick. Includes over 200 feet of deep brick ledge seating, artwork, and trees creating a unique urban environment.", imageName: "popos/611 Folsom/611 Folsom-1", distance: "0.5 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Plaza"),
            POPOSLocation(name: "71 Stevenson", address: "71 Stevenson Street, San Francisco, CA", description: "Pedestrian walkway connecting Stevenson and Jessie Streets with marble paving, potted plants, and a fountain. Features planter boxes and seating with tables outside the café. Multiple restaurants are located along this walkway.", imageName: "popos/71 Stevenson/71 Stevenson-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Walkway"),
            POPOSLocation(name: "Citigroup Center", address: "1 Sansome Street, San Francisco, CA", description: "Atrium built with marble and covered with glass, creating a greenhouse-like environment. Features ample seating at tables with movable chairs and is served by a café and deli. The space provides a bright, airy atmosphere in the Financial District.", imageName: "popos/Citigroup Center/Citigroup Center-1", distance: "0.3 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Atrium"),
            POPOSLocation(name: "Crocker Galleria", address: "50 Post Street, San Francisco, CA", description: "Third-floor sun terrace accessible via a dark hallway from the shopping center. Features 8 large planters with trees and shrubbery around edge planters, with 24 benches measuring 7 feet 8 inches. Food service available in the building below.", imageName: "popos/Crocker Galleria/Crocker Galleria-1", distance: "0.5 mi", hours: "Mon-Sat: 10AM-6PM", amenities: "Terrace"),
            POPOSLocation(name: "Ecker Square", address: "1 Market Street, San Francisco, CA", description: "Plaza located along Mission Street at One Market Plaza entrance. Features some planters with benches and serves as a gathering space near the waterfront. Restaurants and cafés are located within One Market Plaza, open during business hours.", imageName: "popos/Ecker Square/Ecker Square-1", distance: "0.2 mi", hours: "Open 24/7", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "Embarcadero Center", address: "1 Embarcadero Center, San Francisco, CA", description: "Pedestrian mall on ground and second levels along Commercial Street between Drumm and Sansome. Features trees, ferns, arbors, planters, fountains, artwork, and bench seating throughout. Accessible via elaborate staircase systems flanked by waterfalls.", imageName: "popos/Embarcadero Center/Embarcadero Center-1", distance: "0.3 mi", hours: "Open 24/7", amenities: "Walkway"),
            POPOSLocation(name: "Empire Park", address: "648 Commercial Street, San Francisco, CA", description: "Urban garden featuring a water fountain, lots of plants and shade, and a diversity of trees. Includes 15 chairs with tables, 8 bench seats in the park, and 8 along Commercial Street. Gate at sidewalk opens during daylight hours. Food service available along Commercial Street.", imageName: "popos/Empire Park/Empire Park-1", distance: "0.4 mi", hours: "Mon-Fri: 7AM-5:30PM", amenities: "Park"),
            POPOSLocation(name: "Foundry Square I", address: "150 Spear Street, San Francisco, CA", description: "One of three plazas at the intersection of 1st and Howard Streets forming Foundry Square. Features 8 trees, art sculptures, and seating near a café. Includes 20 linear seats and 24 movable chairs.", imageName: "popos/Foundry Square I/Foundry Square I-1", distance: "0.3 mi", hours: "Open 24/7", amenities: "Plaza"),
            POPOSLocation(name: "Foundry Square II", address: "150 Spear Street, San Francisco, CA", description: "One of three plazas at the 1st and Howard intersection forming Foundry Square. Features 8 trees, a sculpture, landscape elements, and seating near food services. Includes 44 movable chairs and 45 linear seats on planter box sides.", imageName: "popos/Foundry Square II/Foundry Square II-1", distance: "0.3 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Plaza"),
            POPOSLocation(name: "Foundry Square III", address: "150 Spear Street, San Francisco, CA", description: "One of three plazas at the 1st and Howard intersection forming Foundry Square. Features 8 trees, palm planters, 44 linear feet of seating on ledges, 21 seats on planter boxes, 7 tables with 28 chairs, and a sculpture. Served by food service.", imageName: "popos/Foundry Square III/Foundry Square III-1", distance: "0.3 mi", hours: "Open 24/7", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "Foundry Square IV", address: "150 Spear Street, San Francisco, CA", description: "Indoor park and outdoor plaza near the main building entrance. Features 8 trees, art garden, seating with 25 movable seats, 6 tables, and 47 linear bench seats. Includes a café area with Wi-Fi and restrooms.", imageName: "popos/Foundry Square IV/Foundry Square IV-1", distance: "0.3 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "Golden Gate University", address: "536 Mission Street, San Francisco, CA", description: "Concrete seating stretches along the passage connecting the recessed entrance of Golden Gate University to the sidewalk on Mission Street. Features over 200 feet of linear bench seating, providing a simple but functional public space.", imageName: "popos/Golden Gate University/Golden Gate University-1", distance: "0.4 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Seating"),
            POPOSLocation(name: "Marathon Plaza", address: "303 Second Street, San Francisco, CA", description: "Large triangular urban garden facing Second Street with a water feature, lush landscaping including real grass lawns and planters, and ample seating. Features 33 tables with 66 movable chairs and over 200 feet of bench seating. Deli and restaurant open to the park provide food and additional seating.", imageName: "popos/Marathon Plaza/Marathon Plaza-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Garden"),
            POPOSLocation(name: "Market Center", address: "555 Market Street, San Francisco, CA", description: "Large plaza featuring 9 trees, permeable gravel, and bushes. Includes 100 linear feet of bench seating and several distinct sitting areas with different styles of seating. The space features art and landscaping elements and is served by food service.", imageName: "popos/Market Center/Market Center-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "Millenium Tower Atrium", address: "301 Mission Street, San Francisco, CA", description: "Atrium and plaza featuring extensive artwork, 4 trees with lights, 10 medium plants, and various types of seating with tables. Includes 41 movable chairs and 24 linear seats. Served by a bar and restaurant on the premises with high windows overhead.", imageName: "popos/Millenium Tower Atrium/Millenium Tower Atrium-1", distance: "0.3 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Atrium, Plaza"),
            POPOSLocation(name: "One Bush Plaza", address: "1 Bush Street, San Francisco, CA", description: "Sunken urban garden featuring willow trees, plantings, and interesting architectural design. Includes a water fountain and is accessed via stairs from Bush Street and curved walkways from Market Street. The sunken design creates a sense of separation from street activity.", imageName: "popos/One Bush Plaza/One Bush Plaza-1", distance: "0.4 mi", hours: "Open 24/7", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "One Kearny", address: "1 Kearny Street, San Francisco, CA", description: "Eleventh-floor rooftop terrace with extensive views of Market Street and rooftop architecture of nearby buildings. Features hedges and other types of plants, 10 six-foot benches with approximately 20 linear seats. Accessible via elevator after signing in at the lobby.", imageName: "popos/One Kearny/One Kearny-1", distance: "0.4 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "Shaw Alley", address: "555 Mission Street, San Francisco, CA", description: "Large plaza featuring 9 trees, permeable gravel, and bushes. Includes 100 linear feet of bench seating and several distinct sitting areas with different styles of seating. The space features art and landscaping elements and is served by food service.", imageName: "popos/Shaw Alley/Shaw Alley-1", distance: "0.4 mi", hours: "Mon-Fri: 7AM-7PM", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "Sky Terrace", address: "201 Mission Street, San Francisco, CA", description: "Urban garden with seating along building setback areas. This hidden space offers a quiet retreat with landscaping and seating that becomes visible as you approach the building entrance.", imageName: "popos/Sky Terrace/Sky Terrace-1", distance: "0.3 mi", hours: "Mon-Fri: 9AM-5PM", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "The Clancy", address: "299 2nd Street, San Francisco, CA", description: "Marriott Courtyard featuring multiple spaces including snippets with street trees, planter boxes with bushes and flowers, and an interior courtyard. Includes benches along sidewalk setbacks and a below-grade snippet with stair entry. Café service available.", imageName: "popos/The Clancy/The Clancy-1", distance: "0.4 mi", hours: "Mon-Fri: 8AM-6PM", amenities: "Seating, Art, WiFi"),
            POPOSLocation(name: "Transamerica Redwood Park", address: "600 Montgomery Street, San Francisco, CA", description: "Extensively landscaped urban park at the foot of the Transamerica Pyramid featuring many redwood trees, diverse ground cover, flowers, and shrubs. Includes a tall water fountain, sculptures, and ample seating with over 100 linear feet of seating on boxes and room for 30+ on steps. Multiple smaller spaces are defined within the park.", imageName: "popos/Transamerica Redwood Park/Transamerica Redwood Park-1", distance: "0.4 mi", hours: "Mon-Fri: 7AM-5:30PM", type: nil, latitude: nil, longitude: nil, fullDescription: nil, amenities: "Seating, Art, WiFi", foodService: nil, restrooms: nil, accessibility: nil),
            POPOSLocation(name: "Daggett Park", address: "1000 16th Street, San Francisco, CA", description: "Vibrant 0.88-acre public park in San Francisco's Showplace Square area. Features a large central lawn, fenced dog park, and unique sculptural play elements. Home to 'Shadow Kingdom,' a public art installation by Adriane Colburn featuring five stainless steel panels that form the shape of a California grizzly bear.", imageName: "popos/Dagget Park/Daggett Park-1", distance: "0.6 mi", hours: "8AM-10PM", type: "Park", latitude: nil, longitude: nil, fullDescription: nil, amenities: "Dog Park, Art, Seating, Good for kids", foodService: nil, restrooms: nil, accessibility: "Wheelchair accessible entrance, Wheelchair accessible parking lot", rating: 4.4, reviewCount: 46),

            // MARK: - POPOS without bundled imagery
            // These spaces are sourced from the city's public POPOS dataset. They render with
            // the "Photo Coming Soon" placeholder card until photographed and added to the bundle.
            POPOSLocation(name: "77 Van Ness", address: "77 Van Ness Ave, San Francisco, CA", description: "Front lobby indoor park with tables, chairs, and a featured sculpture. Three tables with nine movable chairs make this a quick stop near Civic Center.", imageName: POPOSLocation.placeholderImageName, distance: "0.6 mi", hours: "Mon-Fri: 8AM-6PM", type: "Indoor Park", latitude: 37.77613, longitude: -122.41971, fullDescription: nil, amenities: "Indoor, Seating, Art, Restrooms", foodService: "No", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "345 California", address: "345 California St, San Francisco, CA", description: "Large plaza fronting California Street, with two snippets on the east and west sides connected by an interior walkway. Served by a sandwich shop and café, with planters, trees, and ample chairs and tables.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.79306, longitude: -122.40046, fullDescription: nil, amenities: "Plaza, Seating, Food", foodService: "Sandwich shop and café", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "250 Howard", address: "250 Howard St, San Francisco, CA", description: "Urban park currently under construction. Check back for landscaping, seating, and amenity details once the space opens.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Under Construction", type: "Urban Park", latitude: 37.790744, longitude: -122.394009, fullDescription: nil, amenities: "Restrooms"),
            POPOSLocation(name: "333 Market", address: "333 Market St, San Francisco, CA", description: "Open plaza with one large tree, shrub planters, and 105 feet of linear seating along the edge. Minimal seating but a useful pause point on Market Street.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.79175429, longitude: -122.39779067, fullDescription: nil, amenities: "Plaza, Food, Restrooms", foodService: "Yes", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "199 Fremont", address: "199 Fremont St, San Francisco, CA", description: "Large urban garden with extensive rock landscaping and artwork. Two adjoined areas — one served by food service — feature 15 trees, large planters, and boulders, with rock planter-box seating throughout.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Open 24/7", type: "Urban Garden", latitude: 37.78967, longitude: -122.39491, fullDescription: nil, amenities: "Garden, Seating, Food, Restrooms", foodService: "Café", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "211 Main", address: "211 Main St, San Francisco, CA", description: "Open plaza with two benches, shrubs, some trees, and a gated children's play area connecting through to Spear Street. About 50 feet of linear seating.", imageName: POPOSLocation.placeholderImageName, distance: "0.3 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.7903972, longitude: -122.39288583, fullDescription: nil, amenities: "Plaza, Restrooms", foodService: "No", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "Commercial Street", address: "235 Pine St, San Francisco, CA", description: "Linear pedestrian park along Commercial Street between Montgomery and Sansome. Features street trees, planters, eight permanent public seats, and many cafés and restaurants — with extra lunchtime seating provided by adjacent businesses.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Open 24/7", type: "Walkway", latitude: 37.79439, longitude: -122.40228, fullDescription: nil, amenities: "Walkway, Seating, Food", foodService: "Yes", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "120 Howard", address: "120 Howard St, San Francisco, CA", description: "Interior courtyard between two buildings with plants running the length of the snippet, served by an espresso cart. A quiet pocket between blocks.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Mon-Fri: 8AM-6PM", type: "Garden", latitude: 37.79107, longitude: -122.39305, fullDescription: nil, amenities: "Garden, Food, Restrooms", foodService: "Cart", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "Rincon Center", address: "121 Spear St, San Francisco, CA", description: "Large indoor courtyard between Rincon Center 1 and 2. Several art sculptures, multiple seating types, decomposed granite paving, trees in the corners, and a café. Seventy-eight seats on benches and chairs, plus additional café seating.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Mon-Fri: 8AM-6PM", type: "Indoor Park", latitude: 37.79208, longitude: -122.39259, fullDescription: nil, amenities: "Indoor, Seating, Art, Food, Restrooms", foodService: "Café", restrooms: "Yes", accessibility: "Indirect"),
            POPOSLocation(name: "525 Market", address: "525 Market St, San Francisco, CA", description: "Two-level open space with granite-wall water fountains at sidewalk level and a landscaped second level with terraced steps, turf, planter ledges, and movable chairs. A green wall and abundant street trees define the edges.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Urban Garden", latitude: 37.79034281, longitude: -122.3997369, fullDescription: nil, amenities: "Garden, Seating, Food, Art", foodService: "Yes", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "600 California", address: "600 California St, San Francisco, CA", description: "Shady snippet on the northwest side of the building, accessed up the stairs from California Street through an artistic gateway. Features sculptural art and adjoins the open space of the adjacent building.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Open 24/7", type: "Snippet", latitude: 37.79277, longitude: -122.40487, fullDescription: nil, amenities: "Seating, Food, Art, Restrooms", foodService: "Café", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "200 California", address: "200 California St, San Francisco, CA", description: "Pedestrian seating area on a widened sidewalk in front of the building. Linear bench-style seating doubles as a planter box, and a small public sculpture sits next to the planter.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Walkway", latitude: 37.79347, longitude: -122.39889, fullDescription: nil, amenities: "Walkway, Seating, Art", foodService: "No", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "Trinity Alley", address: "333 Bush St, San Francisco, CA", description: "Pedestrian alleyway with a living plant wall, trees, tall grasses, and around 50 linear seats with movable tables. Lined with restaurants on either side.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Walkway", latitude: 37.790618, longitude: -122.402717, fullDescription: nil, amenities: "Walkway, Seating, Food, Restrooms", foodService: "Yes", restrooms: "No", accessibility: "Very Direct"),
            POPOSLocation(name: "25 Jessie", address: "25 Jessie St, San Francisco, CA", description: "Urban garden combining a tall art piece with a water feature. Seating runs along the ledges of the raised water feature, with elevated planters and tall trees that draw the eye upward.", imageName: POPOSLocation.placeholderImageName, distance: "0.3 mi", hours: "Open 24/7", type: "Urban Garden", latitude: 37.78961221, longitude: -122.39879604, fullDescription: nil, amenities: "Garden, Seating, Art", foodService: nil, restrooms: nil, accessibility: "Slightly Indirect"),
            POPOSLocation(name: "301 Howard", address: "301 Howard St, San Francisco, CA", description: "Compact landscaped seating area kitty-corner to 301 Howard.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Urban Garden", latitude: 37.78968512, longitude: -122.39426674, fullDescription: nil, amenities: "Garden, Seating"),
            POPOSLocation(name: "444 Market", address: "444 Market St, San Francisco, CA", description: "Plaza with trees that define the space and primarily hard paving underfoot. Includes 8 movable chairs, 4 tables, 7 linear seats attached to tables, around 50 feet of statue-ledge seating, and a solar charging station.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.79167436, longitude: -122.39868154, fullDescription: nil, amenities: "Plaza, Seating, Food, Art, Solar Charging", foodService: "Yes", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "180 Howard", address: "180 Howard St, San Francisco, CA", description: "Cul-de-sac walkway with benches at the end, trees, and a wall of planters with tall grass. About 12 linear seats.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Mon-Fri: 8AM-6PM", type: "Walkway", latitude: 37.79073351, longitude: -122.39221925, fullDescription: nil, amenities: "Walkway, Seating, Food, Restrooms", foodService: "Yes", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "595 Market", address: "595 Market St, San Francisco, CA", description: "Voluntary POPOS at 2nd Street and Stevenson. Most of the space is occupied by a restaurant's private seating; public seating is limited to the steps.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.78900186, longitude: -122.40072729, fullDescription: nil, amenities: "Plaza, Food", foodService: "Yes", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "221 Main", address: "221 Main St, San Francisco, CA", description: "Open plaza with succulents and grasses, planters, and 24 feet of linear seating.", imageName: POPOSLocation.placeholderImageName, distance: "0.3 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.79015362, longitude: -122.39254577, fullDescription: nil, amenities: "Plaza, Seating, Restrooms", foodService: "No", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "50 California", address: "50 California St, San Francisco, CA", description: "Plaza and wrap-around walkway with seating along planters. Good tree cover, 14 movable chairs, 117 linear feet of bench, plus another 30 feet on the other side of the building. Starbucks on premises.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Open 24/7", type: "Snippet", latitude: 37.79380746, longitude: -122.39753052, fullDescription: nil, amenities: "Plaza, Seating, Food, Art", foodService: "Starbucks", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "1 California", address: "1 California St, San Francisco, CA", description: "Wrap-around plaza area with seating near food services. Twelve tables with 46 fixed chairs, 38 linear feet of seating, and two cafés on the premises.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Open 24/7", type: "Snippet", latitude: 37.79335343, longitude: -122.39728414, fullDescription: nil, amenities: "Plaza, Seating, Food", foodService: "Two cafés", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "77 Beale", address: "77 Beale St, San Francisco, CA", description: "Plaza with 20+ planter trees, open planters, a waterfall feature, and 200+ linear feet of planter seating at varying heights. Landscaping draws birds.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.79173693, longitude: -122.39622554, fullDescription: nil, amenities: "Plaza, Seating", foodService: "No", restrooms: "No", accessibility: "Direct"),
            POPOSLocation(name: "1 Post", address: "1 Post St, San Francisco, CA", description: "Snippets surrounding the hexagonal fence of the Montgomery BART Station sunken plaza. Concrete steps with some planter boxes.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Open 24/7", type: "Snippet", latitude: 37.78862256, longitude: -122.40264635, fullDescription: nil, amenities: "Seating"),
            POPOSLocation(name: "555 Market", address: "555 Market St, San Francisco, CA", description: "Extensive landscaping and water features tucked between two high-rises. Diverse plants and grasses with sculptural water elements; seating here is reserved for employees.", imageName: POPOSLocation.placeholderImageName, distance: "0.4 mi", hours: "Open 24/7", type: "Urban Garden", latitude: 37.78975722, longitude: -122.4001579, fullDescription: nil, amenities: "Garden, Art, Restrooms", foodService: "No", restrooms: "Yes", accessibility: "Direct"),
            POPOSLocation(name: "650 California", address: "650 California St, San Francisco, CA", description: "Open space elevated with the street slope. A large art piece marks one entrance from California Street; seating runs along the ledges of planter boxes wrapping the building.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Open 24/7", type: "Plaza", latitude: 37.79305037, longitude: -122.40520017, fullDescription: nil, amenities: "Plaza, Seating, Restrooms, Art", foodService: "No", restrooms: "Yes", accessibility: "Indirect"),
            POPOSLocation(name: "Hampton Inn", address: "942 Mission St, San Francisco, CA", description: "Rooftop sun and view terrace with 360-degree city views. Six benches with capacity for 74 people, four tables, and six planters. Accessible by elevator after checking in at the front desk.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Mon-Fri: 10AM-5PM", type: "Terrace", latitude: 37.78219483, longitude: -122.407839, fullDescription: nil, amenities: "Terrace, Seating, Restrooms", foodService: "No", restrooms: "Yes", accessibility: "Indirect"),
            POPOSLocation(name: "181 Fremont", address: "181 Fremont St, San Francisco, CA", description: "Indoor park with two trees along the wall, interesting paving, and around 20 movable seats around six tables. Mix of high stools, lounge chairs, and coffee tables. Andytown Coffee on premises and a sculpture outside. Reachable through the lobby to the 7th floor or directly from Salesforce Park.", imageName: POPOSLocation.placeholderImageName, distance: "0.5 mi", hours: "Mon-Fri: 8AM-6PM", type: "Indoor Park", latitude: 37.789785, longitude: -122.395367, fullDescription: nil, amenities: "Indoor, Seating, Food, Art, Restrooms", foodService: "Andytown Coffee", restrooms: "Yes", accessibility: "Indirect"),
            POPOSLocation(name: "350 Bush", address: "350 Bush St, San Francisco, CA", description: "Connected POPOS with three components: an indoor park at 350 Bush, snippets at 465 Pine, and a view terrace at St. Mary's Square (500 Pine). Planters, indoor seating, and outdoor tables and chairs across all three spaces.", imageName: POPOSLocation.placeholderImageName, distance: "0.6 mi", hours: "Mon-Fri: 7AM-6PM", type: "Indoor Park", latitude: 37.7911099, longitude: -122.40337084, fullDescription: nil, amenities: "Indoor, Garden, Terrace, Seating, Restrooms", foodService: "No", restrooms: "Yes", accessibility: "Direct")
        ]
        
        // Apply coordinates to locations
        self.allLocations = applyCoordinatesToLocations(baseLocations)
    }
}

// Favorites Manager
class FavoritesManager: ObservableObject {
    static let shared = FavoritesManager()
    
    @Published private(set) var favoriteIDs: Set<UUID> = []
    
    // Internal access for sync manager
    var favoriteIDsSet: Set<UUID> {
        get { favoriteIDs }
        set { favoriteIDs = newValue }
    }
    
    private let favoritesKey = "favoriteLocationIDs"
    
    private init() {
        loadFavorites()
    }
    
    func isFavorite(_ location: POPOSLocation) -> Bool {
        return favoriteIDs.contains(location.id)
    }
    
    func toggleFavorite(_ location: POPOSLocation) {
        if favoriteIDs.contains(location.id) {
            favoriteIDs.remove(location.id)
        } else {
            favoriteIDs.insert(location.id)
        }
        saveFavorites()
        // Sync to Firestore if user is logged in
        if AuthManager.shared.isAuthenticated {
            FavoritesSyncManager.shared.syncFavoritesToFirestore()
        }
    }
    
    func addFavorite(_ location: POPOSLocation) {
        favoriteIDs.insert(location.id)
        saveFavorites()
        // Sync to Firestore if user is logged in
        if AuthManager.shared.isAuthenticated {
            FavoritesSyncManager.shared.syncFavoritesToFirestore()
        }
    }
    
    func removeFavorite(_ location: POPOSLocation) {
        favoriteIDs.remove(location.id)
        saveFavorites()
        // Sync to Firestore if user is logged in
        if AuthManager.shared.isAuthenticated {
            FavoritesSyncManager.shared.syncFavoritesToFirestore()
        }
    }
    
    func getFavoriteLocations() -> [POPOSLocation] {
        // First try matching by ID
        var matched = LocationDataManager.shared.allLocations.filter { favoriteIDs.contains($0.id) }
        
        // If we have saved IDs but no matches, try matching by name (migration case)
        if matched.isEmpty && !favoriteIDs.isEmpty {
            // Get saved names if available
            if let namesArray = UserDefaults.standard.array(forKey: "favoriteLocationNames") as? [String] {
                let nameToLocation = Dictionary(uniqueKeysWithValues: LocationDataManager.shared.allLocations.map { ($0.name, $0) })
                matched = namesArray.compactMap { name in
                    nameToLocation[name]
                }
                
                // If we found matches by name, migrate the IDs
                if !matched.isEmpty {
                    print("App: Migrating \(matched.count) favorites from name-based to ID-based")
                    favoriteIDs = Set(matched.map { $0.id })
                    saveFavorites() // Save with new IDs
                }
            }
        }
        
        return matched
    }
    
    func clearAllFavorites() {
        favoriteIDs.removeAll()
        saveFavorites()
    }
    
    /// Apply favorites received from Watch (or other sync). Saves locally without pushing back to Watch.
    func applyFavoritesFromSync(ids: [String], names: [String]) {
        let loadedIDs = Set(ids.compactMap { UUID(uuidString: $0) })
        if loadedIDs.isEmpty, !names.isEmpty {
            let nameToLocation = Dictionary(uniqueKeysWithValues: LocationDataManager.shared.allLocations.map { ($0.name, $0) })
            favoriteIDs = Set(names.compactMap { name in nameToLocation[name]?.id })
        } else {
            favoriteIDs = loadedIDs
        }
        saveFavorites(skipWatchSync: true)
    }
    
    private func saveFavorites(skipWatchSync: Bool = false) {
        let idsArray = favoriteIDs.map { $0.uuidString }
        UserDefaults.standard.set(idsArray, forKey: favoritesKey)
        UserDefaults.standard.synchronize() // Force immediate save
        print("App: Saved \(idsArray.count) favorite IDs to standard UserDefaults: \(idsArray.prefix(3))")
        
        // Also save names for widget fallback matching
        let favoriteLocations = getFavoriteLocations()
        let namesArray = favoriteLocations.map { $0.name }
        UserDefaults.standard.set(namesArray, forKey: "favoriteLocationNames")
        UserDefaults.standard.synchronize() // Force immediate save
        print("App: Saved \(namesArray.count) favorite names: \(namesArray.prefix(3))")
        
        // Try to save to App Group if available (for widget and Watch sync)
        let appGroupName = "group.com.sfpopos.app"
        if let appGroupDefaults = UserDefaults(suiteName: appGroupName) {
            appGroupDefaults.set(idsArray, forKey: favoritesKey)
            appGroupDefaults.set(namesArray, forKey: "favoriteLocationNames")
            appGroupDefaults.synchronize() // Force immediate save
            print("App: ✅ Saved to App Group '\(appGroupName)' for widget access")
        } else {
            print("App: ⚠️ App Group '\(appGroupName)' not available!")
            print("App: 💡 Configure App Groups in Xcode for widget to work:")
            print("App:    1. Select Widget target → Signing & Capabilities")
            print("App:    2. Add 'App Groups' capability")
            print("App:    3. Add group: \(appGroupName)")
            print("App:    4. Do the same for the main app target")
        }
        
        if !skipWatchSync {
            WatchConnectivityManager.shared.sendFavoritesIfReachable()
        }
    }
    
    private func loadFavorites() {
        let appGroupName = "group.com.sfpopos.app"
        let idsArray: [String]?
        let namesArray: [String]?
        
        if let appGroup = UserDefaults(suiteName: appGroupName),
           let ids = appGroup.array(forKey: favoritesKey) as? [String], !ids.isEmpty {
            idsArray = ids
            namesArray = appGroup.array(forKey: "favoriteLocationNames") as? [String]
            print("App: Loaded \(ids.count) favorite IDs from App Group")
        } else if let ids = UserDefaults.standard.array(forKey: favoritesKey) as? [String] {
            idsArray = ids
            namesArray = UserDefaults.standard.array(forKey: "favoriteLocationNames") as? [String]
            print("App: Loaded \(ids.count) favorite IDs from UserDefaults: \(Array(ids.prefix(3)))")
        } else {
            idsArray = nil
            namesArray = nil
            print("App: No favorites found in UserDefaults or App Group")
        }
        
        guard let idsArray = idsArray else { return }
        
        let loadedIDs = Set(idsArray.compactMap { UUID(uuidString: $0) })
        favoriteIDs = loadedIDs
        
        // Check if these IDs actually match any current locations
        let matchingLocations = LocationDataManager.shared.allLocations.filter { loadedIDs.contains($0.id) }
        
        // If we have loaded IDs but they don't match any locations, try migration via names
        if matchingLocations.isEmpty && !loadedIDs.isEmpty, let namesArray = namesArray, !namesArray.isEmpty {
            print("App: Loaded IDs don't match current locations, attempting migration via names...")
            let nameToLocation = Dictionary(uniqueKeysWithValues: LocationDataManager.shared.allLocations.map { ($0.name, $0) })
            let newIDs = Set(namesArray.compactMap { name in nameToLocation[name]?.id })
            if !newIDs.isEmpty {
                print("App: Migrating \(newIDs.count) favorites from old IDs to new stable IDs")
                favoriteIDs = newIDs
                saveFavorites(skipWatchSync: true)
                return
            }
        }
        
        // Also try migration if we have names and IDs don't match
        if let namesArray = namesArray, !namesArray.isEmpty {
            let nameToLocation = Dictionary(uniqueKeysWithValues: LocationDataManager.shared.allLocations.map { ($0.name, $0) })
            let newIDs = Set(namesArray.compactMap { name in nameToLocation[name]?.id })
            if !newIDs.isEmpty && newIDs != loadedIDs && matchingLocations.count < newIDs.count {
                print("App: Migrating \(newIDs.count) favorites from old IDs to new stable IDs (partial match detected)")
                favoriteIDs = newIDs
                saveFavorites(skipWatchSync: true)
            }
        }
    }
}

// Native iOS Button Style
struct NativeButtonStyle: ButtonStyle {
    var isActive: Bool
    var activeColor: Color
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline)
            .fontWeight(.medium)
            .foregroundColor(isActive ? .white : activeColor)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                Group {
                    if isActive {
                        activeColor
                    } else {
                        Color(.systemGray6)
                    }
                }
            )
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isActive ? Color.clear : Color(.systemGray4), lineWidth: 0.5)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.8 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

// Visited Manager
class VisitedManager: ObservableObject {
    static let shared = VisitedManager()
    
    @Published private(set) var visitedIDs: Set<UUID> = []
    
    private let visitedKey = "visitedLocationIDs"
    
    private init() {
        loadVisited()
    }
    
    func isVisited(_ location: POPOSLocation) -> Bool {
        return visitedIDs.contains(location.id)
    }
    
    func toggleVisited(_ location: POPOSLocation) {
        if visitedIDs.contains(location.id) {
            visitedIDs.remove(location.id)
        } else {
            visitedIDs.insert(location.id)
        }
        saveVisited()
    }
    
    func markVisited(_ location: POPOSLocation) {
        visitedIDs.insert(location.id)
        saveVisited()
    }
    
    func unmarkVisited(_ location: POPOSLocation) {
        visitedIDs.remove(location.id)
        saveVisited()
    }
    
    func getVisitedLocations() -> [POPOSLocation] {
        return LocationDataManager.shared.allLocations.filter { visitedIDs.contains($0.id) }
    }
    
    func clearAllVisited() {
        visitedIDs.removeAll()
        saveVisited()
    }
    
    private func saveVisited() {
        let idsArray = visitedIDs.map { $0.uuidString }
        UserDefaults.standard.set(idsArray, forKey: visitedKey)
    }
    
    private func loadVisited() {
        if let idsArray = UserDefaults.standard.array(forKey: visitedKey) as? [String] {
            visitedIDs = Set(idsArray.compactMap { UUID(uuidString: $0) })
        }
    }
}

// Sort Options
enum SortOption: String, CaseIterable {
    case distance = "Distance"
    case alphabetical = "A to Z"
    case area = "Area"
    
    var localizedTitle: String {
        switch self {
        case .distance: return "filter.sort.distance".localized
        case .alphabetical: return "filter.sort.alphabetical".localized
        case .area: return "filter.sort.area".localized
        }
    }
}

// Map Preference Options
enum MapPreference: String, CaseIterable {
    case askEveryTime = "Ask Every Time"
    case appleMaps = "Apple Maps"
    case googleMaps = "Google Maps"
}

// Accent Color Options (for app-wide tint)
enum AccentColorOption: String, CaseIterable {
    case blue = "Blue"
    case green = "Green"
    case red = "Red"
    case purple = "Purple"
    case orange = "Orange"
    case teal = "Teal"
    case pink = "Pink"
    case indigo = "Indigo"
    
    var color: Color {
        switch self {
        case .blue: return .blue
        case .green: return .green
        case .red: return .red
        case .purple: return .purple
        case .orange: return .orange
        case .teal: return .teal
        case .pink: return .pink
        case .indigo: return .indigo
        }
    }
}

// Area Filter Options
enum AreaFilter: String, CaseIterable {
    case all = "All Areas"
    case financialDistrict = "Financial District"
    case soma = "SOMA"
    case mission = "Mission"
    case embarcadero = "Embarcadero"
    
    var localizedTitle: String {
        switch self {
        case .all: return "filter.area.all".localized
        case .financialDistrict: return "filter.area.financial".localized
        case .soma: return "filter.area.soma".localized
        case .mission: return "filter.area.mission".localized
        case .embarcadero: return "filter.area.embarcadero".localized
        }
    }
}

// Visited Filter Options
enum VisitedFilter: String, CaseIterable {
    case all = "All"
    case visited = "Visited"
    case unvisited = "Not Visited"
    
    var localizedTitle: String {
        switch self {
        case .all: return "filter.visited.all".localized
        case .visited: return "filter.visited.visited".localized
        case .unvisited: return "filter.visited.unvisited".localized
        }
    }
}

/// Multi-select amenities filter (list + map). Selected options are combined with AND.
enum AmenityListFilterOption: String, CaseIterable, Hashable {
    case outdoor
    case indoor
    case outdoorWifi
    case restrooms
    case seating
    case food
    
    var localizedTitle: String {
        switch self {
        case .outdoor: return "filter.amenity.outdoor".localized
        case .indoor: return "filter.amenity.indoor".localized
        case .outdoorWifi: return "filter.amenity.outdoor_wifi".localized
        case .restrooms: return "filter.amenity.restrooms".localized
        case .seating: return "amenity.seating".localized
        case .food: return "filter.amenity.food".localized
        }
    }
    
    var systemImageName: String {
        switch self {
        case .outdoor: return "sun.max.fill"
        case .indoor: return "building.2.fill"
        case .outdoorWifi: return "wifi"
        case .restrooms: return "toilet.fill"
        case .seating: return "chair.fill"
        case .food: return "fork.knife"
        }
    }
}

// Helper function to determine area from location
func getAreaForLocation(_ location: POPOSLocation) -> AreaFilter {
    let address = location.address.lowercased()
    let description = location.description.lowercased()
    let name = location.name.lowercased()
    
    // Check for Embarcadero (waterfront area)
    if address.contains("embarcadero") || name.contains("embarcadero") || 
       description.contains("embarcadero") || 
       address.contains("spear") && (address.contains("201") || address.contains("160")) ||
       description.contains("waterfront") || description.contains("embarcadero area") {
        return .embarcadero
    }
    
    // Check for Mission (Mission Street area)
    if (address.contains("mission") || name.contains("mission")) &&
       !address.contains("embarcadero") {
        return .mission
    }
    
    // Check for SOMA (South of Market - streets like Howard, Folsom, 2nd, 3rd, etc.)
    if address.contains("howard") || address.contains("folsom") || 
       (address.contains("second") && !address.contains("222")) ||
       address.contains("third") || address.contains("stevenson") ||
       address.contains("jessie") || address.contains("clementina") ||
       description.contains("soma") || description.contains("south of market") ||
       (address.contains("first") && (address.contains("100") || address.contains("14"))) {
        return .soma
    }
    
    // Check for Financial District (default for most downtown locations)
    // Streets like California, Pine, Bush, Sansome, Montgomery, Kearny, Post, Beale
    if address.contains("california") || address.contains("pine") || 
       address.contains("bush") || address.contains("sansome") ||
       address.contains("montgomery") || address.contains("kearny") ||
       address.contains("post") || address.contains("beale") ||
       description.contains("financial district") {
        return .financialDistrict
    }
    
    // Default to Financial District for most locations
    return .financialDistrict
}

// Helper function to calculate distance in meters
func calculateDistance(from userLocation: CLLocation?, to location: POPOSLocation) -> Double? {
    guard let userLocation = userLocation,
          let lat = location.latitude,
          let lon = location.longitude else {
        return nil
    }
    let locationCoord = CLLocation(latitude: lat, longitude: lon)
    return userLocation.distance(from: locationCoord)
}

func formatDistance(_ meters: Double) -> String {
    let miles = meters / 1609.34
    if miles < 0.1 {
        return String(format: "distance.feet".localized, meters * 3.28084)
    } else {
        return String(format: "distance.miles".localized, miles)
    }
}

// Helper function to localize hours string
func localizeHours(_ hours: String) -> String {
    let hoursLower = hours.lowercased()
    
    // If 24/7, return localized version
    if hoursLower.contains("24/7") || hoursLower.contains("open at all times") || hoursLower.contains("open 24/7") {
        return "status.open_24_7".localized
    }
    
    var localized = hours
    
    // Day abbreviations mapping - use first 3 letters of localized day names
    let dayMap: [(String, String)] = [
        ("Mon", String("day.monday".localized.prefix(3))),
        ("Tue", String("day.tuesday".localized.prefix(3))),
        ("Wed", String("day.wednesday".localized.prefix(3))),
        ("Thu", String("day.thursday".localized.prefix(3))),
        ("Fri", String("day.friday".localized.prefix(3))),
        ("Sat", String("day.saturday".localized.prefix(3))),
        ("Sun", String("day.sunday".localized.prefix(3)))
    ]
    
    // Replace day abbreviations (case-insensitive)
    for (english, localizedDay) in dayMap {
        localized = localized.replacingOccurrences(of: english, with: localizedDay, options: .caseInsensitive)
    }
    
    return localized
}

// Helper function to check if location is permanently closed
func isPermanentlyClosed(_ location: POPOSLocation) -> Bool {
    return location.name == "543 Howard" || location.name == "Crocker Galleria"
}

// Helper function to check if location is open now
func isLocationOpenNow(_ location: POPOSLocation) -> Bool {
    // Permanently closed locations are never open
    if isPermanentlyClosed(location) {
        return false
    }
    
    let hours = location.hours.lowercased()
    
    // If open 24/7, always open
    if hours.contains("24/7") || hours.contains("open 24/7") {
        return true
    }
    
    // Get current date components
    let calendar = Calendar.current
    let now = Date()
    let weekday = calendar.component(.weekday, from: now) // 1 = Sunday, 2 = Monday, etc.
    let hour = calendar.component(.hour, from: now)
    let minute = calendar.component(.minute, from: now)
    let currentTimeMinutes = hour * 60 + minute
    
    // Parse hours string
    // Format examples: "Mon-Fri: 7AM-7PM", "Mon-Sat: 7AM-9PM", "Mon-Fri: 8AM-6PM"
    
    // Check if it's a weekday (Monday = 2, Friday = 6)
    let isWeekday = weekday >= 2 && weekday <= 6
    
    // Extract time range
    if let range = hours.range(of: #"\d{1,2}(AM|PM)-\d{1,2}(AM|PM)"#, options: .regularExpression) {
        let timeString = String(hours[range])
        let components = timeString.components(separatedBy: "-")
        
        if components.count == 2 {
            let openTime = parseTime(components[0].trimmingCharacters(in: .whitespaces))
            let closeTime = parseTime(components[1].trimmingCharacters(in: .whitespaces))
            
            // Check day range
            var isInDayRange = false
            if hours.contains("mon-fri") || hours.contains("mon - fri") {
                isInDayRange = isWeekday
            } else if hours.contains("mon-sat") || hours.contains("mon - sat") {
                isInDayRange = weekday >= 2 && weekday <= 7
            } else if hours.contains("mon") {
                isInDayRange = weekday == 2
            } else if hours.contains("tue") {
                isInDayRange = weekday == 3
            } else if hours.contains("wed") {
                isInDayRange = weekday == 4
            } else if hours.contains("thu") {
                isInDayRange = weekday == 5
            } else if hours.contains("fri") {
                isInDayRange = weekday == 6
            } else if hours.contains("sat") {
                isInDayRange = weekday == 7
            } else if hours.contains("sun") {
                isInDayRange = weekday == 1
            } else {
                // If no day specified, assume weekdays
                isInDayRange = isWeekday
            }
            
            if isInDayRange, let open = openTime, let close = closeTime {
                return currentTimeMinutes >= open && currentTimeMinutes <= close
            }
        }
    }
    
    // If we can't parse, default to false (conservative)
    return false
}

// Helper function to parse time string (e.g., "7AM", "7:30PM")
func parseTime(_ timeString: String) -> Int? {
    let trimmed = timeString.trimmingCharacters(in: .whitespaces).lowercased()
    var isPM = false
    
    if trimmed.contains("pm") {
        isPM = true
    }
    
    let timeOnly = trimmed.replacingOccurrences(of: "am", with: "")
        .replacingOccurrences(of: "pm", with: "")
        .trimmingCharacters(in: .whitespaces)
    
    let components = timeOnly.components(separatedBy: ":")
    guard let hourStr = components.first,
          let hour = Int(hourStr) else {
        return nil
    }
    
    let minute = components.count > 1 ? (Int(components[1]) ?? 0) : 0
    var hour24 = hour
    
    if isPM && hour != 12 {
        hour24 = hour + 12
    } else if !isPM && hour == 12 {
        hour24 = 0
    }
    
    return hour24 * 60 + minute
}

// Helper function to check if location is open 24/7
func isOpen24Hours(_ location: POPOSLocation) -> Bool {
    let hours = location.hours.lowercased()
    return hours.contains("24/7") || hours.contains("open 24/7") || hours.contains("open all the time")
}

// Helper functions for map filters
func hasRestrooms(_ location: POPOSLocation) -> Bool {
    if let restrooms = location.restrooms, !restrooms.isEmpty {
        return restrooms.lowercased() != "no"
    }
    let blob = (location.description + " " + (location.fullDescription ?? "")).lowercased()
    return blob.contains("restroom") || blob.contains("rest rooms")
}

func hasFoodService(_ location: POPOSLocation) -> Bool {
    if let food = location.foodService, !food.isEmpty, food.lowercased() != "no" {
        return true
    }
    let blob = (location.description + " " + (location.fullDescription ?? "")).lowercased()
    return blob.contains("café") || blob.contains("cafe") || blob.contains("food service") ||
        blob.contains("restaurant") || blob.contains("farmers market") || blob.contains("dining")
}

private let outdoorAmenityTokenKeywords = ["terrace", "garden", "plaza", "walkway", "atrium", "park"]

func normalizedAmenityTokens(from location: POPOSLocation) -> [String] {
    guard let raw = location.amenities, !raw.isEmpty else { return [] }
    return raw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
}

func isOutdoorAmenityMatch(_ location: POPOSLocation) -> Bool {
    let tokens = normalizedAmenityTokens(from: location)
    for token in tokens {
        for keyword in outdoorAmenityTokenKeywords {
            if token == keyword || token.contains(keyword) { return true }
        }
        if token.contains("dog"), token.contains("park") { return true }
    }
    if let t = location.type?.lowercased() {
        if t.contains("plaza") || t.contains("park") || t.contains("terrace") || t.contains("garden") { return true }
    }
    let blob = (location.description + " " + (location.fullDescription ?? "")).lowercased()
    if blob.contains("outdoor plaza") || blob.contains("urban garden") || blob.contains("public plaza") ||
        blob.contains("roof terrace") || blob.contains("view terrace") || blob.contains("outdoor alleyway") {
        return true
    }
    return false
}

func isIndoorAmenityMatch(_ location: POPOSLocation) -> Bool {
    let tokens = normalizedAmenityTokens(from: location)
    if tokens.contains(where: { $0 == "indoor" || $0.contains("greenhouse") }) { return true }
    if let t = location.type?.lowercased(), t.contains("indoor") { return true }
    let blob = (location.description + " " + (location.fullDescription ?? "")).lowercased()
    if blob.contains("indoor park") || blob.contains("greenhouse-style") || blob.contains("greenhouse style") {
        return true
    }
    return false
}

func hasWiFiAmenity(_ location: POPOSLocation) -> Bool {
    let a = location.amenities?.lowercased() ?? ""
    if a.contains("wifi") || a.contains("wi-fi") { return true }
    let blob = (location.description + " " + (location.fullDescription ?? "")).lowercased()
    return blob.contains("wi-fi") || blob.contains("wifi")
}

func matchesAmenityListFilter(_ location: POPOSLocation, _ filter: AmenityListFilterOption) -> Bool {
    switch filter {
    case .outdoor: return isOutdoorAmenityMatch(location)
    case .indoor: return isIndoorAmenityMatch(location)
    case .outdoorWifi: return hasWiFiAmenity(location) && isOutdoorAmenityMatch(location)
    case .restrooms: return hasRestrooms(location)
    case .seating: return hasSeating(location)
    case .food: return hasFoodService(location)
    }
}

func hasSeating(_ location: POPOSLocation) -> Bool {
    // Check amenities field
    if let amenities = location.amenities?.lowercased() {
        if amenities.contains("seating") {
            return true
        }
    }
    // Check description for seating mentions
    let description = location.description.lowercased()
    return description.contains("seating") || 
           description.contains("bench") || 
           description.contains("chair") || 
           description.contains("table")
}

func hasArt(_ location: POPOSLocation) -> Bool {
    // Check amenities field
    if let amenities = location.amenities?.lowercased() {
        if amenities.contains("art") {
            return true
        }
    }
    // Check description for art mentions
    let description = location.description.lowercased()
    return description.contains("art") || 
           description.contains("sculpture") || 
           description.contains("installation")
}

func hasAccessibility(_ location: POPOSLocation) -> Bool {
    if let accessibility = location.accessibility, !accessibility.isEmpty {
        return true
    }
    // Also check description for accessibility mentions
    let description = location.description.lowercased()
    return description.contains("accessible") || 
           description.contains("accessibility") ||
           description.contains("wheelchair")
}

struct ContentView: View {
    @State private var searchText = ""
    @State private var selectedLocation: POPOSLocation?
    @State private var showFilterSheet = false
    @State private var showSettingsSheet = false
    @State private var sortOption: SortOption = .distance
    @State private var areaFilter: AreaFilter = .all
    @State private var selectedAmenityFilters: Set<AmenityListFilterOption> = []
    @State private var visitedFilter: VisitedFilter = .all
    @State private var showOpenNowOnly = false
    @State private var show24HoursOnly = false
    @State private var showSurpriseMeLoading = false
    @State private var showNoLocationsMessage = false
    @State private var isSurpriseMeMode = false
    /// First paint of the home list uses skeleton rows until this elapses (single timer per session).
    @State private var showHomeInitialSkeleton = true
    @State private var homeInitialSkeletonTimerStarted = false
    @StateObject private var locationManager = LocationManager()
    
    let mockLocations = LocationDataManager.shared.allLocations
    
    var filteredLocations: [POPOSLocation] {
        var locations = mockLocations
        
        // Apply search filter
        if !searchText.isEmpty {
            locations = locations.filter { location in
                location.name.localizedCaseInsensitiveContains(searchText) ||
                location.address.localizedCaseInsensitiveContains(searchText) ||
                location.description.localizedCaseInsensitiveContains(searchText) ||
                location.hours.localizedCaseInsensitiveContains(searchText)
            }
        }
        
        // Apply area filter
        if areaFilter != .all {
            locations = locations.filter { location in
                getAreaForLocation(location) == areaFilter
            }
        }
        
        if !selectedAmenityFilters.isEmpty {
            locations = locations.filter { location in
                selectedAmenityFilters.allSatisfy { matchesAmenityListFilter(location, $0) }
            }
        }
        
        // Apply visited filter
        if visitedFilter != .all {
            locations = locations.filter { location in
                let isVisited = VisitedManager.shared.isVisited(location)
                return visitedFilter == .visited ? isVisited : !isVisited
            }
        }
        
        // Apply availability filter
        if showOpenNowOnly {
            locations = locations.filter { location in
                isLocationOpenNow(location)
            }
        }
        
        // Apply 24/7 filter
        if show24HoursOnly {
            locations = locations.filter { location in
                // Exclude permanently closed locations
                let isPermanentlyClosed = location.name == "543 Howard" || location.name == "Crocker Galleria"
                return !isPermanentlyClosed && isOpen24Hours(location)
            }
        }
        
        // Apply sorting
        switch sortOption {
        case .distance:
            // Sort by distance if location permission granted
            if let userLocation = locationManager.location {
                locations = locations.sorted { loc1, loc2 in
                    let dist1 = calculateDistance(from: userLocation, to: loc1) ?? Double.infinity
                    let dist2 = calculateDistance(from: userLocation, to: loc2) ?? Double.infinity
                    return dist1 < dist2
                }
            } else {
                // If no location, fall back to alphabetical
                locations = locations.sorted { $0.name < $1.name }
            }
        case .alphabetical:
            locations = locations.sorted { $0.name < $1.name }
        case .area:
            locations = locations.sorted { loc1, loc2 in
                let area1 = getAreaForLocation(loc1).rawValue
                let area2 = getAreaForLocation(loc2).rawValue
                if area1 == area2 {
                    return loc1.name < loc2.name
                }
                return area1 < area2
            }
        }
        
        return locations
    }
    
    // Check if any filters are active
    var hasActiveFilters: Bool {
        return areaFilter != .all ||
               !selectedAmenityFilters.isEmpty ||
               visitedFilter != .all || 
               showOpenNowOnly || 
               show24HoursOnly ||
               !searchText.isEmpty
    }
    
    // Check if device is iPad
    private var isIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }
    
    // Clear all filters to default values
    private func clearAllFilters() {
        sortOption = .distance
        areaFilter = .all
        selectedAmenityFilters = []
        visitedFilter = .all
        showOpenNowOnly = false
        show24HoursOnly = false
        searchText = ""
    }
    
    // Refresh function to update location and reload list
    @MainActor
    private func refreshLocations() async {
        // Request location update
        if locationManager.authorizationStatus == .authorizedWhenInUse || 
           locationManager.authorizationStatus == .authorizedAlways {
            locationManager.requestLocation()
        }
        // Small delay to allow location to update
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
    }
    
    // Extract iPad layout to reduce complexity
    private var iPadLayout: some View {
        ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 16) {
                        // Locations Grid or Empty State
                    if showHomeInitialSkeleton {
                        let columns = [
                            GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12)
                        ]
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(0..<6, id: \.self) { _ in
                                HomeLocationRowSkeletonView()
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                    } else if filteredLocations.isEmpty && hasActiveFilters {
                        emptyStateView
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 60)
                    } else {
                        // 2-column grid for locations
                        let columns = [
                            GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12)
                        ]
                        
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(filteredLocations) { location in
                                Button(action: {
                                    selectedLocation = location
                                }) {
                                    LocationRowView(location: location, locationManager: locationManager)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                    }
                }
                .id("top")
            }
            .scrollContentBackground(.hidden)
            .refreshable {
                await refreshLocations()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("ScrollToTop"))) { _ in
                withAnimation {
                    proxy.scrollTo("top", anchor: .top)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("SetSelectedLocation"))) { notification in
                if let location = notification.object as? POPOSLocation {
                    selectedLocation = location
                }
            }
        }
    }
    
    // Extract iPhone layout to reduce complexity
    private var iPhoneLayout: some View {
        ScrollViewReader { proxy in
            List {
                // Invisible top anchor row that `ScrollViewReader` can target on tab re-tap.
                Color.clear
                    .frame(height: 0)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .id("top")

                // Locations Section or Empty State
                Section {
                    if showHomeInitialSkeleton {
                        ForEach(0..<5, id: \.self) { _ in
                            HomeLocationRowSkeletonView()
                                .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                        }
                    } else if filteredLocations.isEmpty && hasActiveFilters {
                        emptyStateView
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 60)
                            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                            .listRowBackground(Color.clear)
                    } else {
                        ForEach(filteredLocations) { location in
                            Button(action: {
                                selectedLocation = location
                            }) {
                                LocationRowView(location: location, locationManager: locationManager)
                            }
                            .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .refreshable {
                await refreshLocations()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("SetSelectedLocation"))) { notification in
                if let location = notification.object as? POPOSLocation {
                    selectedLocation = location
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("ScrollToTop"))) { _ in
                withAnimation {
                    proxy.scrollTo("top", anchor: .top)
                }
            }
        }
    }
    
    // Extract empty state view to reduce complexity
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
                .padding(.top, 40)
            
            Text("home.empty_state.title".localized)
                .font(.headline)
                .multilineTextAlignment(.center)
                .foregroundColor(.primary)
            
            Text("home.empty_state.message".localized)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal)
            
            Button(action: {
                clearAllFilters()
            }) {
                Text("button.clear_all_filters".localized)
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .cornerRadius(12)
            }
            .padding(.horizontal, 40)
            .padding(.top, 10)
        }
    }
    
    var body: some View {
        NavigationStack {
            Group {
                if isIPad {
                    iPadLayout
                } else {
                    iPhoneLayout
                }
            }
            .navigationTitle("app.title".localized)
            .navigationBarTitleDisplayMode(.large)
            .centeredLargeTitle()
            .toolbar {
                // Settings lives on the leading edge so it's visually balanced
                // against Surprise Me + Filter on the trailing edge.
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: {
                        showSettingsSheet = true
                    }) {
                        Image(systemName: "gearshape")
                            .foregroundColor(.primary)
                    }
                    .accessibilityLabel(Text("tab.settings".localized))
                }

                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button(action: {
                        surpriseMe()
                    }) {
                        Image(systemName: "dice.fill")
                            .foregroundColor(.primary)
                    }

                    Button(action: {
                        showFilterSheet = true
                    }) {
                        Image(systemName: "slider.horizontal.3")
                            .foregroundColor(.primary)
                    }
                }
            }
            .navigationDestination(isPresented: Binding(
                get: { selectedLocation != nil },
                set: { 
                    if !$0 { 
                        selectedLocation = nil
                        isSurpriseMeMode = false
                        // Ensure tab bar is shown when navigating back
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            showTabBar()
                        }
                    } else {
                        // Hide tab bar when entering overlay
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            hideTabBar()
                        }
                    }
                }
            )) {
                if let location = selectedLocation {
                    LocationDetailView(location: location, isSurpriseMeMode: isSurpriseMeMode)
                } else {
                    EmptyView()
                }
            }
            .onChange(of: selectedLocation) { oldValue, newValue in
                if newValue != nil {
                    // Hide tab bar when entering overlay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        hideTabBar()
                    }
                }
            }
            .overlay {
                if showSurpriseMeLoading {
                    SurpriseMeLoadingDialog(
                        showNoLocationsMessage: showNoLocationsMessage,
                        onDismiss: {
                            if showNoLocationsMessage {
                                showSurpriseMeLoading = false
                                showNoLocationsMessage = false
                                // Re-enable tab bar interaction when dismissing
                                enableTabBarInteraction()
                            }
                        }
                    )
                }
            }
            .onChange(of: showSurpriseMeLoading) { oldValue, newValue in
                if newValue {
                    disableTabBarInteraction()
                } else {
                    enableTabBarInteraction()
                }
            }
            .sheet(isPresented: $showFilterSheet) {
                FilterBottomSheet(
                    sortOption: $sortOption,
                    areaFilter: $areaFilter,
                    selectedAmenityFilters: $selectedAmenityFilters,
                    visitedFilter: $visitedFilter,
                    showOpenNowOnly: $showOpenNowOnly,
                    show24HoursOnly: $show24HoursOnly,
                    locationManager: locationManager
                )
            }
            .sheet(isPresented: $showSettingsSheet) {
                SettingsView()
            }
            .onAppear {
                if !homeInitialSkeletonTimerStarted {
                    homeInitialSkeletonTimerStarted = true
                    Task {
                        try? await Task.sleep(nanoseconds: 3_000_000_000)
                        await MainActor.run {
                            withAnimation(.easeInOut(duration: 0.28)) {
                                showHomeInitialSkeleton = false
                            }
                        }
                    }
                }
                // Request location if permission granted
                if locationManager.authorizationStatus == .authorizedWhenInUse || 
                   locationManager.authorizationStatus == .authorizedAlways {
                    locationManager.requestLocation()
                }
            }
            // Tab re-tap → scroll to top is handled by each layout's own `ScrollViewReader`
            // (`iPhoneLayout` and `iPadLayout` both observe `ScrollToTop` directly).
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("TriggerRandomPOPOS"))) { _ in
                surpriseMe()
            }
        }
    }
    
    private func surpriseMe() {
        isSurpriseMeMode = true
        showSurpriseMeLoading = true
        showNoLocationsMessage = false
        
        // Disable tab bar interaction during loading
        disableTabBarInteraction()
        
        // Filter for open locations (exclude permanently closed and currently closed)
        let openLocations = mockLocations.filter { location in
            !isPermanentlyClosed(location) && isLocationOpenNow(location)
        }
        
        // Match Android: 1s before "no open" message; 3–5s random delay before picking a location
        if openLocations.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                showNoLocationsMessage = true
                enableTabBarInteraction()
            }
        } else {
            let delay = Double.random(in: 3.0...5.0)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                let randomLocation = openLocations.randomElement()!
                showSurpriseMeLoading = false
                enableTabBarInteraction()
                selectedLocation = randomLocation
            }
        }
    }
    
    // Helper functions to disable/enable tab bar interaction
    private func disableTabBarInteraction() {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first else { return }
        
        if let tabBarController = findTabBarController(in: window.rootViewController) {
            DispatchQueue.main.async {
                tabBarController.tabBar.isUserInteractionEnabled = false
            }
        }
    }
    
    private func enableTabBarInteraction() {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first else { return }
        
        if let tabBarController = findTabBarController(in: window.rootViewController) {
            DispatchQueue.main.async {
                tabBarController.tabBar.isUserInteractionEnabled = true
            }
        }
    }
    
    private func findTabBarController(in viewController: UIViewController?) -> UITabBarController? {
        if let tabBarController = viewController as? UITabBarController {
            return tabBarController
        }
        
        for child in viewController?.children ?? [] {
            if let tabBarController = findTabBarController(in: child) {
                return tabBarController
            }
        }
        
        if let presented = viewController?.presentedViewController {
            return findTabBarController(in: presented)
        }
        
        return nil
    }
    
}

/// Indeterminate ring + pulsing sparkles (single focal point—no `ProgressView` stacking on the icon).
private struct SurpriseMeLoadingRing: View {
    var tint: Color
    
    private let ringSize: CGFloat = 124
    private let lineWidth: CGFloat = 4
    /// Full rotation period (seconds), similar to Material indeterminate speed.
    private let spinPeriod: Double = 1.05
    /// Pulse period matches Android’s ~800ms each way (1.6s full cycle).
    private let pulsePeriod: Double = 1.6
    
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let rotation = (t / spinPeriod).truncatingRemainder(dividingBy: 1) * 360
            let pulse = 1.0 + 0.08 * sin(t * 2 * .pi / pulsePeriod)
            let track = Color.secondary.opacity(0.28)
            
            ZStack {
                Circle()
                    .stroke(track, lineWidth: lineWidth)
                    .frame(width: ringSize, height: ringSize)
                Circle()
                    .trim(from: 0, to: 0.27)
                    .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .frame(width: ringSize, height: ringSize)
                    .rotationEffect(.degrees(-90 + rotation))
                Image(systemName: "sparkles")
                    .font(.system(size: 56))
                    .foregroundStyle(tint)
                    .scaleEffect(pulse)
            }
            .frame(width: 140, height: 140)
        }
    }
}

// Surprise Me Loading View (aligned with Android: circular progress + pulsing sparkles)
struct SurpriseMeLoadingDialog: View {
    let showNoLocationsMessage: Bool
    let onDismiss: () -> Void
    let customMessage: String?
    
    init(showNoLocationsMessage: Bool, onDismiss: @escaping () -> Void, customMessage: String? = nil) {
        self.showNoLocationsMessage = showNoLocationsMessage
        self.onDismiss = onDismiss
        self.customMessage = customMessage
    }
    
    var body: some View {
        ZStack {
            // Semi-transparent backdrop
            Color.black.opacity(0.5)
                .ignoresSafeArea()
                .onTapGesture {
                    if showNoLocationsMessage {
                        onDismiss()
                    }
                }
            
            // Centered dialog box
            VStack(spacing: 16) {
                // Title
                Text(showNoLocationsMessage ? "surprise.dialog.no_open_title".localized : "surprise.dialog.finding_title".localized)
                    .font(.title3)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)
                
                // Content
                VStack(spacing: 16) {
                    if !showNoLocationsMessage {
                        SurpriseMeLoadingRing(tint: Color.accentColor)
                        
                        Text(customMessage ?? "surprise.dialog.discovering".localized)
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    } else {
                        Image(systemName: "location.slash")
                            .font(.system(size: 48))
                            .foregroundColor(.secondary)
                        
                        Text("surprise.no_open_locations".localized)
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity)
                
                // OK button (only shown when no locations message is displayed)
                if showNoLocationsMessage {
                    HStack {
                        Spacer()
                        Button(action: onDismiss) {
                            Text("button.ok".localized)
                                .font(.body)
                                .fontWeight(.semibold)
                                .foregroundColor(.accentColor)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                        }
                    }
                }
            }
            .padding(24)
            .background(Color(.systemBackground))
            .cornerRadius(16)
            .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 4)
            .padding(.horizontal, 40)
        }
    }
}

// Keep the old view for backward compatibility (used in LocationDetailView)
struct SurpriseMeLoadingView: View {
    let message: String
    @State private var rotationAngle: Double = 0
    @State private var scale: CGFloat = 1.0
    
    init(message: String = "surprise.finding_best".localized) {
        self.message = message
    }
    
    var body: some View {
        ZStack {
            Color(.systemBackground)
                .ignoresSafeArea()
            
            VStack(spacing: 30) {
                // Animated sparkles icon
                ZStack {
                    Image(systemName: "sparkles")
                        .font(.system(size: 80))
                        .foregroundColor(.blue)
                        .rotationEffect(.degrees(rotationAngle))
                        .scaleEffect(scale)
                    
                    Image(systemName: "sparkles")
                        .font(.system(size: 60))
                        .foregroundColor(.purple)
                        .rotationEffect(.degrees(-rotationAngle * 0.7))
                        .scaleEffect(1.0 / scale)
                }
                
                Text(message)
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }
        }
        .onAppear {
            // Rotation animation
            withAnimation(.linear(duration: 2.0).repeatForever(autoreverses: false)) {
                rotationAngle = 360
            }
            
            // Scale animation
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                scale = 1.2
            }
        }
    }
}

// Filter Bottom Sheet
struct FilterBottomSheet: View {
    @Binding var sortOption: SortOption
    @Binding var areaFilter: AreaFilter
    @Binding var selectedAmenityFilters: Set<AmenityListFilterOption>
    @Binding var visitedFilter: VisitedFilter
    @Binding var showOpenNowOnly: Bool
    @Binding var show24HoursOnly: Bool
    @ObservedObject var locationManager: LocationManager
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            Form {
                // Sort Section
                Section(header: Text("filter.sort_by".localized)) {
                    ForEach(SortOption.allCases, id: \.self) { option in
                        Button(action: {
                            sortOption = option
                        }) {
                            HStack {
                                Text(option.localizedTitle)
                                    .foregroundColor(.primary)
                                Spacer()
                                if sortOption == option {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                    
                    // Show note if distance sorting but no location
                    if sortOption == .distance && locationManager.location == nil {
                        HStack {
                            Image(systemName: "info.circle")
                                .foregroundColor(.orange)
                            Text("filter.location_permission_needed".localized)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.top, 4)
                    }
                }
                
                // Area Filter Section
                Section(header: Text("filter.area".localized)) {
                    ForEach(AreaFilter.allCases, id: \.self) { area in
                        Button(action: {
                            areaFilter = area
                        }) {
                            HStack {
                                Text(area.localizedTitle)
                                    .foregroundColor(.primary)
                                Spacer()
                                if areaFilter == area {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
                
                // Amenities (multi-select, AND)
                Section(header: Text("filter.amenities".localized)) {
                    ForEach(AmenityListFilterOption.allCases, id: \.self) { option in
                        let isSelected = selectedAmenityFilters.contains(option)
                        Button(action: {
                            var next = selectedAmenityFilters
                            if next.contains(option) {
                                next.remove(option)
                            } else {
                                next.insert(option)
                            }
                            selectedAmenityFilters = next
                        }) {
                            HStack {
                                Image(systemName: option.systemImageName)
                                    .foregroundStyle(isSelected ? Color.blue : Color.primary)
                                    .frame(width: 24)
                                Text(option.localizedTitle)
                                    .foregroundStyle(isSelected ? Color.blue : Color.primary)
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.blue)
                                }
                            }
                        }
                    }
                }
                
                // Visited Filter Section
                Section(header: Text("filter.visited_status".localized)) {
                    ForEach(VisitedFilter.allCases, id: \.self) { filter in
                        Button(action: {
                            visitedFilter = filter
                        }) {
                            HStack {
                                Text(filter.localizedTitle)
                                    .foregroundColor(.primary)
                                Spacer()
                                if visitedFilter == filter {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
                
                // Availability Filter Section
                Section(header: Text("filter.availability".localized)) {
                    Toggle(isOn: $showOpenNowOnly) {
                        HStack {
                            Image(systemName: "clock.fill")
                                .foregroundColor(.blue)
                            Text("filter.show_open_now".localized)
                        }
                    }
                    
                    Toggle(isOn: $show24HoursOnly) {
                        HStack {
                            Image(systemName: "clock.badge.fill")
                                .foregroundColor(.blue)
                            Text("Open 24/7")
                        }
                    }
                }
            }
            .listSectionSpacing(.compact)
            .contentMargins(.vertical, 4, for: .scrollContent)
            .navigationTitle("filter.title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityLabel(Text("button.done".localized))
                }
            }
        }
        .presentationDetents([.fraction(0.8), .large])
        .presentationDragIndicator(.visible)
    }
}

// Map Filter Bottom Sheet
struct MapFilterBottomSheet: View {
    @Binding var neighborhoodFilter: AreaFilter
    @Binding var selectedAmenityFilters: Set<AmenityListFilterOption>
    @Binding var hasArtFilter: Bool
    @Binding var hasAccessibilityFilter: Bool
    @Binding var isOpenNowFilter: Bool
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            Form {
                // Neighborhood Filter Section
                Section(header: Text("filter.area".localized)) {
                    ForEach(AreaFilter.allCases, id: \.self) { area in
                        Button(action: {
                            neighborhoodFilter = area
                        }) {
                            HStack {
                                Text(area.localizedTitle)
                                    .foregroundColor(.primary)
                                Spacer()
                                if neighborhoodFilter == area {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
                
                Section(header: Text("filter.amenities".localized)) {
                    ForEach(AmenityListFilterOption.allCases, id: \.self) { option in
                        let isSelected = selectedAmenityFilters.contains(option)
                        Button(action: {
                            var next = selectedAmenityFilters
                            if next.contains(option) {
                                next.remove(option)
                            } else {
                                next.insert(option)
                            }
                            selectedAmenityFilters = next
                        }) {
                            HStack {
                                Image(systemName: option.systemImageName)
                                    .foregroundStyle(isSelected ? Color.blue : Color.primary)
                                    .frame(width: 24)
                                Text(option.localizedTitle)
                                    .foregroundStyle(isSelected ? Color.blue : Color.primary)
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.blue)
                                }
                            }
                        }
                    }
                }
                
                // Types Section
                Section(header: Text("filter.types".localized)) {
                    Toggle(isOn: $hasArtFilter) {
                        HStack {
                            Image(systemName: "paintbrush.fill")
                                .foregroundColor(.purple)
                            Text("amenity.art".localized)
                        }
                    }
                    
                    Toggle(isOn: $hasAccessibilityFilter) {
                        HStack {
                            Image(systemName: "figure.roll")
                                .foregroundColor(.purple)
                            Text("detail.accessible".localized)
                        }
                    }
                }
                
                // Open Now Section
                Section(header: Text("filter.availability_label".localized)) {
                    Toggle(isOn: $isOpenNowFilter) {
                        HStack {
                            Image(systemName: "clock.fill")
                                .foregroundColor(.blue)
                            Text("filter.open_now_label".localized)
                        }
                    }
                }
            }
            .listSectionSpacing(.compact)
            .contentMargins(.vertical, 4, for: .scrollContent)
            .navigationTitle("filter.title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityLabel(Text("button.done".localized))
                }
            }
        }
        .presentationDetents([.fraction(0.8), .large])
        .presentationDragIndicator(.visible)
    }
}

// Image cache for performance
class ImageCache {
    static let shared = ImageCache()
    private var cache: [String: UIImage] = [:]
    private let queue = DispatchQueue(label: "imageCache")
    
    func get(key: String) -> UIImage? {
        return queue.sync { cache[key] }
    }
    
    func set(key: String, image: UIImage) {
        queue.async { [weak self] in
            self?.cache[key] = image
        }
    }
}

/// Placeholder card matching `LocationRowView` layout for the home tab initial load.
private struct HomeLocationRowSkeletonView: View {
    @State private var shimmerPhase: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.systemGray5))
                .frame(height: 200)
                .overlay {
                    GeometryReader { geo in
                        LinearGradient(
                            colors: [
                                .clear,
                                Color.white.opacity(0.22),
                                .clear
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: geo.size.width * 0.45)
                        .offset(x: shimmerPhase * (geo.size.width + geo.size.width * 0.45))
                        .blendMode(.plusLighter)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .onAppear {
                    withAnimation(.easeInOut(duration: 1.35).repeatForever(autoreverses: false)) {
                        shimmerPhase = 1
                    }
                }

            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 12) {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color(.systemGray5))
                        .frame(width: 160, height: 20)
                    Spacer()
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(.systemGray5))
                        .frame(width: 76, height: 30)
                }
                VStack(alignment: .leading, spacing: 12) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color(.systemGray5))
                        .frame(height: 15)
                        .frame(maxWidth: .infinity)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color(.systemGray5))
                        .frame(width: 130, height: 14)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color(.systemGray5))
                        .frame(height: 13)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(16)
            .background(Color(.systemGray6).opacity(0.5))
        }
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("home.loading".localized))
    }
}

struct LocationRowView: View {
    let location: POPOSLocation
    @ObservedObject var locationManager: LocationManager
    @State private var loadedImage: UIImage?
    @ObservedObject private var favoritesManager = FavoritesManager.shared
    @ObservedObject private var visitedManager = VisitedManager.shared
    @State private var showReviewDetails = false
    
    // Check if this location is permanently closed
    private var isPermanentlyClosed: Bool {
        location.name == "543 Howard" || location.name == "Crocker Galleria"
    }
    
    // Check if location is currently open
    private var isCurrentlyOpen: Bool {
        // Permanently closed locations are never open
        if isPermanentlyClosed {
            return false
        }
        let hours = location.hours.lowercased()
        
        // If 24/7, always open
        if hours.contains("24/7") || hours.contains("open at all times") || hours.contains("open 24/7") {
            return true
        }
        
        // Parse hours to determine if currently open
        let calendar = Calendar.current
        let now = Date()
        let currentDay = calendar.component(.weekday, from: now) // 1 = Sunday, 2 = Monday, etc.
        let currentHour = calendar.component(.hour, from: now)
        let currentMinute = calendar.component(.minute, from: now)
        let currentTime = currentHour * 60 + currentMinute // minutes since midnight
        
        // Parse hours string (e.g., "Mon-Fri: 8AM-6PM")
        let dayMap: [String: Int] = [
            "sun": 1, "sunday": 1,
            "mon": 2, "monday": 2, "m": 2,
            "tue": 3, "tuesday": 3, "t": 3,
            "wed": 4, "wednesday": 4, "w": 4,
            "thu": 5, "thursday": 5, "th": 5, "r": 5,
            "fri": 6, "friday": 6, "f": 6,
            "sat": 7, "saturday": 7, "s": 7
        ]
        
        // Try to parse time range
        if let regex = try? NSRegularExpression(pattern: #"([A-Za-z]+)-([A-Za-z]+):\s*([\d:APM\s-]+)"#, options: .caseInsensitive),
           let match = regex.firstMatch(in: location.hours, range: NSRange(location.hours.startIndex..., in: location.hours)) {
            let startDayStr = String(location.hours[Range(match.range(at: 1), in: location.hours)!]).lowercased()
            let endDayStr = String(location.hours[Range(match.range(at: 2), in: location.hours)!]).lowercased()
            let timeStr = String(location.hours[Range(match.range(at: 3), in: location.hours)!]).trimmingCharacters(in: .whitespaces)
            
            guard let startDay = dayMap[startDayStr],
                  let endDay = dayMap[endDayStr] else {
                return false
            }
            
            // Check if current day is in range
            let dayInRange = (startDay <= endDay && currentDay >= startDay && currentDay <= endDay) ||
                            (startDay > endDay && (currentDay >= startDay || currentDay <= endDay))
            
            if !dayInRange {
                return false
            }
            
            // Parse time (e.g., "8AM-6PM")
            if let timeRange = parseTimeRange(timeStr) {
                return currentTime >= timeRange.start && currentTime <= timeRange.end
            }
        }
        
        return false
    }
    
    private func parseTimeRange(_ timeStr: String) -> (start: Int, end: Int)? {
        // Parse format like "8AM-6PM" or "8:00AM-6:00PM"
        let pattern = #"(\d{1,2}):?(\d{2})?\s*(AM|PM)\s*-\s*(\d{1,2}):?(\d{2})?\s*(AM|PM)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: timeStr, range: NSRange(timeStr.startIndex..., in: timeStr)) else {
            return nil
        }
        
        let startHourStr = String(timeStr[Range(match.range(at: 1), in: timeStr)!])
        let startMinStr = match.range(at: 2).location != NSNotFound ? String(timeStr[Range(match.range(at: 2), in: timeStr)!]) : "0"
        let startPeriod = String(timeStr[Range(match.range(at: 3), in: timeStr)!]).uppercased()
        
        let endHourStr = String(timeStr[Range(match.range(at: 4), in: timeStr)!])
        let endMinStr = match.range(at: 5).location != NSNotFound ? String(timeStr[Range(match.range(at: 5), in: timeStr)!]) : "0"
        let endPeriod = String(timeStr[Range(match.range(at: 6), in: timeStr)!]).uppercased()
        
        guard let startHour = Int(startHourStr),
              let startMin = Int(startMinStr),
              let endHour = Int(endHourStr),
              let endMin = Int(endMinStr) else {
            return nil
        }
        
        var startMinutes = startHour % 12 * 60 + startMin
        if startPeriod == "PM" && startHour != 12 {
            startMinutes += 12 * 60
        }
        if startPeriod == "AM" && startHour == 12 {
            startMinutes = startMin
        }
        
        var endMinutes = endHour % 12 * 60 + endMin
        if endPeriod == "PM" && endHour != 12 {
            endMinutes += 12 * 60
        }
        if endPeriod == "AM" && endHour == 12 {
            endMinutes = endMin
        }
        
        return (startMinutes, endMinutes)
    }
    
    // Get hours for current day or next day if closed
    private var displayHours: String {
        return localizeHours(location.hours)
    }
    
    private var imagePath: String? {
        let components = location.imageName.split(separator: "/")
        let filename = String(components.last!)
        
        // Try different path combinations to find the image
        // Method 1: With full directory structure (if added as folder reference)
        if components.count >= 2 {
            let directory = components.dropLast().joined(separator: "/")
            
            if let path = Bundle.main.path(forResource: filename, ofType: "jpg", inDirectory: directory) {
                return path
            }
            if let path = Bundle.main.path(forResource: filename, ofType: "jpeg", inDirectory: directory) {
                return path
            }
        }
        
        // Method 2: Try with assets/ prefix
        if let path = Bundle.main.path(forResource: "assets/\(location.imageName)", ofType: "jpg") {
            return path
        }
        if let path = Bundle.main.path(forResource: "assets/\(location.imageName)", ofType: "jpeg") {
            return path
        }
        
        // Method 3: Just the filename (if Xcode flattened the structure)
        if let path = Bundle.main.path(forResource: filename, ofType: "jpg") {
            return path
        }
        if let path = Bundle.main.path(forResource: filename, ofType: "jpeg") {
            return path
        }
        
        // Method 4: Try with full path as resource name
        if let path = Bundle.main.path(forResource: location.imageName, ofType: "jpg") {
            return path
        }
        if let path = Bundle.main.path(forResource: location.imageName, ofType: "jpeg") {
            return path
        }
        
        return nil
    }
    
    private func loadImageAsync() {
        // Locations without bundled imagery render the "Image Coming Soon" placeholder.
        guard location.hasBundledImage else { return }

        // Check cache first
        if let cached = ImageCache.shared.get(key: location.imageName) {
            loadedImage = cached
            return
        }
        
        // Load on background thread
        DispatchQueue.global(qos: .userInitiated).async {
            guard let path = self.imagePath,
                  let originalImage = UIImage(contentsOfFile: path) else {
                return
            }
            
            // Resize image for better performance (max width 800px)
            let maxWidth: CGFloat = 800
            let scale = min(1.0, maxWidth / originalImage.size.width)
            let newSize = CGSize(width: originalImage.size.width * scale, height: originalImage.size.height * scale)
            
            UIGraphicsBeginImageContextWithOptions(newSize, false, 0.0)
            originalImage.draw(in: CGRect(origin: .zero, size: newSize))
            let resizedImage = UIGraphicsGetImageFromCurrentImageContext()
            UIGraphicsEndImageContext()
            
            if let resized = resizedImage {
                // Cache the resized image
                ImageCache.shared.set(key: self.location.imageName, image: resized)
                
                // Update UI on main thread
                DispatchQueue.main.async {
                    self.loadedImage = resized
                }
            }
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Image
            ZStack {
                if !location.hasBundledImage {
                    LocationImagePlaceholderView()
                        .frame(height: 200)
                        .cornerRadius(12, corners: [.topLeft, .topRight])
                } else if let image = loadedImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(height: 200)
                        .clipped()
                        .cornerRadius(12, corners: [.topLeft, .topRight])
                } else {
                    Rectangle()
                        .fill(Color(.systemGray5))
                        .frame(height: 200)
                        .cornerRadius(12, corners: [.topLeft, .topRight])
                        .overlay(
        VStack {
                                Image(systemName: "photo")
                                    .font(.system(size: 50))
                                    .foregroundColor(.secondary)
                                Text("home.loading".localized)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        )
                        .onAppear {
                            loadImageAsync()
                        }
                }
                
                // Heart button overlay in top right
                VStack {
                    HStack {
                        Spacer()
                        Button(action: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                favoritesManager.toggleFavorite(location)
                            }
                        }) {
                            Image(systemName: favoritesManager.isFavorite(location) ? "heart.fill" : "heart")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundColor(favoritesManager.isFavorite(location) ? .red : .white)
                                .shadow(color: Color.black.opacity(0.3), radius: 2, x: 0, y: 1)
                        }
                        .buttonStyle(PlainButtonStyle())
                        .padding(12)
                    }
                    Spacer()
                }
            }
            
            // Content below image with lighter background
            VStack(alignment: .leading, spacing: 16) {
                // Name and Status in same row
                HStack(alignment: .center, spacing: 12) {
                    Text(location.localizedName)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    HStack(spacing: 8) {
                        // Rating display - compact, next to title
                        if let rating = location.rating, location.reviewCount != nil {
                            Button(action: {
                                showReviewDetails = true
                            }) {
                                HStack(spacing: 4) {
                                    Text(String(format: "%.1f", rating))
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.primary)
                                    
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 12))
                                        .foregroundColor(.yellow)
                                }
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        
                        // Open/Closed status button - aligned with name
                        Text(isPermanentlyClosed ? "status.permanently_closed".localized : (isCurrentlyOpen ? "status.open".localized : "status.closed".localized))
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(isPermanentlyClosed ? Color.red : (isCurrentlyOpen ? Color.green : Color.red))
                            .cornerRadius(8)
                    }
                }
                
                // Address, Distance, Hours
                VStack(alignment: .leading, spacing: 12) {
                    // Address
                    Text(location.address)
                        .font(.subheadline)
                        .foregroundColor(.primary)
                    
                    // Distance with map icon - only show if location is available and authorized
                    if let userLocation = locationManager.location,
                       locationManager.authorizationStatus == .authorizedWhenInUse || locationManager.authorizationStatus == .authorizedAlways,
                       let distance = calculateDistance(from: userLocation, to: location) {
                        HStack(spacing: 6) {
                            Image(systemName: "mappin.circle.fill")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text(formatDistance(distance))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    // Hours - clean and simple
                    Text(displayHours)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }
            .padding(16)
            .background(Color(.systemGray6).opacity(0.5)) // Lighter background to distinguish cards
        }
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 2)
        .sheet(isPresented: $showReviewDetails) {
            if let rating = location.rating, let reviewCount = location.reviewCount {
                ReviewDetailsSheet(rating: rating, reviewCount: reviewCount)
            }
        }
    }
}

// Extension to round specific corners
// Review Details Sheet
struct ReviewDetailsSheet: View {
    let rating: Double
    let reviewCount: Int
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                // Large rating display
                VStack(spacing: 12) {
                    HStack(spacing: 8) {
                        Text(String(format: "%.1f", rating))
                            .font(.system(size: 48, weight: .bold))
                            .foregroundColor(.primary)
                        
                        Image(systemName: "star.fill")
                            .font(.system(size: 32))
                            .foregroundColor(.yellow)
                    }
                    
                    // Star rating
                    HStack(spacing: 4) {
                        ForEach(0..<5) { index in
                            let starValue = Double(index) + 1.0
                            if starValue <= rating {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 24))
                                    .foregroundColor(.yellow)
                            } else if starValue - 0.5 <= rating {
                                Image(systemName: "star.lefthalf.fill")
                                    .font(.system(size: 24))
                                    .foregroundColor(.yellow)
                            } else {
                                Image(systemName: "star")
                                    .font(.system(size: 24))
                                    .foregroundColor(.yellow.opacity(0.3))
                            }
                        }
                    }
                }
                .padding(.top, 4)
                
                // Review count
                Text("detail.reviews_count".localized(with: reviewCount))
                    .font(.title2)
                    .foregroundColor(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
            .navigationTitle("detail.rating_reviews".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("button.done".localized) {
                        dismiss()
                    }
                }
            }
        }
        .presentationSizing(.fitted)
        .presentationDragIndicator(.visible)
    }
}

extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
}

struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity
    var corners: UIRectCorner = .allCorners

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

/// SF Symbol for a single amenity token on the location detail screen (icon above localized label).
func localizedDetailAmenityTitle(_ amenity: String) -> String {
    let key = "amenity.\(amenity.lowercased().replacingOccurrences(of: " ", with: "_"))"
    let bundle = LanguageManager.shared.bundle
    let localized = NSLocalizedString(key, bundle: bundle, comment: "")
    return localized == key ? amenity : localized
}

func detailAmenitySystemImage(for rawAmenity: String) -> String {
    let t = rawAmenity.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    if t.contains("wi-fi") || t.contains("wifi") { return "wifi" }
    if t.contains("greenhouse") { return "house.fill" }
    if t == "indoor" || (t.contains("indoor") && !t.contains("outdoor")) { return "house.fill" }
    if t.contains("dog"), t.contains("park") { return "pawprint.fill" }
    if t.contains("seat") || t.contains("bench") { return "chair.fill" }
    if t.contains("art") { return "paintpalette.fill" }
    if t.contains("walkway") { return "figure.walk" }
    if t.contains("terrace") || t.contains("plaza") || t.contains("garden") || t.contains("atrium") { return "tree.fill" }
    if t == "park" || t.hasSuffix(" park") { return "tree.fill" }
    if t.contains("kid") || t.contains("child") || t.contains("good for") { return "figure.and.child.holdinghands" }
    if t.contains("light") { return "lightbulb.fill" }
    if t.contains("water") { return "drop.fill" }
    if t.contains("trash") { return "trash.fill" }
    return "leaf.fill"
}

private struct DetailAmenityIconColumn: View {
    let systemImage: String
    let title: String
    
    var body: some View {
        VStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(.primary)
                .frame(height: 40)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: 68, idealWidth: 82, maxWidth: 100)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Tracks the bottom of the in-content title in screen coordinates so the inline nav-bar
/// title can fade in exactly when it scrolls past — matches the standard iOS Settings /
/// Photos detail-screen behavior.
private struct LocationDetailTitleOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = .greatestFiniteMagnitude
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

// Location Detail View
struct LocationDetailView: View {
    @State private var currentLocation: POPOSLocation
    let isSurpriseMeMode: Bool
    @State private var currentImageIndex = 0
    @State private var loadedImages: [UIImage] = []
    @State private var isHoursExpanded = false
    @State private var reloadCount = 0
    @State private var showReloadMessage = false
    @State private var reloadMessage = "surprise.finding_best".localized
    @State private var showReloadLoading = false
    @State private var showNoLocationsMessage = false
    @State private var showReviewDetails = false
    @State private var showsNavBarTitle = false
    @ObservedObject private var favoritesManager = FavoritesManager.shared
    @ObservedObject private var visitedManager = VisitedManager.shared
    @Environment(\.dismiss) var dismiss
    
    // Check if device is iPad
    private var isIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }
    
    // Image height - larger on iPad for better visibility
    private var imageHeight: CGFloat {
        isIPad ? 500 : 300
    }
    
    // Computed property for easier access
    private var location: POPOSLocation {
        currentLocation
    }
    
    // Check if this location is permanently closed
    private var isPermanentlyClosed: Bool {
        location.name == "543 Howard" || location.name == "Crocker Galleria"
    }
    
    // Get the banner message for permanently closed locations
    private var permanentlyClosedMessage: String {
        if location.name == "543 Howard" {
            return "detail.closed.543_howard".localized
        } else if location.name == "Crocker Galleria" {
            return "detail.closed.crocker_galleria".localized
        }
        return ""
    }
    
    // Progressive reload messages - get funnier with more clicks
    private var reloadMessages: [String] {
        [
            "surprise.reload.1".localized,
            "surprise.reload.2".localized,
            "surprise.reload.3".localized,
            "surprise.reload.4".localized,
            "surprise.reload.5".localized,
            "surprise.reload.6".localized,
            "surprise.reload.7".localized,
            "surprise.reload.8".localized,
            "surprise.reload.9".localized,
            "surprise.reload.10".localized,
            "surprise.reload.11".localized,
            "surprise.reload.12".localized,
            "surprise.reload.13".localized,
            "surprise.reload.14".localized
        ]
    }
    
    init(location: POPOSLocation, isSurpriseMeMode: Bool = false) {
        self._currentLocation = State(initialValue: location)
        self.isSurpriseMeMode = isSurpriseMeMode
    }
    
    // Check if hours are 24/7
    private var is24Hours: Bool {
        let hoursLower = location.hours.lowercased()
        return hoursLower.contains("24/7") || hoursLower.contains("open at all times") || hoursLower.contains("open 24/7")
    }
    
    // Get current day name
    private var currentDayName: String {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: Date())
        // Keep English names for dictionary keys
        let dayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        return dayNames[weekday - 1] // weekday is 1-7, array is 0-6
    }
    
    // Helper to localize day names for display
    private func localizeDayName(_ englishDayName: String) -> String {
        let dayMap: [String: String] = [
            "Sunday": "day.sunday".localized,
            "Monday": "day.monday".localized,
            "Tuesday": "day.tuesday".localized,
            "Wednesday": "day.wednesday".localized,
            "Thursday": "day.thursday".localized,
            "Friday": "day.friday".localized,
            "Saturday": "day.saturday".localized
        ]
        return dayMap[englishDayName] ?? englishDayName
    }
    
    // Get status text (e.g., "Closed - Opens Monday at 7:00 AM" or "Open until 7:00 PM")
    private var statusText: String {
        if isPermanentlyClosed {
            return "status.permanently_closed".localized
        }
        if is24Hours {
            return "status.open_24_7".localized
        }
        
        let calendar = Calendar.current
        let now = Date()
        let currentDay = calendar.component(.weekday, from: now) // 1 = Sunday, 2 = Monday, etc.
        let currentHour = calendar.component(.hour, from: now)
        let currentMinute = calendar.component(.minute, from: now)
        let currentTime = currentHour * 60 + currentMinute // minutes since midnight
        
        let dayHours = parseHoursByDay()
        // Keep English names for dictionary keys
        let dayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        let dayIndexMap: [String: Int] = [
            "Sunday": 1, "Monday": 2, "Tuesday": 3, "Wednesday": 4,
            "Thursday": 5, "Friday": 6, "Saturday": 7
        ]
        
        // Check if currently open
        let todayHours = dayHours[currentDayName] ?? "status.closed".localized
        if todayHours != "status.closed".localized {
            // Parse today's hours to see if we're within the time range
            if let timeRange = parseTimeRangeFromHours(todayHours) {
                if currentTime >= timeRange.start && currentTime <= timeRange.end {
                    // Currently open - show closing time
                    let closeTime = formatMinutesToTime(timeRange.end)
                    return String(format: "status.open_until".localized, closeTime)
                } else if currentTime < timeRange.start {
                    // Opens later today
                    let openTime = formatMinutesToTime(timeRange.start)
                    return String(format: "status.closed_opens_today".localized, openTime)
                } else {
                    // Closed for today, find next open day
                    return findNextOpenDay(currentDay: currentDay, dayHours: dayHours, dayNames: dayNames, dayIndexMap: dayIndexMap)
                }
            }
        }
        
        // Currently closed - find next open day
        return findNextOpenDay(currentDay: currentDay, dayHours: dayHours, dayNames: dayNames, dayIndexMap: dayIndexMap)
    }
    
    // Determine if status should be green (open) or red (closed)
    private var isStatusOpen: Bool {
        if isPermanentlyClosed {
            return false
        }
        if is24Hours {
            return true
        }
        
        let calendar = Calendar.current
        let now = Date()
        let currentHour = calendar.component(.hour, from: now)
        let currentMinute = calendar.component(.minute, from: now)
        let currentTime = currentHour * 60 + currentMinute
        
        let dayHours = parseHoursByDay()
        let todayHours = dayHours[currentDayName] ?? "status.closed".localized
        
        if todayHours != "status.closed".localized {
            if let timeRange = parseTimeRangeFromHours(todayHours) {
                return currentTime >= timeRange.start && currentTime <= timeRange.end
            }
        }
        
        return false
    }
    
    private func findNextOpenDay(currentDay: Int, dayHours: [String: String], dayNames: [String], dayIndexMap: [String: Int]) -> String {
        // Check remaining days this week (starting from tomorrow)
        for i in 1..<7 {
            let nextDayIndex = (currentDay + i - 1) % 7
            let nextDayName = dayNames[nextDayIndex]
            if let hours = dayHours[nextDayName], hours != "status.closed".localized {
                if let timeRange = parseTimeRangeFromHours(hours) {
                    let openTime = formatMinutesToTime(timeRange.start)
                    // Localize the day name for display
                    let localizedDayName = localizeDayName(nextDayName)
                    return String(format: "status.closed_opens_day".localized, localizedDayName, openTime)
                } else {
                    // If we can't parse time, just show the day
                    let localizedDayName = localizeDayName(nextDayName)
                    return String(format: "status.closed_opens_day_no_time".localized, localizedDayName)
                }
            }
        }
        return "status.closed".localized
    }
    
    // Get today's hours for display
    private var todayHoursText: String {
        let dayHours = parseHoursByDay()
        let todayHours = dayHours[currentDayName] ?? "status.closed".localized
        if todayHours == "status.closed".localized {
            return localizeHours(location.hours)
        }
        return String(format: "status.today".localized, todayHours)
    }
    
    private func parseTimeRangeFromHours(_ hoursStr: String) -> (start: Int, end: Int)? {
        // Parse format like "8AM-6PM" or "8:00AM-6:00PM"
        let pattern = #"(\d{1,2}):?(\d{2})?\s*(AM|PM)\s*[-–]\s*(\d{1,2}):?(\d{2})?\s*(AM|PM)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: hoursStr, range: NSRange(hoursStr.startIndex..., in: hoursStr)) else {
            return nil
        }
        
        let startHourStr = String(hoursStr[Range(match.range(at: 1), in: hoursStr)!])
        let startMinStr = match.range(at: 2).location != NSNotFound ? String(hoursStr[Range(match.range(at: 2), in: hoursStr)!]) : "0"
        let startPeriod = String(hoursStr[Range(match.range(at: 3), in: hoursStr)!]).uppercased()
        
        let endHourStr = String(hoursStr[Range(match.range(at: 4), in: hoursStr)!])
        let endMinStr = match.range(at: 5).location != NSNotFound ? String(hoursStr[Range(match.range(at: 5), in: hoursStr)!]) : "0"
        let endPeriod = String(hoursStr[Range(match.range(at: 6), in: hoursStr)!]).uppercased()
        
        guard let startHour = Int(startHourStr),
              let startMin = Int(startMinStr),
              let endHour = Int(endHourStr),
              let endMin = Int(endMinStr) else {
            return nil
        }
        
        var startMinutes = startHour % 12 * 60 + startMin
        if startPeriod == "PM" && startHour != 12 {
            startMinutes += 12 * 60
        }
        if startPeriod == "AM" && startHour == 12 {
            startMinutes = startMin
        }
        
        var endMinutes = endHour % 12 * 60 + endMin
        if endPeriod == "PM" && endHour != 12 {
            endMinutes += 12 * 60
        }
        if endPeriod == "AM" && endHour == 12 {
            endMinutes = endMin
        }
        
        return (startMinutes, endMinutes)
    }
    
    private func formatMinutesToTime(_ minutes: Int) -> String {
        let hours = minutes / 60
        let mins = minutes % 60
        let period = hours >= 12 ? "PM" : "AM"
        let displayHour = hours > 12 ? hours - 12 : (hours == 0 ? 12 : hours)
        if mins == 0 {
            return "\(displayHour):00 \(period)"
        } else {
            return "\(displayHour):\(String(format: "%02d", mins)) \(period)"
        }
    }
    
    // Parse hours into day-by-day breakdown
    private func parseHoursByDay() -> [String: String] {
        let hours = location.hours
        var dayHours: [String: String] = [:]
        
        // Keep English names for dictionary keys
        let dayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        
        // If it's 24/7, set all days to 24/7
        if is24Hours {
            for day in dayNames {
                dayHours[day] = "status.open_24_7".localized
            }
            return dayHours
        }
        
        // Initialize all days as "Closed"
        for day in dayNames {
            dayHours[day] = "status.closed".localized
        }
        
        // Check for "Daily:" or "Daily" format (e.g., "Daily: 8AM-10PM")
        let dailyPattern = #"^(Daily:?\s*)(.+)$"#
        if let regex = try? NSRegularExpression(pattern: dailyPattern, options: .caseInsensitive),
           let match = regex.firstMatch(in: hours, range: NSRange(hours.startIndex..., in: hours)) {
            let timeOnly = String(hours[Range(match.range(at: 2), in: hours)!]).trimmingCharacters(in: .whitespaces)
            // Apply the time to all days, removing "Daily" prefix
            for day in dayNames {
                dayHours[day] = timeOnly
            }
            return dayHours
        }
        
        let dayMap: [String: Int] = [
            "sun": 0, "sunday": 0,
            "mon": 1, "monday": 1, "m": 1,
            "tue": 2, "tuesday": 2, "t": 2,
            "wed": 3, "wednesday": 3, "w": 3,
            "thu": 4, "thursday": 4, "th": 4, "r": 4,
            "fri": 5, "friday": 5, "f": 5,
            "sat": 6, "saturday": 6, "s": 6
        ]
        
        var parsedRange: ClosedRange<Int>? = nil
        var timeString: String = ""
        
        // Try pattern: "Mon-Fri: 8AM-6PM" or "Monday-Friday: 8AM-6PM"
        if let regex = try? NSRegularExpression(pattern: #"([A-Za-z]+)-([A-Za-z]+):\s*([\d:APM\s-]+)"#, options: .caseInsensitive),
           let match = regex.firstMatch(in: hours, range: NSRange(hours.startIndex..., in: hours)) {
            let startDay = String(hours[Range(match.range(at: 1), in: hours)!]).lowercased()
            let endDay = String(hours[Range(match.range(at: 2), in: hours)!]).lowercased()
            timeString = String(hours[Range(match.range(at: 3), in: hours)!]).trimmingCharacters(in: .whitespaces)
            
            if let startIndex = dayMap[startDay], let endIndex = dayMap[endDay] {
                parsedRange = startIndex...endIndex
            }
        }
        // Try pattern: "8AM - 6PM, M-F" or "8AM-6PM, M-F"
        else if let regex = try? NSRegularExpression(pattern: #"([\d:APM\s-]+),\s*([A-Za-z]+)-([A-Za-z]+)"#, options: .caseInsensitive),
                let match = regex.firstMatch(in: hours, range: NSRange(hours.startIndex..., in: hours)) {
            timeString = String(hours[Range(match.range(at: 1), in: hours)!]).trimmingCharacters(in: .whitespaces)
            let startDay = String(hours[Range(match.range(at: 2), in: hours)!]).lowercased()
            let endDay = String(hours[Range(match.range(at: 3), in: hours)!]).lowercased()
            
            if let startIndex = dayMap[startDay], let endIndex = dayMap[endDay] {
                parsedRange = startIndex...endIndex
            }
        }
        // Try pattern: "8AM-6PM M-F" or "10AM-5PM, M-F"
        else if let regex = try? NSRegularExpression(pattern: #"([\d:APM\s-]+)\s+([A-Za-z]+)-([A-Za-z]+)"#, options: .caseInsensitive),
                let match = regex.firstMatch(in: hours, range: NSRange(hours.startIndex..., in: hours)) {
            timeString = String(hours[Range(match.range(at: 1), in: hours)!]).trimmingCharacters(in: .whitespaces)
            let startDay = String(hours[Range(match.range(at: 2), in: hours)!]).lowercased()
            let endDay = String(hours[Range(match.range(at: 3), in: hours)!]).lowercased()
            
            if let startIndex = dayMap[startDay], let endIndex = dayMap[endDay] {
                parsedRange = startIndex...endIndex
            }
        }
        
        // If we successfully parsed a range, set those days to the time, others remain "Closed"
        if let range = parsedRange, !timeString.isEmpty {
            for i in range {
                dayHours[dayNames[i]] = timeString
            }
        } else {
            // If we couldn't parse, show the original hours for all days
            for day in dayNames {
                dayHours[day] = hours
            }
        }
        
        return dayHours
    }
    
    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Image Carousel
                    ZStack {
                        if !location.hasBundledImage {
                            LocationImagePlaceholderView(iconSize: 56)
                                .frame(height: imageHeight)
                                .clipped()
                        } else if !loadedImages.isEmpty {
                            TabView(selection: Binding(
                                get: { currentImageIndex },
                                set: { newValue in
                                    currentImageIndex = newValue
                                }
                            )) {
                                ForEach(0..<loadedImages.count, id: \.self) { index in
                                    Image(uiImage: loadedImages[index])
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                        .frame(height: imageHeight)
                                        .clipped()
                                        .tag(index)
                                }
                            }
                            .frame(height: imageHeight)
                            .tabViewStyle(.page(indexDisplayMode: .never))
                            .id(loadedImages.count) // Force refresh when images change
                            
                            // Navigation buttons - centered vertically
                            HStack {
                                Button(action: {
                                    withAnimation(.easeInOut(duration: 0.3)) {
                                        if currentImageIndex > 0 {
                                            currentImageIndex -= 1
                                        } else {
                                            currentImageIndex = loadedImages.count - 1
                                        }
                                    }
                                }) {
                                    Image(systemName: "chevron.left")
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundColor(.white)
                                        .frame(width: 40, height: 40)
                                        .background(Color.black.opacity(0.5))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(PlainButtonStyle())
                                .padding(.leading, 12)
                                
                                Spacer()
                                
                                Button(action: {
                                    withAnimation(.easeInOut(duration: 0.3)) {
                                        if currentImageIndex < loadedImages.count - 1 {
                                            currentImageIndex += 1
                                        } else {
                                            currentImageIndex = 0
                                        }
                                    }
                                }) {
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundColor(.white)
                                        .frame(width: 40, height: 40)
                                        .background(Color.black.opacity(0.5))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(PlainButtonStyle())
                                .padding(.trailing, 12)
                            }
                            .frame(height: imageHeight)
                            .allowsHitTesting(true)
                            
                            // Page indicator at bottom
                            VStack {
                                Spacer()
                                
                                HStack(spacing: 6) {
                                    ForEach(0..<loadedImages.count, id: \.self) { index in
                                        Capsule()
                                            .fill(index == currentImageIndex ? Color.white : Color.white.opacity(0.3))
                                            .frame(width: index == currentImageIndex ? 24 : 8, height: 4)
                                            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: currentImageIndex)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                            }
                            .frame(height: imageHeight)
                        } else {
                            Rectangle()
                                .fill(Color(.systemGray5))
                                .frame(height: imageHeight)
                                .overlay(
                                    VStack(spacing: 12) {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle())
                                        Text("home.loading_images".localized)
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                    }
                                )
                        }
                    }
                    
                    // Permanently Closed Banner
                    if isPermanentlyClosed {
                        VStack(spacing: 0) {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.white)
                                    .font(.headline)
                                Text(permanentlyClosedMessage)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(.white)
                                Spacer()
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 14)
                            .background(Color.red)
                        }
                    }
                    
                    VStack(alignment: .leading, spacing: 20) {
                        // Name with rating
                        HStack(alignment: .center, spacing: 12) {
                            Text(location.localizedName)
                                .font(.system(size: 28, weight: .bold))
                                .background(
                                    GeometryReader { titleGeo in
                                        // Track the bottom of the title in screen coordinates so we can
                                        // reveal the inline nav-bar title exactly when it scrolls past.
                                        Color.clear.preference(
                                            key: LocationDetailTitleOffsetKey.self,
                                            value: titleGeo.frame(in: .global).maxY
                                        )
                                    }
                                )
                            
                            Spacer()
                            
                            // Rating display - compact, next to title
                            if let rating = location.rating, location.reviewCount != nil {
                                Button(action: {
                                    showReviewDetails = true
                                }) {
                                    HStack(spacing: 4) {
                                        Text(String(format: "%.1f", rating))
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.primary)
                                        
                                        Image(systemName: "star.fill")
                                            .font(.system(size: 12))
                                            .foregroundColor(.yellow)
                                    }
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 20)
                        
                        // Address
                        Text(location.address)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 20)
                        
                        // Status Indicator (green if open/24/7, red if closed)
                        HStack(spacing: 6) {
                            Image(systemName: "clock.fill")
                                .font(.subheadline)
                                .foregroundColor(isStatusOpen ? .green : .red)
                            Text(statusText)
                                .font(.subheadline)
                                .foregroundColor(isStatusOpen ? .green : .red)
                        }
                        .padding(.horizontal, 20)
                        
                        // Favorite and Mark Visited buttons
                        HStack(spacing: 12) {
                            Button(action: {
                                withAnimation {
                                    favoritesManager.toggleFavorite(location)
                                }
                            }) {
                                Label("action.favorite".localized, systemImage: favoritesManager.isFavorite(location) ? "heart.fill" : "heart")
                            }
                            .buttonStyle(NativeButtonStyle(
                                isActive: favoritesManager.isFavorite(location),
                                activeColor: .red
                            ))
                            
                            Button(action: {
                                withAnimation {
                                    visitedManager.toggleVisited(location)
                                }
                            }) {
                                Label(visitedManager.isVisited(location) ? "action.visited".localized : "action.mark_visited".localized, systemImage: visitedManager.isVisited(location) ? "checkmark.circle.fill" : "checkmark.circle")
                            }
                            .buttonStyle(NativeButtonStyle(
                                isActive: visitedManager.isVisited(location),
                                activeColor: .green
                            ))
                        }
                        .padding(.horizontal, 20)
                        
                        Divider()
                            .padding(.horizontal, 20)
                        
                        // About Section
                        let descriptionToShow = !location.localizedDescription.isEmpty ? location.localizedDescription : (location.fullDescription ?? location.description)
                        if !descriptionToShow.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("detail.about_space".localized)
                                    .font(.headline)
                                    .padding(.horizontal, 20)
                                
                                Text(descriptionToShow)
                                    .font(.body)
                                    .padding(.horizontal, 20)
                            }
                            .padding(.vertical, 8)
                            
                            Divider()
                                .padding(.horizontal, 20)
                        }
                        
                        // Amenities Section - only show if there are amenities
                        let hasAmenities = (location.type != nil && !location.type!.isEmpty) ||
                                         (location.amenities != nil && !location.amenities!.isEmpty) ||
                                         (location.foodService != nil && !location.foodService!.isEmpty && location.foodService!.lowercased() != "no") ||
                                         (location.restrooms != nil && !location.restrooms!.isEmpty && location.restrooms!.lowercased() != "no") ||
                                         (location.accessibility != nil && !location.accessibility!.isEmpty)
                        
                        if hasAmenities {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("detail.amenities".localized)
                                    .font(.headline)
                                    .padding(.horizontal, 20)
                                
                                // Amenities: large icon with label below (no chip backgrounds)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(alignment: .top, spacing: 12) {
                                        if let localizedType = location.localizedType, !localizedType.isEmpty {
                                            DetailAmenityIconColumn(systemImage: "square.grid.2x2", title: localizedType)
                                        }
                                        
                                        if let amenities = location.amenities, !amenities.isEmpty {
                                            ForEach(amenities.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }, id: \.self) { amenity in
                                                DetailAmenityIconColumn(
                                                    systemImage: detailAmenitySystemImage(for: String(amenity)),
                                                    title: localizedDetailAmenityTitle(String(amenity))
                                                )
                                            }
                                        }
                                        
                                        if let foodService = location.foodService, !foodService.isEmpty && foodService.lowercased() != "no" {
                                            DetailAmenityIconColumn(systemImage: "fork.knife", title: "detail.food_service".localized)
                                        }
                                        
                                        if let restrooms = location.restrooms, !restrooms.isEmpty && restrooms.lowercased() != "no" {
                                            DetailAmenityIconColumn(systemImage: "toilet.fill", title: "detail.restrooms".localized)
                                        }
                                        
                                        if let accessibility = location.accessibility, !accessibility.isEmpty {
                                            DetailAmenityIconColumn(systemImage: "figure.roll", title: "detail.accessible".localized)
                                        }
                                    }
                                    .padding(.horizontal, 20)
                                }
                            }
                            .padding(.vertical, 8)
                            
                            Divider()
                                .padding(.horizontal, 20)
                        }
                        
                        // Hours Section (at bottom)
                        if !location.hours.isEmpty {
                            VStack(alignment: .leading, spacing: 0) {
                                if is24Hours {
                                    // Non-clickable 24/7 hours
                                    VStack(alignment: .leading, spacing: 12) {
                                        Text("detail.hours".localized)
                                            .font(.headline)
                                            .padding(.horizontal, 20)
                                        
                                        Text(localizeHours(location.hours))
                                            .font(.body)
                                            .padding(.horizontal, 20)
                                    }
                                    .padding(.vertical, 8)
                                } else {
                                    // Clickable expandable hours
                                    VStack(alignment: .leading, spacing: 0) {
                                        Button(action: {
                                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                                isHoursExpanded.toggle()
                                            }
                                        }) {
                                            HStack {
                                                Text("detail.hours".localized)
                                                    .font(.headline)
                                                    .foregroundColor(.primary)
                                                
                                                Spacer()
                                                
                                                Image(systemName: isHoursExpanded ? "chevron.up" : "chevron.down")
                                                    .font(.caption)
                                                    .foregroundColor(.secondary)
                                            }
                                            .padding(.horizontal, 20)
                                            .padding(.vertical, 12)
                                        }
                                        .buttonStyle(PlainButtonStyle())
                                        
                                        if isHoursExpanded {
                                            let dayHours = parseHoursByDay()
                                            // English names for dictionary keys
                                            let englishDayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
                                            
                                            VStack(alignment: .leading, spacing: 8) {
                                                ForEach(englishDayNames, id: \.self) { englishDay in
                                                    let isCurrentDay = englishDay == currentDayName
                                                    let localizedDay = localizeDayName(englishDay)
                                                    
                                                    HStack(spacing: 12) {
                                                        Text(localizedDay)
                                                            .font(.subheadline)
                                                            .fontWeight(isCurrentDay ? .semibold : .medium)
                                                            .foregroundColor(isCurrentDay ? .primary : .primary)
                                                            .frame(width: 110, alignment: .leading)
                                                        
                                                        Text(dayHours[englishDay] ?? localizeHours(location.hours))
                                                            .font(.subheadline)
                                                            .foregroundColor(isCurrentDay ? .primary : .secondary)
                                                        
                                                        Spacer()
                                                    }
                                                    .padding(.horizontal, 16)
                                                    .padding(.vertical, 10)
                                                    .background(
                                                        isCurrentDay ? Color.blue.opacity(0.1) : Color.clear
                                                    )
                                                    .cornerRadius(10)
                                                }
                                            }
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 8)
                                            .padding(.bottom, 12)
                                        } else {
                                            Text(todayHoursText)
                                                .font(.body)
                                                .foregroundColor(.secondary)
                                                .padding(.horizontal, 20)
                                                .padding(.bottom, 12)
                                        }
                                    }
                                }
                            }
                            
                            Divider()
                                .padding(.horizontal, 20)
                        }
                        
                        // Map Section
                        if let latitude = location.latitude, let longitude = location.longitude {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("detail.location".localized)
                                    .font(.headline)
                                    .padding(.horizontal, 20)
                                    .padding(.top, 8)
                                
                                LocationDetailMapView(
                                    latitude: latitude,
                                    longitude: longitude,
                                    name: location.localizedName
                                )
                                .frame(height: 250)
                                .cornerRadius(12)
                                .padding(.horizontal, 20)
                            }
                            .padding(.vertical, 8)
                            
                            Divider()
                                .padding(.horizontal, 20)
                        }
                        
                        // Add bottom padding for fixed bottom bar
                        Color.clear
                            .frame(height: 60)
                    }
                }
            }
            
            // Fixed Bottom Bar - positioned at absolute bottom
            VStack {
                Spacer()
                
                // Directions only (share moved to navigation bar trailing, like Android)
                Button(action: {
                    openDirections()
                }) {
                    HStack {
                        Image(systemName: "location.fill")
                        Text("button.directions".localized)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 34) // Extra padding for safe area
                .background(
                    Color(.systemBackground)
                        .shadow(color: Color.black.opacity(0.1), radius: 10, y: -5)
                )
            }
            .ignoresSafeArea(edges: .bottom)
            
            // Floating Reload Button (only in Surprise Me mode)
            if isSurpriseMeMode {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Button(action: {
                            reloadSurpriseMe()
                        }) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(width: 60, height: 60)
                                .background(
                                    LinearGradient(
                                        gradient: Gradient(colors: [Color.blue, Color.purple]),
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .clipShape(Circle())
                                .shadow(color: Color.black.opacity(0.3), radius: 8, x: 0, y: 4)
                        }
                        .padding(.trailing, 20)
                        .padding(.bottom, 120) // Above the bottom bar
                    }
                }
            }
            
        }
        .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(location.localizedName)
                        .font(.headline)
                        .lineLimit(1)
                        .opacity(showsNavBarTitle ? 1 : 0)
                        .animation(.easeInOut(duration: 0.18), value: showsNavBarTitle)
                        .accessibilityHidden(!showsNavBarTitle)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { shareLocation() }) {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundStyle(.primary)
                    }
                    .tint(.primary)
                    .accessibilityLabel("Share")
                }
            }
            .onPreferenceChange(LocationDetailTitleOffsetKey.self) { titleMaxY in
                // Inline nav bar bottom is roughly status bar + 44pt. Once the title's bottom
                // crosses above it, swap in the centered nav-bar title; below it, hide it.
                let threshold: CGFloat = 100
                let shouldShow = titleMaxY < threshold
                if shouldShow != showsNavBarTitle {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        showsNavBarTitle = shouldShow
                    }
                }
            }
            .overlay {
                if showReloadLoading {
                    SurpriseMeLoadingDialog(
                        showNoLocationsMessage: showNoLocationsMessage,
                        onDismiss: {
                            if showNoLocationsMessage {
                                showReloadLoading = false
                                showNoLocationsMessage = false
                            }
                        },
                        customMessage: showNoLocationsMessage ? nil : reloadMessage
                    )
                }
            }
        .sheet(isPresented: $showReviewDetails) {
            if let rating = location.rating, let reviewCount = location.reviewCount {
                ReviewDetailsSheet(rating: rating, reviewCount: reviewCount)
            }
        }
        .onAppear {
            loadAllImages()
        }
    }
    
    private func loadAllImages() {
        // Locations without bundled imagery render the "Image Coming Soon" placeholder.
        guard location.hasBundledImage else { return }

        DispatchQueue.global(qos: .userInitiated).async {
            let imagePaths = location.getAllImagePaths()
            var images: [UIImage] = []
            
            // Try to load each image path
            for imagePath in imagePaths {
                if let path = findImagePath(imageName: imagePath),
                   let image = UIImage(contentsOfFile: path) {
                    // Resize for performance
                    let maxWidth: CGFloat = 1200
                    let scale = min(1.0, maxWidth / image.size.width)
                    let newSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
                    
                    UIGraphicsBeginImageContextWithOptions(newSize, false, 0.0)
                    image.draw(in: CGRect(origin: .zero, size: newSize))
                    let resizedImage = UIGraphicsGetImageFromCurrentImageContext()
                    UIGraphicsEndImageContext()
                    
                    if let resized = resizedImage {
                        images.append(resized)
                    }
                }
            }
            
            DispatchQueue.main.async {
                self.loadedImages = images
                // Reset to first image when new images load
                if !images.isEmpty {
                    self.currentImageIndex = 0
                }
            }
        }
    }
    
    private func findImagePath(imageName: String) -> String? {
        let components = imageName.split(separator: "/")
        let filename = String(components.last!)
        
        // Try different path combinations to find the image (same logic as LocationRowView)
        // Method 1: With full directory structure (if added as folder reference)
        if components.count >= 2 {
            let directory = components.dropLast().joined(separator: "/")
            
            if let path = Bundle.main.path(forResource: filename, ofType: "jpg", inDirectory: directory) {
                return path
            }
            if let path = Bundle.main.path(forResource: filename, ofType: "jpeg", inDirectory: directory) {
                return path
            }
        }
        
        // Method 2: Try with assets/ prefix
        if let path = Bundle.main.path(forResource: "assets/\(imageName)", ofType: "jpg") {
            return path
        }
        if let path = Bundle.main.path(forResource: "assets/\(imageName)", ofType: "jpeg") {
            return path
        }
        
        // Method 3: Just the filename (if Xcode flattened the structure)
        if let path = Bundle.main.path(forResource: filename, ofType: "jpg") {
            return path
        }
        if let path = Bundle.main.path(forResource: filename, ofType: "jpeg") {
            return path
        }
        
        // Method 4: Try with full path as resource name
        if let path = Bundle.main.path(forResource: imageName, ofType: "jpg") {
            return path
        }
        if let path = Bundle.main.path(forResource: imageName, ofType: "jpeg") {
            return path
        }
        
        return nil
    }
    
    private func openDirections() {
        guard let lat = location.latitude,
              let lon = location.longitude else {
            // Fallback to address
            let address = location.address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            if let url = URL(string: "http://maps.apple.com/?q=\(address)") {
                UIApplication.shared.open(url)
            }
            return
        }
        
        // Get user's map preference
        let mapPreferenceString = UserDefaults.standard.string(forKey: "defaultMapPreference") ?? "Ask Every Time"
        let mapPreference = MapPreference(rawValue: mapPreferenceString) ?? .askEveryTime
        
        switch mapPreference {
        case .appleMaps:
            // Open directly in Apple Maps
            if let url = URL(string: "http://maps.apple.com/?daddr=\(lat),\(lon)") {
                UIApplication.shared.open(url)
            }
            
        case .googleMaps:
            // Open directly in Google Maps
            if let url = URL(string: "comgooglemaps://?daddr=\(lat),\(lon)&directionsmode=walking") {
                if UIApplication.shared.canOpenURL(url) {
                    UIApplication.shared.open(url)
                } else {
                    // Fallback to web version
                    if let webUrl = URL(string: "https://www.google.com/maps/dir/?api=1&destination=\(lat),\(lon)") {
                        UIApplication.shared.open(webUrl)
                    }
                }
            }
            
        case .askEveryTime:
            // Show native iOS action sheet
            let alert = UIAlertController(title: "map.choose.title".localized, message: "map.choose.message".localized, preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "settings.map.apple".localized, style: .default) { _ in
            if let url = URL(string: "http://maps.apple.com/?daddr=\(lat),\(lon)") {
                UIApplication.shared.open(url)
            }
        })
        
        alert.addAction(UIAlertAction(title: "settings.map.google".localized, style: .default) { _ in
            if let url = URL(string: "comgooglemaps://?daddr=\(lat),\(lon)&directionsmode=walking") {
                if UIApplication.shared.canOpenURL(url) {
                    UIApplication.shared.open(url)
                } else {
                    // Fallback to web version
                    if let webUrl = URL(string: "https://www.google.com/maps/dir/?api=1&destination=\(lat),\(lon)") {
                        UIApplication.shared.open(webUrl)
                    }
                }
            }
        })
        
        alert.addAction(UIAlertAction(title: "button.cancel".localized, style: .cancel))
        
            // Present the alert
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootViewController = windowScene.windows.first?.rootViewController {
                // For iPad, we need to set the popover presentation
                if let popover = alert.popoverPresentationController {
                    // Find the directions button to anchor the popover
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        if let window = windowScene.windows.first {
                            popover.sourceView = window
                            popover.sourceRect = CGRect(x: window.bounds.midX, y: window.bounds.maxY - 100, width: 0, height: 0)
                            popover.permittedArrowDirections = []
                        }
                    }
                }
            rootViewController.present(alert, animated: true)
            }
        }
    }
    
    private func reloadSurpriseMe() {
        reloadCount += 1
        
        // Get the message based on reload count (cap at array length)
        let messageIndex = min(reloadCount - 1, reloadMessages.count - 1)
        reloadMessage = reloadMessages[messageIndex]
        
        // Show loading dialog
        showReloadLoading = true
        showNoLocationsMessage = false
        
        // Filter for open locations (exclude permanently closed and currently closed)
        let allLocations = LocationDataManager.shared.allLocations
        let openLocations = allLocations.filter { loc in
            let isClosed = loc.name == "543 Howard" || loc.name == "Crocker Galleria"
            return !isClosed && isLocationOpenNow(loc)
        }
        
        // Match Android list timing: 1s before "no open"; 3–5s random before new pick
        if openLocations.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                showNoLocationsMessage = true
            }
        } else {
            let delay = Double.random(in: 3.0...5.0)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                var newLocation = currentLocation
                
                var attempts = 0
                while newLocation.id == currentLocation.id && attempts < 10 {
                    newLocation = openLocations.randomElement()!
                    attempts += 1
                }
                
                showReloadLoading = false
                
                withAnimation(.easeInOut(duration: 0.3)) {
                    currentLocation = newLocation
                    currentImageIndex = 0
                }
                
                loadAllImages()
            }
        }
    }
    
    private func shareLocation() {
        // Create a clean, formatted share text
        var shareText = "\(location.localizedName)\n\n"
        
        // Address
        shareText += "📍 \(location.address)\n\n"
        
        // Hours (localized)
        if !location.hours.isEmpty {
            shareText += "🕐 \(localizeHours(location.hours))\n\n"
        }
        
        // Description (if available) - prioritize localized version
        let description = !location.localizedDescription.isEmpty ? location.localizedDescription : (location.fullDescription ?? location.description)
        if !description.isEmpty {
            shareText += "\(description)\n\n"
        }
        
        // Add clickable map link
        var mapLink = ""
        if let lat = location.latitude, let lon = location.longitude {
            // Apple Maps link with coordinates
            let encodedName = location.localizedName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            mapLink = "https://maps.apple.com/?ll=\(lat),\(lon)&q=\(encodedName)"
        } else {
            // Fallback to address-based link
            let encodedAddress = location.address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            mapLink = "https://maps.apple.com/?q=\(encodedAddress)"
        }
        
        shareText += "🗺️ \(mapLink)"
        
        let activityVC = UIActivityViewController(activityItems: [shareText], applicationActivities: nil)
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootViewController = windowScene.windows.first?.rootViewController {
            // For iPad
            if let popover = activityVC.popoverPresentationController {
                popover.sourceView = windowScene.windows.first
                popover.sourceRect = CGRect(x: UIScreen.main.bounds.width / 2, y: UIScreen.main.bounds.height / 2, width: 0, height: 0)
                popover.permittedArrowDirections = []
            }
            rootViewController.present(activityVC, animated: true)
        }
    }
}

// Location Detail Map View - Shows a single location on a map
struct LocationDetailMapView: View {
    let latitude: Double
    let longitude: Double
    let name: String
    
    @State private var cameraPosition: MapCameraPosition
    
    init(latitude: Double, longitude: Double, name: String) {
        self.latitude = latitude
        self.longitude = longitude
        self.name = name
        
        // Initialize camera position zoomed in on the location
        let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        let region = MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005) // Zoomed in view
        )
        _cameraPosition = State(initialValue: .region(region))
    }
    
    var body: some View {
        Map(position: $cameraPosition) {
            Annotation(name, coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude)) {
                Image(systemName: "mappin.circle.fill")
                    .font(.system(size: 40))
                    .foregroundColor(.red)
                    .background(
                        Circle()
                            .fill(Color.white)
                            .frame(width: 32, height: 32)
                    )
                    .shadow(radius: 3)
            }
        }
        .mapStyle(.standard)
        .mapControls {
            MapCompass()
            MapUserLocationButton()
        }
    }
}

// Theme Manager
class ThemeManager: ObservableObject {
    static let shared = ThemeManager()
    
    @Published var selectedTheme: String = "System" {
        didSet {
            UserDefaults.standard.set(selectedTheme, forKey: "selectedTheme")
            updateColorScheme()
        }
    }
    
    @Published var colorScheme: ColorScheme? = nil
    
    private init() {
        // Load saved theme preference
        selectedTheme = UserDefaults.standard.string(forKey: "selectedTheme") ?? "System"
        updateColorScheme()
    }
    
    func updateColorScheme() {
        switch selectedTheme {
        case "Light":
            colorScheme = .light
        case "Dark":
            colorScheme = .dark
        default:
            colorScheme = nil // System default
        }
    }
}

// Onboarding Manager
class OnboardingManager: ObservableObject {
    static let shared = OnboardingManager()
    
    @Published var hasCompletedOnboarding: Bool {
        didSet {
            UserDefaults.standard.set(hasCompletedOnboarding, forKey: "hasCompletedOnboarding")
        }
    }
    
    private init() {
        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
    }
    
    func completeOnboarding() {
        hasCompletedOnboarding = true
    }
    
    func resetOnboarding() {
        hasCompletedOnboarding = false
    }
}

// Typewriter Text View
struct TypewriterText: View {
    let fullText: String
    @Binding var displayedText: String
    @Binding var isTyping: Bool
    let onComplete: () -> Void
    
    @State private var currentIndex = 0
    @State private var timer: Timer?
    
    var body: some View {
        Text(displayedText)
            .font(.system(size: 28, weight: .semibold))
            .lineSpacing(8)
            .multilineTextAlignment(.center)
            .onAppear {
                startTyping()
            }
            .onDisappear {
                timer?.invalidate()
            }
    }
    
    private func startTyping() {
        // Cancel any existing timers
        timer?.invalidate()
        
        displayedText = ""
        currentIndex = 0
        isTyping = true
        
        // Small delay to ensure state is reset
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.timer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { _ in
                if self.currentIndex < self.fullText.count {
                    let index = self.fullText.index(self.fullText.startIndex, offsetBy: self.currentIndex)
                    self.displayedText = String(self.fullText[..<self.fullText.index(after: index)])
                    self.currentIndex += 1
                    
                    // Haptic feedback on every 3rd character to avoid being too intense
                    if self.currentIndex % 3 == 0 {
                        let generator = UIImpactFeedbackGenerator(style: .light)
                        generator.prepare()
                        generator.impactOccurred()
                    }
                } else {
                    // Stop everything immediately when typing finishes
                    self.timer?.invalidate()
                    self.isTyping = false
                    self.onComplete()
                }
            }
        }
    }
}

// Confetti View
struct ConfettiView: View {
    @State private var confettiPieces: [ConfettiPiece] = []
    let colors: [Color] = [
        Color(red: 1.0, green: 0.42, blue: 0.42), // #FF6B6B
        Color(red: 0.31, green: 0.80, blue: 0.77), // #4ECDC4
        Color(red: 0.27, green: 0.72, blue: 0.82), // #45B7D1
        Color(red: 0.59, green: 0.81, blue: 0.71), // #96CEB4
        Color(red: 1.0, green: 0.92, blue: 0.65)  // #FFEAA7
    ]
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(confettiPieces) { piece in
                    Rectangle()
                        .fill(piece.color)
                        .frame(width: 10, height: 10)
                        .position(x: piece.x, y: piece.y)
                        .rotationEffect(.degrees(piece.rotation))
                }
            }
            .onAppear {
                createConfetti(screenWidth: geometry.size.width, screenHeight: geometry.size.height)
            }
        }
    }
    
    private func createConfetti(screenWidth: Double, screenHeight: Double) {
        confettiPieces = (0..<20).map { index in
            let randomX = Double.random(in: 0...screenWidth)
            let randomColor = colors.randomElement() ?? .blue
            let randomRotation = Double.random(in: 0...360)
            let randomDuration = Double.random(in: 1.5...2.5)
            
            return ConfettiPiece(
                id: UUID(),
                x: randomX,
                y: -20,
                targetY: screenHeight + 100,
                color: randomColor,
                rotation: randomRotation,
                targetRotation: randomRotation + Double.random(in: 360...720),
                duration: randomDuration
            )
        }
        
        // Animate each piece individually
        for i in confettiPieces.indices {
            withAnimation(.linear(duration: confettiPieces[i].duration)) {
                confettiPieces[i].y = confettiPieces[i].targetY
                confettiPieces[i].rotation = confettiPieces[i].targetRotation
            }
        }
    }
}

struct ConfettiPiece: Identifiable {
    let id: UUID
    var x: Double
    var y: Double
    let targetY: Double
    let color: Color
    var rotation: Double
    let targetRotation: Double
    let duration: Double
}

// Progress Bar
struct OnboardingProgressBar: View {
    let progress: Double // 0.0 to 1.0
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Only show background if there's progress
                if progress > 0 {
                    Rectangle()
                        .fill(Color(.systemGray5).opacity(0.3))
                        .frame(height: 4)
                        .cornerRadius(2)
                    
                    Rectangle()
                        .fill(Color.accentColor)
                        .frame(width: geometry.size.width * progress, height: 4)
                        .cornerRadius(2)
                        .animation(.easeInOut(duration: 0.3), value: progress)
                }
            }
        }
        .frame(width: 120, height: 4)
    }
}

// Onboarding View
struct OnboardingView: View {
    /// Use `ObservedObject` for shared singletons so SwiftUI reliably refreshes when auth completes from the full-screen auth flow.
    @ObservedObject private var onboardingManager = OnboardingManager.shared
    @StateObject private var locationManager = LocationManager()
    @ObservedObject private var authManager = AuthManager.shared

    @State private var hasRequestedPermissions = false
    
    @State private var backgroundImage: UIImage?
    @State private var presentedLegalDocument: LegalDocumentKind?
    @State private var showAuthSheet = false
    @State private var authSheetEntry: AuthFlowSheet.Entry = .signUp
    /// Fixed width for welcome “Create an account” / “Skip” (not full screen width).
    private let welcomeActionButtonWidth: CGFloat = 260

    var body: some View {
        ZStack {
            if let backgroundImage = backgroundImage {
                Image(uiImage: backgroundImage)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .overlay(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color.black.opacity(0.3),
                                Color.black.opacity(0.1)
                            ]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            } else {
                Color.black
                    .ignoresSafeArea()
            }

            VStack(spacing: 0) {
                // Title + subtitle (match Android: system sans 40pt bold / 17pt body)
                VStack(spacing: 16) {
                    Text("app.title".localized)
                        .font(.system(size: 40, weight: .bold))
                        .foregroundColor(.white)
                        .shadow(color: Color.black.opacity(0.5), radius: 10, x: 0, y: 5)

                    Text("onboarding.subtitle".localized)
                        .font(.system(size: 17, weight: .regular))
                        .foregroundColor(.white.opacity(0.95))
                        .multilineTextAlignment(.center)
                        .shadow(color: Color.black.opacity(0.3), radius: 5, x: 0, y: 2)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 32)
                .padding(.top, 24)

                Spacer()

                // Bottom section with login text and buttons
                VStack(spacing: 16) {
                    Text("onboarding.login_prompt".localized)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundColor(.white.opacity(0.9))
                        .multilineTextAlignment(.center)
                        .shadow(color: Color.black.opacity(0.3), radius: 5, x: 0, y: 2)

                    // Create account + Skip (fixed width, centered — not full-bleed)
                    HStack {
                        Spacer(minLength: 0)
                        VStack(spacing: 12) {
                            Button {
                                authSheetEntry = .signUp
                                showAuthSheet = true
                            } label: {
                                Text("auth.create_account".localized)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(width: welcomeActionButtonWidth, height: 48)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(Color.accentColor.opacity(0.95))
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(authManager.isLoading)
                            .opacity(authManager.isLoading ? 0.6 : 1.0)

                            Button(action: {
                                completeOnboarding()
                            }) {
                                Text("button.skip".localized)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.white.opacity(0.9))
                                    .frame(width: welcomeActionButtonWidth, height: 44)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(Color.black.opacity(0.4))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 8)
                                                    .stroke(Color.white.opacity(0.2), lineWidth: 1)
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(authManager.isLoading)
                            .opacity(authManager.isLoading ? 0.6 : 1.0)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)

                    // Legal (in-app — single source in LegalDocumentViews.swift)
                    HStack(spacing: 8) {
                        Button {
                            presentedLegalDocument = .privacy
                        } label: {
                            Text("button.privacy_policy".localized)
                                .font(.system(size: 12, weight: .regular))
                                .foregroundColor(.white.opacity(0.8))
                                .underline()
                        }

                        Text("•")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.8))

                        Button {
                            presentedLegalDocument = .terms
                        } label: {
                            Text("button.terms_conditions".localized)
                                .font(.system(size: 12, weight: .regular))
                                .foregroundColor(.white.opacity(0.8))
                                .underline()
                        }
                    }
                    .padding(.top, 8)

                    // Disclaimer: independent app, not a government / City of San Francisco product.
                    Text("welcome.not_affiliated".localized)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(.white.opacity(0.65))
                        .multilineTextAlignment(.center)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 6)
                        .padding(.horizontal, 24)
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 50)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(item: $presentedLegalDocument) { kind in
            NavigationStack {
                LegalDocumentPageView(document: kind, showCloseButton: true)
            }
        }
        .fullScreenCover(isPresented: $showAuthSheet) {
            AuthFlowSheet(entry: authSheetEntry)
        }
        .onAppear {
            loadBackgroundImage()

            // Automatically request permissions when view appears
            if !hasRequestedPermissions {
                hasRequestedPermissions = true
                requestPermissions()
            }
            // Already signed in (e.g. returning user) but onboarding flag still false — don’t trap them on welcome.
            if authManager.isAuthenticated {
                completeOnboarding()
            }
        }
        .onChange(of: authManager.isAuthenticated) { _, newValue in
            if newValue {
                showAuthSheet = false
                completeOnboarding()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("AuthStateChanged"))) { _ in
            if authManager.isAuthenticated {
                showAuthSheet = false
                completeOnboarding()
            }
        }
    }
    
    private func loadBackgroundImage() {
        let base = "golden-gate-bridge"
        let extensions = ["avif", "jpeg"]
        for ext in extensions {
            if let path = Bundle.main.path(forResource: base, ofType: ext, inDirectory: "assets"),
               let img = UIImage(contentsOfFile: path) {
                backgroundImage = img
                return
            }
            if let path = Bundle.main.path(forResource: base, ofType: ext),
               let img = UIImage(contentsOfFile: path) {
                backgroundImage = img
                return
            }
            if let url = Bundle.main.url(forResource: base, withExtension: ext, subdirectory: "assets"),
               let data = try? Data(contentsOf: url),
               let img = UIImage(data: data) {
                backgroundImage = img
                return
            }
            if let url = Bundle.main.url(forResource: base, withExtension: ext),
               let data = try? Data(contentsOf: url),
               let img = UIImage(data: data) {
                backgroundImage = img
                return
            }
        }
    }
    
    
    private func requestPermissions() {
        // Request location permission
        let locationStatus = locationManager.authorizationStatus
        if locationStatus == .notDetermined {
            locationManager.requestLocationPermission()
        }
        
        // Request notification permission
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            if settings.authorizationStatus == .notDetermined {
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
                    if granted {
                        DispatchQueue.main.async {
                            UIApplication.shared.registerForRemoteNotifications()
                        }
                    }
                }
            }
        }
    }
    
    private func completeOnboarding() {
        withAnimation(.easeOut(duration: 0.5)) {
            onboardingManager.completeOnboarding()
        }
    }
}

// Recommended Permissions Modal
struct RecommendedPermissionsModal: View {
    @Binding var locationPermissionGranted: Bool
    @Binding var notificationPermissionGranted: Bool
    @ObservedObject var locationManager: LocationManager
    let onDismiss: () -> Void
    let onSkip: () -> Void
    let onComplete: () -> Void
    @StateObject private var notificationManager = NotificationManager.shared
    @State private var allEnabled = false
    
    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 8) {
                        Text("notification.recommended_message".localized)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets(top: 20, leading: 20, bottom: 20, trailing: 20))
                }
                
                Section {
                    PermissionRow(
                        icon: "location.fill",
                        iconColor: .blue,
                        title: "notification.location.title".localized,
                        description: "notification.location.description".localized,
                        isEnabled: locationPermissionGranted,
                        onEnable: {
                            // Check current status first
                            let currentStatus = locationManager.authorizationStatus
                            
                            // Only request if not determined
                            if currentStatus == .notDetermined {
                                locationManager.requestLocationPermission()
                                // The onChange observer will update locationPermissionGranted when status changes
                            } else if currentStatus == .authorizedWhenInUse || currentStatus == .authorizedAlways {
                                // Already authorized
                                locationPermissionGranted = true
                                checkAllEnabled()
                            }
                            // If denied/restricted, user needs to go to Settings
                        }
                    )
                    
                    PermissionRow(
                        icon: "bell.fill",
                        iconColor: .orange,
                        title: "notification.notifications.title".localized,
                        description: "notification.notifications.description".localized,
                        isEnabled: notificationPermissionGranted,
                        onEnable: {
                            // Store previous status before requesting
                            let _ = notificationPermissionGranted
                            
                            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
                                DispatchQueue.main.async {
                                    // Don't show alerts during onboarding
                                    // Don't send notifications during onboarding
                                    
                                    notificationPermissionGranted = granted
                                    if granted {
                                        // Register for remote notifications to get device token
                                        UIApplication.shared.registerForRemoteNotifications()
                                    }
                                    checkAllEnabled()
                                }
                            }
                        }
                    )
                }
                
                if allEnabled {
                    VStack(spacing: 8) {
                        Text("notification.all_enabled".localized)
                            .font(.headline)
                            .foregroundColor(.primary)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 8, trailing: 16))
                    .listRowBackground(Color.clear)
                    
                    Button(action: onComplete) {
                        HStack {
                            Spacer()
                            Text("button.get_started".localized)
                                .fontWeight(.semibold)
                            Spacer()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .listRowBackground(Color.clear)
                }
                
                Section {
                    Button(action: onSkip) {
                        HStack {
                            Spacer()
                            Text("notification.skip_for_now".localized)
                            Spacer()
                        }
                    }
                    .foregroundColor(.secondary)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text("notification.recommended_permissions".localized)
                            .font(.headline)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("button.done".localized) {
                        onDismiss()
                    }
                }
            }
        }
        .onAppear {
            // Update locationPermissionGranted based on current status
            let currentStatus = locationManager.authorizationStatus
            locationPermissionGranted = currentStatus == .authorizedWhenInUse || currentStatus == .authorizedAlways
            checkAllEnabled()
        }
        .onChange(of: locationManager.authorizationStatus) { _, newStatus in
            let isAuthorized = newStatus == .authorizedWhenInUse || newStatus == .authorizedAlways
            if locationPermissionGranted != isAuthorized {
                locationPermissionGranted = isAuthorized
            }
            checkAllEnabled()
        }
        .onChange(of: locationPermissionGranted) { _, _ in
            checkAllEnabled()
        }
        .onChange(of: notificationPermissionGranted) { _, _ in
            checkAllEnabled()
        }
        .alert("alert.notifications.disabled.title".localized, isPresented: $notificationManager.showDisabledAlert) {
            Button("button.done".localized, role: .cancel) { }
        } message: {
            Text("alert.notifications.disabled_title".localized)
        }
    }
    
    private func checkAllEnabled() {
        allEnabled = locationPermissionGranted && notificationPermissionGranted
    }
}

struct PermissionRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let description: String
    let isEnabled: Bool
    let onEnable: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundColor(iconColor)
                .frame(width: 32, height: 32)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.body)
                    .foregroundColor(.primary)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            if isEnabled {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                    .font(.system(size: 22))
            } else {
                Button(action: onEnable) {
                    Text("button.enable".localized)
                        .font(.subheadline)
                        .fontWeight(.medium)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(.vertical, 4)
    }
}

// Tab Identifiers
enum TabValue: Int, AnimatedTabSelectionProtocol {
    case home = 0
    case map = 1
    case favorites = 2
    case settings = 3
    case search = 4
    case debug = 5
    
    var symbolImage: String {
        switch self {
        case .home: return "house.fill"
        case .map: return "map.fill"
        case .favorites: return "heart.fill"
        case .settings: return "gearshape.fill"
        case .search: return "magnifyingglass"
        case .debug: return "wrench.and.screwdriver.fill"
        }
    }
    
    var title: String {
        switch self {
        case .home: return "tab.home".localized
        case .map: return "tab.map".localized
        case .favorites: return "tab.favorites".localized
        case .settings: return "tab.settings".localized
        case .search: return "tab.search".localized
        case .debug: return "Debug"
        }
    }
}

// Search View with searchable modifier
struct SearchView: View {
    @Binding var searchText: String
    @Binding var isSearchFocused: Bool
    @State private var selectedLocation: POPOSLocation?
    @StateObject private var locationManager = LocationManager()
    
    let allLocations = LocationDataManager.shared.allLocations
    
    // Check if device is iPad
    private var isIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }
    
    var filteredLocations: [POPOSLocation] {
        if searchText.isEmpty {
            return allLocations
        } else {
            return allLocations.filter { location in
                location.name.localizedCaseInsensitiveContains(searchText) ||
                location.address.localizedCaseInsensitiveContains(searchText) ||
                location.description.localizedCaseInsensitiveContains(searchText) ||
                location.hours.localizedCaseInsensitiveContains(searchText)
            }
        }
    }
    
    // iPad layout with 2-column grid
    private var iPadLayout: some View {
        ScrollView {
            VStack(spacing: 16) {
                if filteredLocations.isEmpty && !searchText.isEmpty {
                    // Empty state for search
                    ContentUnavailableView.search(text: searchText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 60)
                } else {
                    // 2-column grid for locations
                    let columns = [
                        GridItem(.flexible(), spacing: 12),
                        GridItem(.flexible(), spacing: 12)
                    ]
                    
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(filteredLocations) { location in
                            Button(action: {
                                selectedLocation = location
                            }) {
                                LocationRowView(location: location, locationManager: locationManager)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
            }
        }
        .scrollContentBackground(.hidden)
    }
    
    // iPhone layout with List
    private var iPhoneLayout: some View {
        List {
            if filteredLocations.isEmpty && !searchText.isEmpty {
                Section {
                    ContentUnavailableView.search(text: searchText)
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                        .listRowBackground(Color.clear)
                }
            } else {
                ForEach(filteredLocations) { location in
                    Button(action: {
                        selectedLocation = location
                    }) {
                        LocationRowView(location: location, locationManager: locationManager)
                    }
                    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .buttonStyle(PlainButtonStyle())
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }
    
    var body: some View {
        NavigationStack {
            Group {
                if isIPad {
                    iPadLayout
                } else {
                    iPhoneLayout
                }
            }
            .navigationTitle("nav.search".localized)
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $searchText, isPresented: $isSearchFocused)
            .navigationDestination(isPresented: Binding(
                get: { selectedLocation != nil },
                set: { 
                    if !$0 { 
                        selectedLocation = nil
                        // Show tab bar when leaving overlay
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            showTabBar()
                        }
                    } else {
                        // Hide tab bar when entering overlay
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            hideTabBar()
                        }
                    }
                }
            )) {
                if let location = selectedLocation {
                    LocationDetailView(location: location, isSurpriseMeMode: false)
                } else {
                    EmptyView()
                }
            }
            .onChange(of: selectedLocation) { oldValue, newValue in
                if newValue != nil {
                    // Hide tab bar when entering overlay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        hideTabBar()
                    }
                }
            }
        }
    }
}

// Floating Sprite Button Component
struct FloatingSpriteButton: View {
    var action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Image(systemName: "sparkles")
                .font(.title2)
                .padding(15)
                .background(.regularMaterial)
                .clipShape(Circle())
                .shadow(radius: 6, x: 0, y: 4)
        }
        .padding(.bottom, 10)
    }
}

// Main Tab View
struct MainTabView: View {
    @StateObject private var themeManager = ThemeManager.shared
    @ObservedObject private var languageManager = LanguageManager.shared
    @State private var selectedTab: TabValue = .home
    @State private var searchText: String = ""
    @State private var isSearchFocused: Bool = false
    @State private var updateAppInfo: VersionCheckManager.ReturnResult?
    @State private var forcedAppUpdate: Bool = false
    /// App Store / update link shown in `SFSafariViewController` (presented from tab root so it survives dismissing the update sheet).
    @State private var appUpdateSafariURL: URL?
    @EnvironmentObject var urlHandler: WidgetURLHandler
    @State private var locationToOpen: POPOSLocation?
    @State private var languageRefreshID = UUID()
    @State private var showFeedbackForm = false
    @AppStorage("tabBarHapticsEnabled") private var tabBarHapticsEnabled: Bool = true
    
    init() {
        // Configure tab bar appearance
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor.systemBackground
        
        UITabBar.appearance().standardAppearance = appearance
        if #available(iOS 15.0, *) {
            UITabBar.appearance().scrollEdgeAppearance = appearance
        }
    }
    
    /// Binding that fires its setter on every tab press (even re-taps of the same tab),
    /// so we can detect tap-to-scroll-to-top — `.onChange` would only fire on a value change.
    private var tabSelectionBinding: Binding<TabValue> {
        Binding(
            get: { selectedTab },
            set: { newTab in
                let isReTap = (newTab == selectedTab)
                if isReTap {
                    // Native UITabBarController already scrolls topmost scroll views to top on
                    // re-tap (Favorites, Settings). Home wraps its List in modifiers that the
                    // system can't always reach, so post our own notification for it to handle.
                    if newTab == .home {
                        NotificationCenter.default.post(name: NSNotification.Name("ScrollToTop"), object: nil)
                    }
                } else {
                    selectedTab = newTab
                }
            }
        )
    }

    var body: some View {
        AnimatedTabView(selection: tabSelectionBinding) {
            Tab(TabValue.home.title, systemImage: TabValue.home.symbolImage, value: .home) {
                ContentView()
                    .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("OpenLocationFromWidget"))) { notification in
                        if let location = notification.object as? POPOSLocation {
                            // Find the location in the view and set it as selected
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                NotificationCenter.default.post(name: NSNotification.Name("SetSelectedLocation"), object: location)
                            }
                        }
                    }
            }
            
            Tab(TabValue.map.title, systemImage: TabValue.map.symbolImage, value: .map) {
                MapView()
            }
            
            Tab(TabValue.favorites.title, systemImage: TabValue.favorites.symbolImage, value: .favorites) {
                FavoritesView()
            }

            // Settings is no longer a tab — it's accessed via the gear button in the
            // home toolbar and presented as a sheet (see ContentView).

            // Search Tab with role: .search for bottom bar integration
            if #available(iOS 26.0, *) {
                Tab(TabValue.search.title, systemImage: TabValue.search.symbolImage, value: .search, role: .search) {
                    SearchView(searchText: $searchText, isSearchFocused: $isSearchFocused)
                }
            } else {
                Tab(TabValue.search.title, systemImage: TabValue.search.symbolImage, value: .search) {
                    SearchView(searchText: $searchText, isSearchFocused: $isSearchFocused)
                }
            }
        } effects: { tab in
            switch tab {
            case .home: [.bounce.up]
            case .map: [.bounce.down]
            case .favorites: [.pulse]
            case .settings: [.rotate]
            case .search: [.wiggle]
            case .debug: [.pulse]
            }
        }
        .preferredColorScheme(themeManager.colorScheme)
        .id(languageRefreshID) // Force refresh when language changes
        .onAppear {
            themeManager.updateColorScheme()
            // Check for version update popup
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("AppLanguageChanged"))) { _ in
            languageRefreshID = UUID()
        }
        .onReceive(NotificationCenter.default.publisher(for: .shortcutMap)) { _ in
            withAnimation {
                selectedTab = .map
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .shortcutFavorites)) { _ in
            withAnimation {
                selectedTab = .favorites
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .shortcutFeedback)) { _ in
            showFeedbackForm = true
        }
        .sheet(isPresented: $showFeedbackForm) {
            FeedbackFormView()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("SwitchToHomeTab"))) { _ in
            withAnimation {
                selectedTab = .home
            }
        }
        .onChange(of: urlHandler.shouldOpenMap) { _, shouldOpen in
            if shouldOpen {
                withAnimation {
                    selectedTab = .map
                }
                urlHandler.shouldOpenMap = false
            }
        }
        .onChange(of: urlHandler.shouldOpenFavorites) { _, shouldOpen in
            if shouldOpen {
                withAnimation {
                    selectedTab = .favorites
                }
                urlHandler.shouldOpenFavorites = false
            }
        }
        .onChange(of: urlHandler.locationIDToOpen) { _, locationID in
            if let locationID = locationID {
                // Find the location and open it
                if let location = LocationDataManager.shared.allLocations.first(where: { $0.id == locationID }) {
                    locationToOpen = location
                    // Switch to home tab to show the location
                    withAnimation {
                        selectedTab = .home
                    }
                    // Post notification to ContentView to open this location
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        NotificationCenter.default.post(name: NSNotification.Name("OpenLocationFromWidget"), object: location)
                    }
                }
                urlHandler.locationIDToOpen = nil
            }
        }
        .onChange(of: selectedTab) { oldTab, newTab in
            // Tab bar haptics: light tap on every tab switch when enabled in Settings
            if tabBarHapticsEnabled && oldTab != newTab {
                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.prepare()
                generator.impactOccurred()
            }
            // Open the search bar as soon as the search page is shown
            if newTab == .search {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    isSearchFocused = true
                }
            }
        }
        .sheet(item: $updateAppInfo) { info in
            AppUpdateView(appInfo: info, forcedUpdate: $forcedAppUpdate, safariURL: $appUpdateSafariURL)
        }
        .inAppSafariSheet(url: $appUpdateSafariURL)
        .task {
            #if os(iOS)
            if let result = await VersionCheckManager.shared.checkIfAppUpdateAvailable() {
                updateAppInfo = result
                
                /// Use release notes to determine whether to show or not the update view with forced update or not!
                
                //                let notes = result.releaseNotes
                
                //                if notes.contains("!") {
                //                    /// Means Important Update
                //                    forcedAppUpdate = true
                //                    updateAppInfo = result
                //                } else if notes.contains("|") {
                //                    /// Means Optional Update
                //                    forcedAppUpdate = false
                //                    updateAppInfo = result
                //                } else {
                //                    /// Don't need to show the update Page
                //                }
            } else {
                print("No Updates Available!")
            }
            #endif
        }
    }
}

// Location Manager for user location
class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var location: CLLocation?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        authorizationStatus = manager.authorizationStatus
    }
    
    func requestLocationPermission() {
        manager.requestWhenInUseAuthorization()
    }
    
    func requestLocation() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            // Permission denied - user needs to enable in Settings
            break
        @unknown default:
            break
        }
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // Save location to UserDefaults for widget access
        if let location = locations.last {
            let lat = location.coordinate.latitude
            let lon = location.coordinate.longitude
            
            // Save to App Group first, then standard UserDefaults
            if let appGroupDefaults = UserDefaults(suiteName: "group.com.sfpopos.app") {
                appGroupDefaults.set(lat, forKey: "lastKnownLatitude")
                appGroupDefaults.set(lon, forKey: "lastKnownLongitude")
                appGroupDefaults.synchronize()
            }
            
            UserDefaults.standard.set(lat, forKey: "lastKnownLatitude")
            UserDefaults.standard.set(lon, forKey: "lastKnownLongitude")
            UserDefaults.standard.synchronize()
        }
        location = locations.first
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Silently handle location errors - don't spam console
        if let clError = error as? CLError {
            switch clError.code {
            case .denied:
                // Permission denied - expected, don't log
                break
            case .locationUnknown:
                // Location unknown - expected in simulator sometimes
                break
            default:
                // Other errors - only log if needed for debugging
                break
            }
        }
    }
}

// Map Annotation
struct LocationAnnotation: Identifiable {
    let id = UUID()
    let location: POPOSLocation
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: location.latitude ?? 37.7749,
            longitude: location.longitude ?? -122.4194
        )
    }
}

// Map View
struct MapView: View {
    @State private var cameraPosition: MapCameraPosition
    @State private var selectedLocation: POPOSLocation?
    @StateObject private var locationManager = LocationManager()
    @State private var showFilterSheet = false
    @State private var neighborhoodFilter: AreaFilter = .all
    @State private var selectedAmenityFilters: Set<AmenityListFilterOption> = []
    @State private var hasArtFilter: Bool = false
    @State private var hasAccessibilityFilter: Bool = false
    @State private var isOpenNowFilter: Bool = false
    
    let locations = LocationDataManager.shared.allLocations
    
    init() {
        // Calculate initial camera position
        let validLocations = LocationDataManager.shared.allLocations.compactMap { location -> CLLocationCoordinate2D? in
            guard let lat = location.latitude, let lon = location.longitude else { return nil }
            return CLLocationCoordinate2D(latitude: lat, longitude: lon)
        }
        
        if !validLocations.isEmpty {
            let minLat = validLocations.map { $0.latitude }.min() ?? 37.7749
            let maxLat = validLocations.map { $0.latitude }.max() ?? 37.7749
            let minLon = validLocations.map { $0.longitude }.min() ?? -122.4194
            let maxLon = validLocations.map { $0.longitude }.max() ?? -122.4194
            
            let centerLat = (minLat + maxLat) / 2
            let centerLon = (minLon + maxLon) / 2
            let latDelta = max((maxLat - minLat) * 1.3, 0.05)
            let lonDelta = max((maxLon - minLon) * 1.3, 0.05)
            
            let region = MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: centerLat, longitude: centerLon),
                span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
            )
            _cameraPosition = State(initialValue: .region(region))
        } else {
            _cameraPosition = State(initialValue: .region(MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194),
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            )))
        }
    }
    
    var filteredLocations: [POPOSLocation] {
        var filtered = locations
        
        // Apply neighborhood filter
        if neighborhoodFilter != .all {
            filtered = filtered.filter { location in
                getAreaForLocation(location) == neighborhoodFilter
            }
        }
        
        if !selectedAmenityFilters.isEmpty {
            filtered = filtered.filter { location in
                selectedAmenityFilters.allSatisfy { matchesAmenityListFilter(location, $0) }
            }
        }
        
        // Apply art filter
        if hasArtFilter {
            filtered = filtered.filter { location in
                hasArt(location)
            }
        }
        
        // Apply accessibility filter
        if hasAccessibilityFilter {
            filtered = filtered.filter { location in
                hasAccessibility(location)
            }
        }
        
        // Apply open now filter
        if isOpenNowFilter {
            filtered = filtered.filter { location in
                isLocationOpenNow(location)
            }
        }
        
        return filtered
    }
    
    var annotations: [LocationAnnotation] {
        let validAnnotations = filteredLocations.compactMap { location -> LocationAnnotation? in
            guard location.latitude != nil, location.longitude != nil else { return nil }
            return LocationAnnotation(location: location)
        }
        return validAnnotations
    }
    
    // Check if any filters are active
    var hasActiveFilters: Bool {
        return neighborhoodFilter != .all ||
               !selectedAmenityFilters.isEmpty ||
               hasArtFilter || 
               hasAccessibilityFilter || 
               isOpenNowFilter
    }
    
    // Check if device is iPad
    private var isIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }
    
    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                // Map view - extends behind header but stops at status bar
                Map(position: $cameraPosition) {
                    ForEach(annotations) { annotation in
                        Annotation(annotation.location.localizedName, coordinate: annotation.coordinate) {
                            Button(action: {
                                selectedLocation = annotation.location
                            }) {
                                Image(systemName: "mappin.circle.fill")
                                    .font(.system(size: 40))
                                    .foregroundColor(.red)
                                    .background(
                                        Circle()
                                            .fill(Color.white)
                                            .frame(width: 32, height: 32)
                                    )
                                    .shadow(radius: 3)
                            }
                        }
                    }
                }
                .mapStyle(.standard)
                .mapControls {
                    MapCompass()
                    MapUserLocationButton()
                }
                .ignoresSafeArea(edges: .bottom)
                
                // Floating filter button in top left
                VStack {
                    HStack {
                        Button(action: {
                            showFilterSheet = true
                        }) {
                            Image(systemName: "slider.horizontal.3")
                                .foregroundColor(hasActiveFilters ? .blue : .primary)
                                .font(.system(size: 18, weight: .medium))
                                .frame(width: 44, height: 44)
                                .background(.ultraThinMaterial)
                                .clipShape(Circle())
                                .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 2)
                        }
                        .padding(.leading, 16)
                        .padding(.top, 8)
                        
                        Spacer()
                    }
                    
                    Spacer()
                }
                
                // Debug info (remove in production)
                if annotations.isEmpty {
                    VStack {
                        Text("home.no_locations".localized)
                            .padding()
                            .background(Color(.systemBackground))
                            .cornerRadius(8)
                    }
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(item: $selectedLocation) { location in
                LocationDetailView(location: location)
            }
            .onChange(of: selectedLocation) { oldValue, newValue in
                if newValue != nil {
                    // Hide tab bar when entering overlay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        hideTabBar()
                    }
                } else {
                    // Show tab bar when leaving overlay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        showTabBar()
                    }
                }
            }
            .sheet(isPresented: $showFilterSheet) {
                MapFilterBottomSheet(
                    neighborhoodFilter: $neighborhoodFilter,
                    selectedAmenityFilters: $selectedAmenityFilters,
                    hasArtFilter: $hasArtFilter,
                    hasAccessibilityFilter: $hasAccessibilityFilter,
                    isOpenNowFilter: $isOpenNowFilter
                )
            }
            .onAppear {
                // Send welcome notification when map is first opened (only once)
                NotificationManager.shared.sendMapWelcomeNotificationIfNeeded()
                
                // Request location for user location display
                locationManager.requestLocationPermission()
                locationManager.requestLocation()
            }
        }
    }
    
}

// Map Card for Selected Location
struct LocationMapCard: View {
    let location: POPOSLocation
    let onDismiss: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(location.localizedName)
                        .font(.headline)
                    
                    Text(location.address)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
            }
            
            NavigationLink(destination: LocationDetailView(location: location)) {
                Text("button.view_details".localized)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 5)
    }
}

/// Favorites tab list filter (matches Android: all, visited-only, or not-yet-visited favorites).
private enum FavoritesListFilter: CaseIterable, Hashable {
    /// Shown left → right: everything, visited only, favorites you have not marked visited yet.
    case all
    case visitedOnly
    case favoritesOnly

    var localizedTitle: String {
        switch self {
        case .all: return "favorites.filter.all".localized
        case .visitedOnly: return "favorites.filter.visited_only".localized
        case .favoritesOnly: return "favorites.filter.favorites_only".localized
        }
    }

    /// Short labels for the pill control (same semantics as `localizedTitle`).
    var segmentLabel: String {
        switch self {
        case .all: return "favorites.segment.all".localized
        case .visitedOnly: return "favorites.segment.visited".localized
        case .favoritesOnly: return "favorites.segment.unvisited".localized
        }
    }
}

struct FavoritesView: View {
    @ObservedObject private var favoritesManager = FavoritesManager.shared
    @ObservedObject private var visitedManager = VisitedManager.shared
    @StateObject private var locationManager = LocationManager()
    @State private var selectedLocation: POPOSLocation?
    @State private var favoritesListFilter: FavoritesListFilter = .all

    private var isIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    var favoriteLocations: [POPOSLocation] {
        favoritesManager.getFavoriteLocations()
    }

    var displayedFavoriteLocations: [POPOSLocation] {
        switch favoritesListFilter {
        case .all:
            return favoriteLocations
        case .visitedOnly:
            return favoriteLocations.filter { visitedManager.isVisited($0) }
        case .favoritesOnly:
            return favoriteLocations.filter { !visitedManager.isVisited($0) }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if favoriteLocations.isEmpty {
                    favoritesEmptyNoItemsView
                } else if displayedFavoriteLocations.isEmpty {
                    VStack(spacing: 0) {
                        favoritesFilterSegmented
                            .padding(.horizontal, 16)
                            .padding(.top, 4)
                            .padding(.bottom, 6)
                        favoritesEmptyFilterView
                    }
                } else if isIPad {
                    favoritesGridView(locations: displayedFavoriteLocations)
                } else {
                    favoritesListView(locations: displayedFavoriteLocations)
                }
            }
            .navigationTitle("favorites.title".localized)
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(isPresented: Binding(
                get: { selectedLocation != nil },
                set: { isPresented in
                    if !isPresented {
                        selectedLocation = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            showTabBar()
                        }
                    } else {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            hideTabBar()
                        }
                    }
                }
            )) {
                Group {
                    if let location = selectedLocation {
                        LocationDetailView(location: location)
                    } else {
                        EmptyView()
                    }
                }
            }
            .onChange(of: selectedLocation) { _, newValue in
                if newValue != nil {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        hideTabBar()
                    }
                }
            }
            .onAppear {
                if locationManager.authorizationStatus == .authorizedWhenInUse ||
                    locationManager.authorizationStatus == .authorizedAlways {
                    locationManager.requestLocation()
                }
            }
        }
    }

    private var favoritesFilterSegmented: some View {
        Picker("favorites.title".localized, selection: $favoritesListFilter) {
            ForEach(FavoritesListFilter.allCases, id: \.self) { filter in
                Text(filter.segmentLabel).tag(filter)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    private var favoritesEmptyNoItemsView: some View {
        VStack(spacing: 16) {
            Image(systemName: "heart.fill")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
                .padding()

            Text("favorites.empty.title".localized)
                .font(.title2)
                .fontWeight(.semibold)

            Text("favorites.empty.message".localized)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var favoritesEmptyFilterView: some View {
        VStack(spacing: 16) {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
                .padding()

            Text("favorites.filter.empty.title".localized)
                .font(.title3)
                .fontWeight(.semibold)
                .multilineTextAlignment(.center)

            Text("favorites.filter.empty.message".localized)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func favoritesGridView(locations: [POPOSLocation]) -> some View {
        ScrollView {
            favoritesFilterSegmented
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 8)

            let columns = [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ]
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(locations) { location in
                    Button {
                        selectedLocation = location
                    } label: {
                        LocationRowView(location: location, locationManager: locationManager)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
    }

    @ViewBuilder
    private func favoritesListView(locations: [POPOSLocation]) -> some View {
        List {
            // Segmented filter scrolls with the list instead of staying pinned at the top.
            Section {
                favoritesFilterSegmented
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 6, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            ForEach(locations) { location in
                Button {
                    selectedLocation = location
                } label: {
                    LocationRowView(location: location, locationManager: locationManager)
                }
                .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .buttonStyle(.plain)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }
}

struct SettingsView: View {
    @ObservedObject private var themeManager = ThemeManager.shared
    @ObservedObject private var languageManager = LanguageManager.shared
    @ObservedObject private var onboardingManager = OnboardingManager.shared
    @StateObject private var notificationManager = NotificationManager.shared
    @ObservedObject private var authManager = AuthManager.shared
    @AppStorage("notificationsEnabled") private var notificationsEnabled = true
    @AppStorage("defaultMapPreference") private var mapPreferenceString: String = "Ask Every Time"
    @AppStorage("accentColorPreference") private var accentColorPreferenceString: String = AccentColorOption.blue.rawValue
    @AppStorage("tabBarHapticsEnabled") private var tabBarHapticsEnabled: Bool = true
    @State private var selectedURL: URL?
    @State private var showFactoryResetAlert = false
    @State private var showResetCompleteAlert = false
    @State private var actualNotificationStatus = false
    @State private var showNotificationOverlay = false
    @State private var refreshID = UUID()
    @State private var showAuthSheet = false
    /// Settings is presented as a sheet from the home toolbar; this dismisses it.
    @Environment(\.dismiss) private var dismiss

    private var mapPreference: Binding<MapPreference> {
        Binding(
            get: {
                MapPreference(rawValue: mapPreferenceString) ?? .askEveryTime
            },
            set: { newValue in
                mapPreferenceString = newValue.rawValue
            }
        )
    }
    
    private var accentColorPreference: Binding<AccentColorOption> {
        Binding(
            get: {
                AccentColorOption(rawValue: accentColorPreferenceString) ?? .blue
            },
            set: { newValue in
                accentColorPreferenceString = newValue.rawValue
            }
        )
    }

    /// Name for settings header; falls back to email when Firestore name is empty.
    private var settingsSignedInDisplayName: String {
        let trimmed = authManager.userProfile?.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !trimmed.isEmpty { return trimmed }
        return authManager.user?.email ?? "Unknown"
    }

    private var settingsSignedInEmailLine: String? {
        guard let email = authManager.user?.email, email != settingsSignedInDisplayName else { return nil }
        return email
    }

    /// From Xcode target: General → Identity (Marketing Version).
    private var appMarketingVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "—"
    }

    /// From Xcode target: General → Identity (Build).
    private var appBuildNumber: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "—"
    }
    
    var body: some View {
        NavigationStack {
            List {
                // Signed-in: profile card and account actions are separate sections (not one grouped card).
                if authManager.isAuthenticated {
                    Section {
                        VStack(spacing: 12) {
                            Group {
                                if let urlString = authManager.userProfile?.profilePictureURL,
                                   let url = URL(string: urlString) {
                                    AsyncImage(url: url) { image in
                                        image
                                            .resizable()
                                            .scaledToFill()
                                    } placeholder: {
                                        ProgressView()
                                    }
                                    .frame(width: 88, height: 88)
                                    .clipShape(Circle())
                                    .overlay(Circle().stroke(Color.secondary.opacity(0.35), lineWidth: 1))
                                } else {
                                    Image(systemName: "person.circle.fill")
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 88, height: 88)
                                        .foregroundColor(.blue)
                                }
                            }
                            Text(settingsSignedInDisplayName)
                                .font(.title3)
                                .fontWeight(.semibold)
                                .multilineTextAlignment(.center)
                            if let emailLine = settingsSignedInEmailLine {
                                Text(emailLine)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
                        .listRowBackground(Color.clear)
                    }

                    Section {
                        NavigationLink(destination: AccountView()) {
                            Label("settings.edit_account".localized, systemImage: "square.and.pencil")
                        }
                    }
                } else {
                    Section {
                        Button {
                            showAuthSheet = true
                        } label: {
                            Label("settings.sign_in_up".localized, systemImage: "person.circle")
                        }
                    } header: {
                        Text("settings.account".localized)
                            .textCase(nil)
                    }
                }
                
                // Preferences — order: appearance, default map, language, accent color, tab bar haptics, notifications.
                Section {
                    Picker(selection: $themeManager.selectedTheme) {
                        Text("settings.theme.light".localized).tag("Light")
                        Text("settings.theme.dark".localized).tag("Dark")
                        Text("settings.theme.system".localized).tag("System")
                    } label: {
                        Label {
                            Text("settings.theme".localized)
                        } icon: {
                            Image(systemName: "paintpalette")
                        }
                    }
                    .pickerStyle(.menu)

                    Picker(selection: mapPreference) {
                        Text("settings.map.apple".localized).tag(MapPreference.appleMaps)
                        Text("settings.map.google".localized).tag(MapPreference.googleMaps)
                        Text("settings.map.ask".localized).tag(MapPreference.askEveryTime)
                    } label: {
                        Label {
                            Text("settings.default_map".localized)
                        } icon: {
                            Image(systemName: "map")
                        }
                    }
                    .pickerStyle(.menu)

                    Picker(selection: $languageManager.currentLanguage) {
                        Text("settings.language.system".localized).tag("system")
                        Text("settings.language.english".localized).tag("en")
                        Text("settings.language.spanish".localized).tag("es")
                        Text("settings.language.chinese".localized).tag("zh-Hans")
                        Text("settings.language.japanese".localized).tag("ja")
                        Text("settings.language.filipino".localized).tag("fil")
                        Text("settings.language.korean".localized).tag("ko")
                        Text("settings.language.french".localized).tag("fr")
                        Text("settings.language.kazakh".localized).tag("kk")
                        Text("settings.language.cantonese".localized).tag("yue")
                        Text("settings.language.hebrew".localized).tag("he")
                        Text("settings.language.german".localized).tag("de")
                    } label: {
                        Label {
                            Text("settings.language".localized)
                        } icon: {
                            Image(systemName: "globe")
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: languageManager.currentLanguage) { oldValue, newValue in
                        // Force UI refresh when language changes
                        refreshID = UUID()
                    }

                    Picker(selection: accentColorPreference) {
                        Text("settings.accent_color.blue".localized).tag(AccentColorOption.blue)
                        Text("settings.accent_color.green".localized).tag(AccentColorOption.green)
                        Text("settings.accent_color.red".localized).tag(AccentColorOption.red)
                        Text("settings.accent_color.purple".localized).tag(AccentColorOption.purple)
                        Text("settings.accent_color.orange".localized).tag(AccentColorOption.orange)
                        Text("settings.accent_color.teal".localized).tag(AccentColorOption.teal)
                        Text("settings.accent_color.pink".localized).tag(AccentColorOption.pink)
                        Text("settings.accent_color.indigo".localized).tag(AccentColorOption.indigo)
                    } label: {
                        Label {
                            Text("settings.accent_color".localized)
                        } icon: {
                            Image(systemName: "paintbrush")
                        }
                    }
                    .pickerStyle(.menu)

                    Toggle(isOn: $tabBarHapticsEnabled) {
                        Label {
                            Text("settings.tab_bar_haptics".localized)
                        } icon: {
                            Image(systemName: "hand.tap")
                        }
                    }
                    .onChange(of: tabBarHapticsEnabled) { _, newValue in
                        // Confirm the new state with a quick haptic when turning ON
                        if newValue {
                            let generator = UIImpactFeedbackGenerator(style: .light)
                            generator.prepare()
                            generator.impactOccurred()
                        }
                    }

                    Toggle(isOn: Binding(
                        get: { actualNotificationStatus },
                        set: { newValue in
                            if newValue {
                                // Request permission if not already granted
                                UNUserNotificationCenter.current().getNotificationSettings { settings in
                                    DispatchQueue.main.async {
                                        if settings.authorizationStatus == .notDetermined {
                                            // Show onboarding overlay for first time
                                            showNotificationOverlay = true
                                        } else if settings.authorizationStatus == .denied {
                                            // Permission was denied, can't enable without going to settings
                                            actualNotificationStatus = false
                                        } else {
                                            // Already authorized, just update
                                            actualNotificationStatus = true
                                            notificationsEnabled = true
                                        }
                                    }
                                }
                            } else {
                                // User wants to disable - note: can't actually revoke system permission
                                // But we can track their preference
                                actualNotificationStatus = false
                                notificationsEnabled = false
                                notificationManager.checkNotificationStatus(previousStatus: true, currentStatus: false, isFromSettings: true)
                            }
                        }
                    )) {
                        Label {
                            Text("settings.notifications".localized)
                        } icon: {
                            Image(systemName: "bell")
                        }
                    }
                    .onChange(of: showNotificationOverlay) { oldValue, newValue in
                        // When overlay is dismissed, check the actual status
                        if !newValue {
                            UNUserNotificationCenter.current().getNotificationSettings { settings in
                                DispatchQueue.main.async {
                                    actualNotificationStatus = settings.authorizationStatus == .authorized
                                }
                            }
                        }
                    }
                } header: {
                    Text("settings.preferences".localized)
                        .textCase(nil)
                }

                // About the App Section
                Section {
                    NavigationLink(destination: AboutPOPOSView()) {
                        Label("settings.about_popos".localized, systemImage: "info.circle")
                    }
                    
                    NavigationLink(destination: FAQView()) {
                        Label("settings.faq".localized, systemImage: "questionmark.circle")
                    }
                    
                    NavigationLink(destination: WhatsNewView()) {
                        Label("settings.changelog".localized, systemImage: "sparkles")
                    }
                    
                    NavigationLink(destination: AboutMeView()) {
                        Label("settings.about_me".localized, systemImage: "person.circle")
                    }
                } header: {
                    Text("settings.about_app".localized)
                        .textCase(nil)
                }
                
                // External Links Section
                Section {
                    Button(action: {
                        if let url = URL(string: "https://sfpopos.app/contact") {
                            openURL(url, selectedURL: $selectedURL)
                        }
                    }) {
                        Label("settings.contact_us".localized, systemImage: "questionmark.circle.fill")
                    }
                    
                    Button(action: {
                        rateApp()
                    }) {
                        Label("settings.rate_us".localized, systemImage: "star.fill")
                    }
                } header: {
                    Text("settings.links".localized)
                        .textCase(nil)
                }
                
                Section {
                    NavigationLink {
                        LegalDocumentPageView(document: .privacy)
                    } label: {
                        Label("button.privacy_policy".localized, systemImage: "doc.text")
                    }
                    NavigationLink {
                        LegalDocumentPageView(document: .terms)
                    } label: {
                        Label("settings.terms_of_use".localized, systemImage: "doc.plaintext")
                    }
                } header: {
                    Text("settings.legal".localized)
                        .textCase(nil)
                }
                
                // Reset Section
                Section {
                    Button(action: {
                        showFactoryResetAlert = true
                    }) {
                        Label("settings.reset_data".localized, systemImage: "trash")
                            .foregroundColor(.red)
                    }
                }
                
                // Developer Section (Firestore role == admin)
                if authManager.isAdmin {
                    Section {
                        NavigationLink(destination: FeedbackListView()) {
                            Label("settings.developer.feedback".localized, systemImage: "exclamationmark.bubble.fill")
                        }
                    } header: {
                        Text("settings.developer.title".localized)
                            .textCase(nil)
                    } footer: {
                        Text("settings.developer.footer".localized)
                    }
                }
                
                // Version Section
                Section {
                    HStack {
                        Spacer()
                        VStack(spacing: 4) {
                            Text("settings.version_format".localized(with: appMarketingVersion))
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text("settings.build_format".localized(with: appBuildNumber))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 8)
                    .listRowBackground(Color.clear)
                }
            }
            .navigationTitle("settings.title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel(Text("button.done".localized))
                }
            }
            .id(refreshID) // Force refresh when language changes
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("AppLanguageChanged"))) { _ in
                refreshID = UUID()
            }
            .alert("alert.factory_reset.title".localized, isPresented: $showFactoryResetAlert) {
                Button("button.cancel".localized, role: .cancel) { }
                Button("button.restart".localized, role: .destructive) {
                    Task { @MainActor in
                        performFactoryReset()
                    }
                }
            } message: {
                Text("alert.factory_reset.message".localized)
            }
            .alert("alert.reset_complete.title".localized, isPresented: $showResetCompleteAlert) {
                Button("button.done".localized, role: .cancel) { }
            } message: {
                Text("alert.reset_complete.message".localized)
            }
            .inAppSafariSheet(url: $selectedURL)
            .fullScreenCover(isPresented: $showAuthSheet) {
                AuthFlowSheet(entry: .signIn)
            }
            .onAppear {
                // Check actual notification permission status
                UNUserNotificationCenter.current().getNotificationSettings { settings in
                    DispatchQueue.main.async {
                        actualNotificationStatus = settings.authorizationStatus == .authorized
                    }
                }
            }
            .alert("Notifications Enabled", isPresented: $notificationManager.showEnabledAlert) {
                Button("button.done".localized, role: .cancel) { }
            } message: {
                Text("alert.notifications.enabled".localized)
            }
            .alert("alert.notifications.disabled.title".localized, isPresented: $notificationManager.showDisabledAlert) {
                Button("button.done".localized, role: .cancel) { }
            } message: {
                Text("alert.notifications.disabled".localized)
            }
            .fullScreenCover(isPresented: $showNotificationOverlay) {
                let config = NotificationOnBoardingConfig(
                    title: "Stay Connected with\nPush Notifications",
                    content: "We will send you push notifications to keep you updated on the latest news and updates.",
                    notificationTitle: "SF POPOS",
                    notificationContent: "Stay updated with new POPOS and features!",
                    primaryButtonTitle: "Continue",
                    secondaryButtonTitle: "Ask Me Later"
                )
                
                NotificationOnBoarding(config: config) {
                    /// App Logo
                    Image(systemName: "building.2")
                        .font(.title2)
                        .foregroundStyle(.background)
                        .frame(width: 40, height: 40)
                        .background(.primary)
                        .clipShape(.rect(cornerRadius: 12))
                } onPermissionChange: { isApproved in
                    actualNotificationStatus = isApproved
                    notificationsEnabled = isApproved
                    if isApproved {
                        // Register for remote notifications to get device token
                        UIApplication.shared.registerForRemoteNotifications()
                        
                        // Send test notification after a brief delay
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            notificationManager.sendTestNotification()
                        }
                        
                        // Check and show alerts
                        notificationManager.checkNotificationStatus(previousStatus: false, currentStatus: true, isFromSettings: true)
                    } else {
                        notificationManager.checkNotificationStatus(previousStatus: true, currentStatus: false, isFromSettings: true)
                    }
                } onPrimaryButtonTap: {
                    showNotificationOverlay = false
                    // Refresh notification status
                    UNUserNotificationCenter.current().getNotificationSettings { settings in
                        DispatchQueue.main.async {
                            actualNotificationStatus = settings.authorizationStatus == .authorized
                        }
                    }
                } onSecondaryButtonTap: {
                    showNotificationOverlay = false
                }
            }
        }
    }
    
    /// Opens the App Store write-review page (not in-app Safari, no StoreKit review sheet).
    private func rateApp() {
        guard let appStoreURL = URL(string: "https://apps.apple.com/app/id6749281919?action=write-review") else { return }
        UIApplication.shared.open(appStoreURL, options: [:], completionHandler: nil)
    }
    
    private func performFactoryReset() {
        // Log out user if authenticated
        if authManager.isAuthenticated {
            authManager.signOut()
        }
        
        // Clear all UserDefaults data
        let domain = Bundle.main.bundleIdentifier!
        UserDefaults.standard.removePersistentDomain(forName: domain)
        UserDefaults.standard.synchronize()
        
        // Reset managers
        FavoritesManager.shared.clearAllFavorites()
        VisitedManager.shared.clearAllVisited()
        
        // Reset theme to default
        themeManager.selectedTheme = "System"
        
        // Reset language to system
        languageManager.currentLanguage = "system"
        
        // Reset onboarding
        onboardingManager.resetOnboarding()
        
        // Clear notification badge and requests
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        
        // Show completion alert
        showResetCompleteAlert = true
    }
}

// FAQ View with all questions and answers
struct FAQView: View {
    @State private var selectedURL: URL?
    @State private var expandedItems: Set<String> = []
    @State private var faqSearchText = ""
    
    private var faqSearchQuery: String {
        faqSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    // All FAQ items with localization keys
    private var allFAQItems: [(key: String, question: String, answer: String, linkText: String?, linkURL: String?, suffix: String)] {
        [
            ("app_size", "faq.question.app_size".localized, "faq.answer.app_size".localized, nil, nil, ""),
            ("more_popos", "faq.question.more_popos".localized, "faq.answer.more_popos".localized, nil, nil, ""),
            ("send_feedback", "faq.question.send_feedback".localized, "faq.answer.send_feedback".localized, "faq.answer.send_feedback.link".localized, "https://forms.gle/fUgtzfSYU6FgvaXA7", ""),
            ("bug", "faq.question.bug".localized, "faq.answer.bug".localized, "faq.answer.bug.link".localized, "https://forms.gle/HyfWz5Q8TRmjZhov8", "faq.answer.bug.suffix".localized),
            ("location_permission", "faq.question.location_permission".localized, "faq.answer.location_permission".localized, nil, nil, ""),
            ("offline", "faq.question.offline".localized, "faq.answer.offline".localized, nil, nil, ""),
            ("map_visibility", "faq.question.map_visibility".localized, "faq.answer.map_visibility".localized, nil, nil, ""),
            ("update_frequency", "faq.question.update_frequency".localized, "faq.answer.update_frequency".localized, nil, nil, ""),
            ("add_favorites", "faq.question.add_favorites".localized, "faq.answer.add_favorites".localized, nil, nil, ""),
            ("share", "faq.question.share".localized, "faq.answer.share".localized, nil, nil, ""),
            ("report_incorrect", "faq.question.report_incorrect".localized, "faq.answer.report_incorrect".localized, "faq.answer.report_incorrect.link".localized, "https://forms.gle/XUqSAsoTzUbN46pQ6", "faq.answer.report_incorrect.suffix".localized),
            ("map_vs_list", "faq.question.map_vs_list".localized, "faq.answer.map_vs_list".localized, nil, nil, ""),
            ("free", "faq.question.free".localized, "faq.answer.free".localized, nil, nil, ""),
            ("internet_required", "faq.question.internet_required".localized, "faq.answer.internet_required".localized, nil, nil, ""),
            ("contact_developer", "faq.question.contact_developer".localized, "faq.answer.contact_developer".localized, "faq.answer.contact_developer.link".localized, "https://sfpopos.app/contact", "faq.answer.contact_developer.suffix".localized),
            ("suggest_features", "faq.question.suggest_features".localized, "faq.answer.suggest_features".localized, "faq.answer.suggest_features.link".localized, "https://forms.gle/jMyv6ZqpVirTncB5A", "faq.answer.suggest_features.suffix".localized),
            ("different", "faq.question.different".localized, "faq.answer.different".localized, nil, nil, ""),
            ("slow", "faq.question.slow".localized, "faq.answer.slow".localized, nil, nil, ""),
            ("notifications", "faq.question.notifications".localized, "faq.answer.notifications".localized, nil, nil, ""),
            ("map_location", "faq.question.map_location".localized, "faq.answer.map_location".localized, nil, nil, ""),
            ("reset_app", "faq.question.reset_app".localized, "faq.answer.reset_app".localized, nil, nil, "")
        ]
    }
    
    /// FAQ entries matching the search query (questions, answers, and link labels).
    private var displayedFAQItems: [(key: String, question: String, answer: String, linkText: String?, linkURL: String?, suffix: String)] {
        guard !faqSearchQuery.isEmpty else { return allFAQItems }
        return allFAQItems.filter { item in
            item.question.localizedCaseInsensitiveContains(faqSearchQuery) ||
            item.answer.localizedCaseInsensitiveContains(faqSearchQuery) ||
            (item.linkText?.localizedCaseInsensitiveContains(faqSearchQuery) ?? false) ||
            item.suffix.localizedCaseInsensitiveContains(faqSearchQuery)
        }
    }
    
    var body: some View {
        List {
            Section {
                if displayedFAQItems.isEmpty && !faqSearchQuery.isEmpty {
                    ContentUnavailableView.search(text: faqSearchText)
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(Array(displayedFAQItems.enumerated()), id: \.element.key) { _, item in
                        DisclosureGroup(
                            isExpanded: Binding(
                                get: { expandedItems.contains(item.key) },
                                set: { isExpanded in
                                    if isExpanded {
                                        expandedItems.insert(item.key)
                                    } else {
                                        expandedItems.remove(item.key)
                                    }
                                }
                            )
                        ) {
                            FAQItem(
                                question: item.question,
                                answer: item.answer,
                                linkText: item.linkText,
                                linkURL: item.linkURL,
                                suffix: item.suffix
                            )
                            .padding(.vertical, 4)
                        } label: {
                            Text(item.question)
                                .font(.headline)
                                .foregroundColor(.primary)
                        }
                    }
                }
            }
        }
        .navigationTitle("nav.faq".localized)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $faqSearchText, prompt: "faq.search.prompt".localized)
        .inAppSafariSheet(url: $selectedURL)
    }
}

/// Opens `http`/`https` in `SFSafariViewController` via `.inAppSafariSheet`. Other schemes use the system handler (e.g. Mail for `mailto:`).
func openURL(_ url: URL, selectedURL: Binding<URL?>) {
    let scheme = url.scheme?.lowercased() ?? ""
    if scheme == "http" || scheme == "https" {
        selectedURL.wrappedValue = url
    } else {
        UIApplication.shared.open(url)
    }
}

// FAQ Item Component (answer only, question is in DisclosureGroup label)
struct FAQItem: View {
    let question: String
    let answer: String
    var linkText: String? = nil
    var linkURL: String? = nil
    var suffix: String = ""
    @State private var selectedURL: URL?
    
    var body: some View {
        if let linkText = linkText, let linkURL = linkURL, let url = URL(string: linkURL) {
            (Text(answer) + Text(" ") + Text(linkText).foregroundColor(.blue).underline() + Text(suffix))
                .font(.body)
                .foregroundColor(.secondary)
                .onTapGesture {
                    // Open link when tapped anywhere on the text
                    openURL(url, selectedURL: $selectedURL)
                }
                .inAppSafariSheet(url: $selectedURL)
        } else {
            Text(answer)
                .font(.body)
                .foregroundColor(.secondary)
        }
    }
}

struct WhatsNewView: View {
    var body: some View {
        List {
            // v1.8.0
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text("changelog.date.may_7_2026".localized)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .padding(.bottom, 4)
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(
                            [
                                "Settings moved out of the tab bar — open it from the gear icon on the home screen",
                                "Added 28 new POPOS locations across the city (with placeholder photos until we capture them)",
                                "New Tab Bar Haptics setting — feel a subtle tap when switching tabs",
                                "Reordered Preferences and refreshed icons (paintbrush for Accent Color)",
                                "Sign In with Apple and Google buttons now use opposite contrast: dark icons in Light mode, light icons in Dark mode",
                                "Login and Sign Up forms got a polish in Dark mode — subtle border and easier-to-read placeholders",
                                "Favorites now uses a clean segmented filter (All, Visited, To visit) that scrolls with the list",
                                "Tap the Home tab again to scroll back to the top, just like Favorites and Settings",
                                "Location detail pages now reveal the title in the nav bar as you scroll, like native iOS apps",
                                "Added a small disclaimer on the Welcome screen clarifying we're not affiliated with the City of San Francisco",
                                "Apple Watch: added all 28 new POPOS locations with \"Photo Coming Soon\" placeholders",
                                "Apple Watch: compact Settings layout with denser native rows",
                                "Apple Watch: full version history is now available in Settings → Changelog",
                                "Apple Watch: FAQ now uses dividers between each question and answer for clearer reading",
                                "Apple Watch: renamed \"Privacy\" to \"Privacy Policy\" in Settings",
                                "Apple Watch: hours overlay close button is now a simple X",
                                "Apple Watch: footer credit (Made with ❤️ by Samuel Snow) stacked vertically",
                                "Minor bug fixes and improvements"
                            ],
                            id: \.self
                        ) { item in
                            HStack(alignment: .top, spacing: 8) {
                                Text("•")
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                                Text(item)
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.leading, 4)
                        }
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Text("v1.8.0")
            }

            // v1.7.1
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text("changelog.date.april_28_2026".localized)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .padding(.bottom, 4)
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(
                            [
                                "Updated Settings page UI",
                                "Updated Account page",
                                "Updated profile picture support",
                                "Updated legal pages",
                                "Minor bug fixes and improvements"
                            ],
                            id: \.self
                        ) { item in
                            HStack(alignment: .top, spacing: 8) {
                                Text("•")
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                                Text(item)
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.leading, 4)
                        }
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Text("v1.7.1")
            }

            // v1.7.0
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text("changelog.date.march_21_2026".localized)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .padding(.bottom, 4)
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(
                            [
                                "Sort and filter locations by amenities",
                                "Updated amenity icons",
                                "Share button moved to the top right for a cleaner experience",
                                "Minor bug fixes and improvements"
                            ],
                            id: \.self
                        ) { item in
                            HStack(alignment: .top, spacing: 8) {
                                Text("•")
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                                Text(item)
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.leading, 4)
                        }
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Text("v1.7.0")
            }
            
            // v1.6.9
            Section {
                ChangelogVersionView(
                    version: "v1.6.9",
                    date: "February 20, 2026",
                    newFeatures: [
                        "Added support for tinted app icon",
                        "New onboarding background video"
                    ],
                    uiImprovements: [
                        "Navigation bar minimizes on scroll"
                    ],
                    bugFixes: [
                        "Fixed issues in several languages",
                        "Other minor bug fixes and improvements"
                    ]
                )
            } header: {
                Text("v1.6.9")
            }
            
            // v1.6.8
            Section {
                ChangelogVersionView(
                    version: "v1.6.8",
                    date: "December 23, 2025",
                    newFeatures: [
                        "Added support for multiple languages, including English, Spanish, Chinese (Simplified), Japanese, Filipino, Korean, French, Kazakh, Cantonese, Hebrew, and German, with more coming soon",
                        "You can now filter locations directly on the map for faster discovery",
                        "Added a new POPOS location: Daggett Park",
                        "Filters are smarter and now automatically exclude closed locations",
                        "New filter option for places that are open 24/7",
                        "Updated app shortcuts for quicker access to key features",
                        "Improved the Surprise Me loading experience",
                        "Push notifications have been refreshed and improved"
                    ],
                    uiImprovements: [
                        "Images are now larger on tablets, making locations easier to view",
                        "Fixed an issue on tablets where search results appeared too large",
                        "Cleaned up and improved in-app links",
                        "Updated the About page with clearer and more up-to-date information"
                    ],
                    technicalImprovements: [
                        "Fixed minor bugs and made general performance improvements",
                        "When deleting the app, you can now leave feedback to help shape future updates"
                    ],
                    removed: [
                        "Removed App Clip"
                    ]
                )
            } header: {
                Text("v1.6.8")
            }
            
            // v1.6.7
            Section {
                ChangelogVersionView(
                    version: "v1.6.7",
                    date: "December 15, 2025",
                    newFeatures: [
                        "Added Google/added account so you can log into your accounts and save all of your data to your account",
                        "New search page"
                    ],
                    uiImprovements: [
                        "Remove the header from the map page",
                        "Bottom navbar now shows on all pages except for the popos overlays"
                    ],
                    bugFixes: [
                        "Minor bugs and fixes"
                    ]
                )
            } header: {
                Text("v1.6.7")
            }
            
            // v1.6.6
            Section {
                ChangelogVersionView(
                    version: "v1.6.6",
                    date: "December 18, 2025",
                    newFeatures: [
                        "Added a new toggle to choose how your links open inside the app"
                    ],
                    uiImprovements: [
                        "Updated Home page UI",
                        "Updated settings page UI"
                    ],
                    bugFixes: [
                        "Minor bugs and fixes"
                    ]
                )
            } header: {
                Text("v1.6.6")
            }
            
            // v1.6.5
            Section {
                ChangelogVersionView(
                    version: "v1.6.5",
                    date: "December 11, 2025",
                    technicalImprovements: [
                        "Added iOS 26 support"
                    ],
                    bugFixes: [
                        "Fixed a bunch of minor bugs and improvements"
                    ]
                )
            } header: {
                Text("v1.6.5")
            }
            
            // v1.6.4
            Section {
                ChangelogVersionView(
                    version: "v1.6.4",
                    date: "November 25, 2025",
                    newFeatures: [
                        "Now available on your Apple Watch!"
                    ],
                    technicalImprovements: [
                        "Switched to natively built on iOS"
                    ],
                    bugFixes: [
                        "Fixed a bunch of minor bugs and improvements",
                        "Fixed an issue where users couldn't find their current location on the map"
                    ]
                )
            } header: {
                Text("v1.6.4")
            }
            
            // v1.6.3
            Section {
                ChangelogVersionView(
                    version: "v1.6.3",
                    date: "November 14, 2024",
                    bugFixes: [
                        "Minor fixes and improvements"
                    ]
                )
            } header: {
                Text("v1.6.3")
            }
            
            // v1.6.2
            Section {
                ChangelogVersionView(
                    version: "v1.6.2",
                    date: "November 13, 2024",
                    newFeatures: [
                        "Added an \"X\" close button to the recommended-permissions overlay during onboarding, plus haptic feedback"
                    ],
                    uiImprovements: [
                        "Updated onboarding text to: \"Welcome to San Francisco's privately owned public open spaces.\"",
                        "Updated iOS 26 icons",
                        "Updated the homepage UI",
                        "Updated the Visited Places overlay"
                    ],
                    bugFixes: [
                        "Fixed incorrect information shown during onboarding",
                        "Reduced excess padding on the Map page"
                    ],
                    removed: [
                        "Removed Shortcuts"
                    ]
                )
            } header: {
                Text("v1.6.2")
            }
            
            // v1.6.1
            Section {
                ChangelogVersionView(
                    version: "v1.6.1",
                    date: "September 27, 2025",
                    bugFixes: [
                        "Fix an issue where, when you mark a place as visited, it wouldn't save"
                    ]
                )
            } header: {
                Text("v1.6.1")
            }
            
            // v1.6
            Section {
                ChangelogVersionView(
                    version: "v1.6",
                    date: "September 26, 2025",
                    newFeatures: [
                        "Added legal links to the profile page",
                        "Added weather integration",
                        "Added loading messages",
                        "Added pull to reload",
                        "Added copy to clipboard",
                        "Added FAQ",
                        "Added IOS 26 support",
                        "Added android 16 support",
                        "Added interactive map in POPOS detail modal",
                        "Added surprise me button",
                        "Added Visted Places"
                    ],
                    uiImprovements: [
                        "Updated POPOS Detail UI",
                        "Updated a few links",
                        "Updated edge-to-edge",
                        "Updated map",
                        "Updated icons",
                        "Updated homepage UI",
                        "Updated sharing"
                    ],
                    bugFixes: [
                        "Fixed an issue with the \"Rate Us\"",
                        "Fixed search bar issue"
                    ],
                    removed: [
                        "Removed \"Recent Searches\"",
                        "Removed Search Bar from Favorites",
                        "Removed the User's name added to the loading screen"
                    ]
                )
            } header: {
                Text("v1.6")
            }
            
            // v1.5
            Section {
                ChangelogVersionView(
                    version: "v1.5",
                    date: "September 5, 2025",
                    newFeatures: [
                        "POPOS Cards now display distance",
                        "Reset data functionality",
                        "Developer mode",
                        "User's name added to loading screen",
                        "Enhanced themes",
                        "Updated notifications"
                    ],
                    uiImprovements: [
                        "Updated profile page",
                        "Updated settings page UI",
                        "Updated filters"
                    ],
                    bugFixes: [
                        "Fixed welcome message on the homepage from loading each time"
                    ],
                    removed: [
                        "543 Howard (Office building is for lease and no longer open)"
                    ]
                )
            } header: {
                Text("v1.5")
            }
            
            // v1.4
            Section {
                ChangelogVersionView(
                    version: "v1.4",
                    date: "August 30, 2025",
                    newFeatures: [
                        "Added comprehensive push notification support",
                        "Added helpful etiquette reminders for POPOS visitors",
                        "Enhanced app responsiveness and performance"
                    ],
                    uiImprovements: [
                        "Updated logo",
                        "Updated user interface and layout",
                        "Updated spacing and organization throughout the app"
                    ],
                    technicalImprovements: [
                        "Integrated expo-notifications",
                        "Improved app loading times"
                    ],
                    bugFixes: [
                        "Fixed map crashes on Android devices",
                        "Resolved various platform-specific issues"
                    ]
                )
            } header: {
                Text("v1.4")
            }
            
            // v1.3
            Section {
                ChangelogVersionView(
                    version: "v1.3",
                    date: "August 23, 2025",
                    newFeatures: [
                        "Completely redesigned onboarding with minimal white background, typewriter effect, and smooth animations",
                        "Added location permission request with auto-trigger",
                        "Replaced dots with elegant animated progress bar",
                        "Added confetti animation when completing onboarding",
                        "Added subtle haptic feedback for all button interactions throughout onboarding"
                    ],
                    uiImprovements: [
                        "Improved button fade-in and slide-up animations",
                        "Added intelligent back/forward navigation",
                        "Fixed padding and spacing issues on profile page",
                        "Improved padding and margins on favorites page",
                        "Updated app logo",
                        "Added 4-screen onboarding flow with location permission integration",
                        "Updated light/dark theme support throughout onboarding"
                    ],
                    technicalImprovements: [
                        "Improved animation performance with proper cleanup, ref management, and native driver usage",
                        "Fixed hooks usage patterns to prevent \"Rendered more hooks\" errors",
                        "Added proper cleanup for all animations, timeouts, and intervals to prevent memory leaks",
                        "Implemented smart screen tracking to prevent animation conflicts during navigation"
                    ],
                    bugFixes: [
                        "Fixed glitchy behavior when quickly navigating between onboarding screens",
                        "Resolved issues with buttons appearing on wrong screens or showing duplicate options",
                        "Fixed animation cleanup that was causing performance issues and visual glitches",
                        "Resolved Android and iOS specific issues"
                    ]
                )
            } header: {
                Text("v1.3")
            }
            
            // v1.2
            Section {
                ChangelogVersionView(
                    version: "v1.2",
                    date: "August 16, 2025",
                    newFeatures: [
                        "Added Lottie animations to the onboarding",
                        "Added reset onboarding experience button",
                        "Added tablet support"
                    ],
                    uiImprovements: [
                        "Moved \"Report Issue\" to \"Contribute to SF POPOS\" section",
                        "Added a dedicated \"Tutorial & Onboarding\" section",
                        "Removed Quick Actions",
                        "Fixed transitions"
                    ],
                    technicalImprovements: [
                        "Integrated multiple Lottie animations",
                        "Updated profile sections with better grouping",
                        "Updated onboarding with relevant animations"
                    ],
                    bugFixes: [
                        "Fixed map animation not fitting properly in circular container",
                        "Resolved profile page layout issues and improved user flow",
                        "Fixed duplicate text problems (\"Open Open\", \"Closed Closed\") and improved hours status accuracy",
                        "Added proper \"Unknown\" status display for places with unclear or unavailable hours information"
                    ]
                )
            } header: {
                Text("v1.2")
            }
            
            // v1.1.0
            Section {
                ChangelogVersionView(
                    version: "v1.1.0",
                    date: "August 12, 2025",
                    newFeatures: [
                        "Added new onboarding screen highlighting that the app is completely free",
                        "Added new section in profile to submit new POPOS locations via Google Forms"
                    ],
                    uiImprovements: [
                        "Updated filtering system with 5 core features",
                        "Removed the \"App Overview\" section from profile page",
                        "Removed glow effect from search bar on favorites page",
                        "Removed checkmark icons from amenities in POPOS detail overlays",
                        "Fixed text cutoff issue for \"Wednesday\" in POPOS schedule overlays"
                    ],
                    technicalImprovements: [
                        "Resolved missing icon mappings and type exports for improved reliability",
                        "Removed invalid onError prop and improved map error handling",
                        "Updated \"Report an Issue\" functionality to open in-app web view instead of external browser",
                        "Added \"Reset Tutorial\" functionality to properly reset onboarding state",
                        "Removed duplicate filters",
                        "Removed beta branding, welcome pop-ups, and \"thank you to our beta testers\" messages"
                    ],
                    bugFixes: [
                        "Fixed all TypeScript compilation errors",
                        "Fixed text being cut off in weekly schedule display",
                        "Fixed and issue where bottem navbar wasnt updating when switching themes"
                    ]
                )
            } header: {
                Text("v1.1.0")
            }
            
            // v1.0.0
            Section {
                ChangelogVersionView(
                    version: "v1.0.0",
                    date: "Initial Release",
                    newFeatures: [
                        "Discover San Francisco's POPOS locations",
                        "Interactive map with location details",
                        "Favorites system for saving preferred locations",
                        "Search and filtering capabilities",
                        "Dark/Light theme support"
                    ]
                )
            } header: {
                Text("v1.0.0")
            }
        }
        .navigationTitle("nav.changelog".localized)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// Changelog Version Component
struct ChangelogVersionView: View {
    let version: String
    let date: String
    var newFeatures: [String] = []
    var uiImprovements: [String] = []
    var technicalImprovements: [String] = []
    var bugFixes: [String] = []
    var removed: [String] = []
    
    // Helper to localize changelog items
    private func localizeChangelogItem(_ item: String, version: String, category: String, index: Int) -> String {
        // Create a key from the version, category, and index
        let key = "changelog.\(version.replacingOccurrences(of: ".", with: "_")).\(category).\(index)"
        // Use LanguageManager to get the correct bundle for localization
        let bundle = LanguageManager.shared.bundle
        let localized = NSLocalizedString(key, bundle: bundle, comment: "")
        // If no translation found, return original
        if localized == key {
            return item
        }
        return localized
    }
    
    // Helper to localize dates
    private func localizeDate(_ dateString: String) -> String {
        if dateString == "Initial Release" {
            return "changelog.date.initial_release".localized
        }
        // Convert date string to localization key
        let key = "changelog.date.\(dateString.lowercased().replacingOccurrences(of: ", ", with: "_").replacingOccurrences(of: " ", with: "_"))"
        let bundle = LanguageManager.shared.bundle
        let localized = NSLocalizedString(key, bundle: bundle, comment: "")
        // If no translation found, return original
        if localized == key {
            return dateString
        }
        return localized
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Date
            Text(localizeDate(date))
                .font(.subheadline)
                .foregroundColor(.secondary)
                .padding(.bottom, 4)
            
            // New Features
            if !newFeatures.isEmpty {
                ChangelogSection(
                    title: "changelog.section.new_features".localized,
                    items: newFeatures.enumerated().map { index, item in
                        localizeChangelogItem(item, version: version, category: "new_features", index: index + 1)
                    },
                    icon: "sparkles"
                )
            }
            
            // UI/UX Improvements
            if !uiImprovements.isEmpty {
                ChangelogSection(
                    title: "changelog.section.ui_improvements".localized,
                    items: uiImprovements.enumerated().map { index, item in
                        localizeChangelogItem(item, version: version, category: "ui_improvements", index: index + 1)
                    },
                    icon: "paintbrush"
                )
            }
            
            // Technical Improvements
            if !technicalImprovements.isEmpty {
                ChangelogSection(
                    title: "changelog.section.technical".localized,
                    items: technicalImprovements.enumerated().map { index, item in
                        localizeChangelogItem(item, version: version, category: "technical", index: index + 1)
                    },
                    icon: "wrench"
                )
            }
            
            // Bug Fixes
            if !bugFixes.isEmpty {
                ChangelogSection(
                    title: "changelog.section.bug_fixes".localized,
                    items: bugFixes.enumerated().map { index, item in
                        localizeChangelogItem(item, version: version, category: "bug_fixes", index: index + 1)
                    },
                    icon: "ladybug"
                )
            }
            
            // Removed
            if !removed.isEmpty {
                ChangelogSection(
                    title: "changelog.section.removed".localized,
                    items: removed.enumerated().map { index, item in
                        localizeChangelogItem(item, version: version, category: "removed", index: index + 1)
                    },
                    icon: "trash"
                )
            }
        }
        .padding(.vertical, 4)
    }
}

// Changelog Section Component
struct ChangelogSection: View {
    let title: String
    let items: [String]
    let icon: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
            }
            .padding(.top, 8)
            
            ForEach(items, id: \.self) { item in
                HStack(alignment: .top, spacing: 8) {
                    Text("•")
                        .foregroundColor(.secondary)
                        .font(.caption)
                    Text(item)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.leading, 4)
            }
        }
    }
}

struct AboutMeView: View {
    @State private var selectedURL: URL?
    @State private var profileImage: UIImage?
    @State private var appearAnimation = false
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Hero Profile Section
                HeroProfileSection(
                    image: profileImage,
                    appear: appearAnimation
                )
                .padding(.horizontal, 16)
                .padding(.top, 8)
                
                // About Section
                AboutMeSection(appear: appearAnimation)
                    .padding(.horizontal, 16)
                    .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                
                // Story Section
                StorySection(appear: appearAnimation)
                    .padding(.horizontal, 16)
                    .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                
                // Quick Facts Grid
                QuickFactsGrid(appear: appearAnimation)
                    .padding(.horizontal, 16)
                    .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                
                // Connect Section
                ConnectSection(
                    appear: appearAnimation,
                    selectedURL: $selectedURL
                )
                .padding(.horizontal, 16)
                .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                .padding(.bottom, horizontalSizeClass == .compact ? 24 : 40)
            }
        }
        .navigationTitle("nav.about_me".localized)
        .navigationBarTitleDisplayMode(.inline)
        .inAppSafariSheet(url: $selectedURL)
        .onAppear {
            appearAnimation = true
            loadProfileImage()
        }
    }
    
    private func loadProfileImage() {
        // Load profile image from assets
        if let image = UIImage(named: "Samuel-Snow") {
            profileImage = image
        }
    }
}

// MARK: - About Me Components

// Hero Profile Section
struct HeroProfileSection: View {
    let image: UIImage?
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var heroHeight: CGFloat {
        horizontalSizeClass == .compact ? 280 : 400
    }
    
    private var nameFontSize: CGFloat {
        horizontalSizeClass == .compact ? 32 : 42
    }
    
    private var roleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 14 : 16
    }
    
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Background Image or Gradient
            if let image = image {
                GeometryReader { geometry in
                    VStack {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(
                                width: geometry.size.width,
                                height: heroHeight + (horizontalSizeClass == .compact ? 100 : 140)
                            )
                        Spacer()
                    }
                }
                .frame(height: heroHeight)
                .clipped()
                .overlay {
                    LinearGradient(
                        colors: [.clear, .black.opacity(0.8)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            } else {
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.075, green: 0.925, blue: 0.427).opacity(0.3),
                                Color(red: 0.075, green: 0.925, blue: 0.427).opacity(0.6)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(height: heroHeight)
            }
            
            // Overlay Content
            VStack(alignment: .leading, spacing: 8) {
                Text("about_me.name".localized)
                    .font(.system(size: nameFontSize, weight: .black))
                    .foregroundColor(.white)
                    .tracking(-0.5)
                
                HStack(spacing: 8) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.system(size: roleFontSize))
                    Text("about_me.location".localized)
                        .font(.system(size: roleFontSize))
                }
                .foregroundColor(.white.opacity(0.9))
                
                Text("about_me.role".localized)
                    .font(.system(size: roleFontSize))
                    .foregroundColor(Color(red: 0.075, green: 0.925, blue: 0.427))
                    .fontWeight(.semibold)
                
                Rectangle()
                    .fill(Color(red: 0.075, green: 0.925, blue: 0.427))
                    .frame(width: horizontalSizeClass == .compact ? 40 : 48, height: 4)
                    .cornerRadius(2)
            }
            .padding(horizontalSizeClass == .compact ? 16 : 24)
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 20)
            .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.1), value: appear)
        }
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
    }
}

// About Me Section
struct AboutMeSection: View {
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 28 : 36
    }
    
    private var descriptionFontSize: CGFloat {
        horizontalSizeClass == .compact ? 14 : 16
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 12 : 16) {
            // Label
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(red: 0.075, green: 0.925, blue: 0.427))
                    .frame(width: 8, height: 8)
                Text("about_me.about_samuel".localized)
                    .font(.system(size: horizontalSizeClass == .compact ? 10 : 12, weight: .bold))
                    .foregroundColor(.secondary)
                    .tracking(2)
            }
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 10)
            .animation(.easeOut(duration: 0.5).delay(0.2), value: appear)
            
            // Description
            Text("about_me.about_description".localized)
                .font(.system(size: descriptionFontSize))
                .foregroundColor(.secondary)
                .lineSpacing(4)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.3), value: appear)
        }
    }
}

// Story Section
struct StorySection: View {
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 28 : 36
    }
    
    private var storyFontSize: CGFloat {
        horizontalSizeClass == .compact ? 14 : 16
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 12 : 16) {
            // Label
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(red: 0.075, green: 0.925, blue: 0.427))
                    .frame(width: 8, height: 8)
                Text("about_me.why_created".localized)
                    .font(.system(size: horizontalSizeClass == .compact ? 10 : 12, weight: .bold))
                    .foregroundColor(.secondary)
                    .tracking(2)
            }
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 10)
            .animation(.easeOut(duration: 0.5).delay(0.4), value: appear)
            
            // Title
            Text("about_me.story_title".localized)
                .font(.system(size: titleFontSize, weight: .black))
                .foregroundColor(.primary)
                .tracking(-1)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.5), value: appear)
            
            // Story Part 1
            Text("about_me.story_part1".localized)
                .font(.system(size: storyFontSize))
                .foregroundColor(.secondary)
                .lineSpacing(4)
                .padding(.leading, 16)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(Color(red: 0.075, green: 0.925, blue: 0.427).opacity(0.3))
                        .frame(width: 4)
                }
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.6), value: appear)
            
            // Story Part 2
            Text("about_me.story_part2".localized)
                .font(.system(size: storyFontSize))
                .foregroundColor(.secondary)
                .lineSpacing(4)
                .padding(.leading, 16)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(Color(red: 0.075, green: 0.925, blue: 0.427).opacity(0.3))
                        .frame(width: 4)
                }
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.7), value: appear)
        }
    }
}

// Quick Facts Grid
struct QuickFactsGrid: View {
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    var body: some View {
        VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 16 : 24) {
            Text("about_me.quick_facts".localized)
                .font(.system(size: horizontalSizeClass == .compact ? 10 : 12, weight: .black))
                .foregroundColor(.primary)
                .tracking(2)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.8), value: appear)
            
            // Grid Layout
            VStack(spacing: horizontalSizeClass == .compact ? 12 : 16) {
                HStack(spacing: horizontalSizeClass == .compact ? 12 : 16) {
                    QuickFactCard(
                        icon: "graduationcap.fill",
                        title: "about_me.fact.student".localized,
                        subtitle: "about_me.fact.student_subtitle".localized,
                        delay: 0.9,
                        appear: appear
                    )
                    
                    QuickFactCard(
                        icon: "iphone",
                        title: "about_me.fact.ios_dev".localized,
                        subtitle: "about_me.fact.ios_dev_subtitle".localized,
                        delay: 0.95,
                        appear: appear
                    )
                }
                
                HStack(spacing: horizontalSizeClass == .compact ? 12 : 16) {
                    QuickFactCard(
                        icon: "building.2.fill",
                        title: "about_me.fact.sf_local".localized,
                        subtitle: "about_me.fact.sf_local_subtitle".localized,
                        delay: 1.0,
                        appear: appear
                    )
                    
                    QuickFactCard(
                        icon: "laptopcomputer",
                        title: "about_me.fact.tech".localized,
                        subtitle: "about_me.fact.tech_subtitle".localized,
                        delay: 1.05,
                        appear: appear
                    )
                }
            }
        }
    }
}

// Quick Fact Card
struct QuickFactCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let delay: Double
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var iconSize: CGFloat {
        horizontalSizeClass == .compact ? 24 : 28
    }
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 14 : 16
    }
    
    private var subtitleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 11 : 12
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 8 : 10) {
            Image(systemName: icon)
                .font(.system(size: iconSize))
                .foregroundColor(Color(red: 0.075, green: 0.925, blue: 0.427))
            
            Text(title)
                .font(.system(size: titleFontSize, weight: .bold))
                .foregroundColor(.primary)
            
            Text(subtitle)
                .font(.system(size: subtitleFontSize))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(horizontalSizeClass == .compact ? 16 : 20)
        .background {
            Color(.systemBackground)
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                }
        }
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 4)
        .opacity(appear ? 1 : 0)
        .scaleEffect(appear ? 1 : 0.9)
        .animation(.spring(response: 0.5, dampingFraction: 0.75).delay(delay), value: appear)
    }
}

// Connect Section
struct ConnectSection: View {
    let appear: Bool
    @Binding var selectedURL: URL?
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 20 : 24
    }
    
    private var descriptionFontSize: CGFloat {
        horizontalSizeClass == .compact ? 13 : 14
    }
    
    var body: some View {
        Button(action: {
            if let url = URL(string: "http://samuelsnow.framer.website/") {
                openURL(url, selectedURL: $selectedURL)
            }
        }) {
            ZStack(alignment: .topTrailing) {
                VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 10 : 12) {
                    HStack {
                        Image(systemName: "globe")
                            .font(.system(size: horizontalSizeClass == .compact ? 28 : 32))
                            .foregroundColor(.white)
                        
                        Spacer()
                        
                        Image(systemName: "arrow.right")
                            .font(.system(size: horizontalSizeClass == .compact ? 20 : 24, weight: .bold))
                            .foregroundColor(.white.opacity(0.8))
                    }
                    
                    Text("about_me.lets_connect".localized)
                        .font(.system(size: titleFontSize, weight: .black))
                        .foregroundColor(.white)
                    
                    Text("about_me.visit_website".localized)
                        .font(.system(size: descriptionFontSize))
                        .foregroundColor(.white.opacity(0.9))
                        .lineSpacing(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(horizontalSizeClass == .compact ? 18 : 24)
                .background {
                    ZStack {
                        Color(red: 0.075, green: 0.925, blue: 0.427)
                        Image(systemName: "globe")
                            .font(.system(size: horizontalSizeClass == .compact ? 100 : 120))
                            .foregroundColor(.white.opacity(0.1))
                            .offset(x: 30, y: 30)
                    }
                }
                .cornerRadius(12)
                .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
            }
        }
        .buttonStyle(.plain)
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 20)
        .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(1.1), value: appear)
    }
}

// About POPOS View
struct AboutPOPOSView: View {
    @State private var appearAnimation = false
    @State private var heroImage: UIImage?
    @State private var atriumImage: UIImage?
    @State private var plazaImage: UIImage?
    @State private var terraceImage: UIImage?
    @State private var groveImage: UIImage?
    
    // Get locations for each category
    private var heroLocation: POPOSLocation {
        LocationDataManager.shared.allLocations.first { $0.name == "100 First" } ?? LocationDataManager.shared.allLocations[0]
    }
    
    private var atriumLocation: POPOSLocation {
        LocationDataManager.shared.allLocations.first { $0.name == "Millenium Tower Atrium" } ?? LocationDataManager.shared.allLocations.first { $0.amenities?.contains("Atrium") == true } ?? LocationDataManager.shared.allLocations[0]
    }
    
    private var plazaLocation: POPOSLocation {
        LocationDataManager.shared.allLocations.first { $0.name == "101 California" } ?? LocationDataManager.shared.allLocations.first { $0.amenities?.contains("Plaza") == true } ?? LocationDataManager.shared.allLocations[0]
    }
    
    private var terraceLocation: POPOSLocation {
        LocationDataManager.shared.allLocations.first { $0.name == "150 California" } ?? LocationDataManager.shared.allLocations.first { $0.amenities?.contains("Terrace") == true } ?? LocationDataManager.shared.allLocations[0]
    }
    
    private var groveLocation: POPOSLocation {
        LocationDataManager.shared.allLocations.first { $0.name == "Transamerica Redwood Park" } ?? LocationDataManager.shared.allLocations.first { $0.amenities?.contains("Garden") == true } ?? LocationDataManager.shared.allLocations[0]
    }
    
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Hero Image Section
                HeroImageSection(
                    image: heroImage,
                    location: heroLocation,
                    appear: appearAnimation
                )
                .padding(.horizontal, 16)
                .padding(.top, 8)
                
                // Mission Section
                MissionSection(appear: appearAnimation)
                    .padding(.horizontal, 16)
                    .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                
                // Visual Diversity Grid
                VisualDiversityGrid(
                    atriumImage: atriumImage,
                    plazaImage: plazaImage,
                    terraceImage: terraceImage,
                    groveImage: groveImage,
                    appear: appearAnimation
                )
                .padding(.horizontal, 16)
                .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                
                // App Features Section
                AppFeaturesSection(appear: appearAnimation)
                    .padding(.horizontal, 16)
                    .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                
                // Footer
                AboutFooter()
                    .padding(.horizontal, 16)
                    .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                    .padding(.bottom, horizontalSizeClass == .compact ? 24 : 40)
            }
        }
        .navigationTitle("about_popos.title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            appearAnimation = true
            loadImages()
        }
    }
    
    private func loadImages() {
        loadImage(for: heroLocation) { heroImage = $0 }
        loadImage(for: atriumLocation) { atriumImage = $0 }
        loadImage(for: plazaLocation) { plazaImage = $0 }
        loadImage(for: terraceLocation) { terraceImage = $0 }
        loadImage(for: groveLocation) { groveImage = $0 }
    }
    
    private func loadImage(for location: POPOSLocation, completion: @escaping (UIImage?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let components = location.imageName.split(separator: "/")
            let filename = String(components.last!)
            var imagePath: String?
            
            // Try different path combinations to find the image
            // Method 1: With full directory structure
            if components.count >= 2 {
                let directory = components.dropLast().joined(separator: "/")
                if let path = Bundle.main.path(forResource: filename, ofType: "jpg", inDirectory: directory) {
                    imagePath = path
                } else if let path = Bundle.main.path(forResource: filename, ofType: "jpeg", inDirectory: directory) {
                    imagePath = path
                }
            }
            
            // Method 2: Try with assets/ prefix
            if imagePath == nil {
                if let path = Bundle.main.path(forResource: "assets/\(location.imageName)", ofType: "jpg") {
                    imagePath = path
                } else if let path = Bundle.main.path(forResource: "assets/\(location.imageName)", ofType: "jpeg") {
                    imagePath = path
                }
            }
            
            // Method 3: Just the filename
            if imagePath == nil {
                if let path = Bundle.main.path(forResource: filename, ofType: "jpg") {
                    imagePath = path
                } else if let path = Bundle.main.path(forResource: filename, ofType: "jpeg") {
                    imagePath = path
                }
            }
            
            // Method 4: Try with full path as resource name
            if imagePath == nil {
                if let path = Bundle.main.path(forResource: location.imageName, ofType: "jpg") {
                    imagePath = path
                } else if let path = Bundle.main.path(forResource: location.imageName, ofType: "jpeg") {
                    imagePath = path
                }
            }
            
            if let path = imagePath, let image = UIImage(contentsOfFile: path) {
                DispatchQueue.main.async {
                    completion(image)
                }
            } else {
                DispatchQueue.main.async {
                    completion(nil)
                }
            }
        }
    }
}

// MARK: - About POPOS Components

// Hero Image Section
struct HeroImageSection: View {
    let image: UIImage?
    let location: POPOSLocation
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var heroHeight: CGFloat {
        horizontalSizeClass == .compact ? 280 : 400
    }
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 32 : 42
    }
    
    private var volumeFontSize: CGFloat {
        horizontalSizeClass == .compact ? 10 : 12
    }
    
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Background Image
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(height: heroHeight)
                    .clipped()
                    .overlay {
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.8)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.3))
                    .frame(height: heroHeight)
            }
            
            // Overlay Content
            VStack(alignment: .leading, spacing: 6) {
                Text("about_popos.hero.volume".localized)
                    .font(.system(size: volumeFontSize, weight: .black))
                    .foregroundColor(Color(red: 0.075, green: 0.925, blue: 0.427)) // Primary green
                    .tracking(2)
                
                Text("about_popos.hero.title".localized)
                    .font(.system(size: titleFontSize, weight: .black))
                    .foregroundColor(.white)
                    .lineSpacing(horizontalSizeClass == .compact ? -6 : -8)
                    .tracking(-0.5)
                
                Rectangle()
                    .fill(Color(red: 0.075, green: 0.925, blue: 0.427))
                    .frame(width: horizontalSizeClass == .compact ? 40 : 48, height: 4)
                    .cornerRadius(2)
            }
            .padding(horizontalSizeClass == .compact ? 16 : 24)
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 20)
            .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.1), value: appear)
        }
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
    }
}

// Mission Section
struct MissionSection: View {
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 28 : 36
    }
    
    private var quoteFontSize: CGFloat {
        horizontalSizeClass == .compact ? 16 : 18
    }
    
    private var descriptionFontSize: CGFloat {
        horizontalSizeClass == .compact ? 14 : 16
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 12 : 16) {
            // Our Philosophy Label
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(red: 0.075, green: 0.925, blue: 0.427))
                    .frame(width: 8, height: 8)
                Text("about_popos.mission.philosophy".localized)
                    .font(.system(size: horizontalSizeClass == .compact ? 10 : 12, weight: .bold))
                    .foregroundColor(.secondary)
                    .tracking(2)
            }
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 10)
            .animation(.easeOut(duration: 0.5).delay(0.2), value: appear)
            
            // The POPOS Mission Title
            Text("about_popos.mission.title".localized)
                .font(.system(size: titleFontSize, weight: .black))
                        .foregroundColor(.primary)
                .tracking(-1)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.3), value: appear)
            
            // Quote
            Text("about_popos.mission.quote".localized)
                .font(.system(size: quoteFontSize, weight: .medium))
                .foregroundColor(.primary.opacity(0.8))
                .italic()
                .padding(.leading, 16)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(Color(red: 0.075, green: 0.925, blue: 0.427).opacity(0.3))
                        .frame(width: 4)
                }
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.4), value: appear)
            
            // Description
            Text("about_popos.mission.description".localized)
                .font(.system(size: descriptionFontSize))
                        .foregroundColor(.secondary)
                        .lineSpacing(4)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.5), value: appear)
        }
    }
}

// Visual Diversity Grid
struct VisualDiversityGrid: View {
    let atriumImage: UIImage?
    let plazaImage: UIImage?
    let terraceImage: UIImage?
    let groveImage: UIImage?
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var atriumHeight: CGFloat {
        horizontalSizeClass == .compact ? 200 : 280
    }
    
    private var plazaHeight: CGFloat {
        horizontalSizeClass == .compact ? 110 : 160
    }
    
    private var terraceHeight: CGFloat {
        horizontalSizeClass == .compact ? 140 : 192
    }
    
    private var groveHeight: CGFloat {
        horizontalSizeClass == .compact ? 160 : 224
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 16 : 24) {
            Text("about_popos.visual_diversity.title".localized)
                .font(.system(size: horizontalSizeClass == .compact ? 10 : 12, weight: .black))
                .foregroundColor(.primary)
                .tracking(2)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.6), value: appear)
            
            // Masonry Grid
            VStack(spacing: horizontalSizeClass == .compact ? 8 : 12) {
                HStack(spacing: horizontalSizeClass == .compact ? 8 : 12) {
                    // Atriums - Tall
                    ImageCard(
                        image: atriumImage,
                        title: "about_popos.visual_diversity.atriums".localized,
                        height: atriumHeight,
                        delay: 0.7,
                        appear: appear
                    )
                    
                    VStack(spacing: horizontalSizeClass == .compact ? 8 : 12) {
                        // Plazas
                        ImageCard(
                            image: plazaImage,
                            title: "about_popos.visual_diversity.plazas".localized,
                            height: plazaHeight,
                            delay: 0.75,
                            appear: appear
                        )
                        
                        // Terraces
                        ImageCard(
                            image: terraceImage,
                            title: "about_popos.visual_diversity.terraces".localized,
                            height: terraceHeight,
                            delay: 0.8,
                            appear: appear
                        )
                    }
                }
                
                // Urban Groves - Wide
                WideImageCard(
                    image: groveImage,
                    title: "about_popos.visual_diversity.urban_groves".localized,
                    subtitle: "about_popos.visual_diversity.urban_groves_subtitle".localized,
                    height: groveHeight,
                    delay: 0.85,
                    appear: appear
                )
            }
        }
    }
}

// Image Card Component
struct ImageCard: View {
    let image: UIImage?
    let title: String
    let height: CGFloat
    let delay: Double
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 12 : 14
    }
    
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(height: height)
                    .clipped()
                    .overlay {
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.6)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.3))
                    .frame(height: height)
            }
            
            Text(title)
                .font(.system(size: titleFontSize, weight: .bold))
                .foregroundColor(.white)
                .padding(horizontalSizeClass == .compact ? 12 : 16)
        }
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
        .opacity(appear ? 1 : 0)
        .scaleEffect(appear ? 1 : 0.9)
        .animation(.spring(response: 0.5, dampingFraction: 0.75).delay(delay), value: appear)
    }
}

// Wide Image Card Component
struct WideImageCard: View {
    let image: UIImage?
    let title: String
    let subtitle: String
    let height: CGFloat
    let delay: Double
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    @Environment(\.dismiss) var dismiss
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 18 : 20
    }
    
    private var subtitleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 10 : 12
    }
    
    var body: some View {
        Button(action: {
            // Navigate to home tab
            NotificationCenter.default.post(name: NSNotification.Name("SwitchToHomeTab"), object: nil)
            dismiss()
        }) {
            ZStack(alignment: .bottomLeading) {
                if let image = image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(height: height)
                        .clipped()
                        .overlay {
                            LinearGradient(
                                colors: [.clear, .black.opacity(0.6)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        }
                } else {
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(height: height)
                }
                
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.system(size: titleFontSize, weight: .black))
                            .foregroundColor(.white)
                        Text(subtitle)
                            .font(.system(size: subtitleFontSize))
                            .foregroundColor(.white.opacity(0.7))
                    }
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.system(size: horizontalSizeClass == .compact ? 20 : 24, weight: .bold))
                        .foregroundColor(Color(red: 0.075, green: 0.925, blue: 0.427))
                }
                .padding(horizontalSizeClass == .compact ? 16 : 24)
            }
        }
        .buttonStyle(.plain)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
        .opacity(appear ? 1 : 0)
        .scaleEffect(appear ? 1 : 0.9)
        .animation(.spring(response: 0.5, dampingFraction: 0.75).delay(delay), value: appear)
    }
}

// App Features Section
struct AppFeaturesSection: View {
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    var body: some View {
        VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 12 : 16) {
            Text("about_popos.features.title".localized)
                .font(.system(size: horizontalSizeClass == .compact ? 16 : 18, weight: .black))
                .foregroundColor(.primary)
                .tracking(-0.5)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.9), value: appear)
            
            VStack(spacing: horizontalSizeClass == .compact ? 12 : 16) {
                // Smart Discovery Card
                FeatureCard(
                    icon: "location.fill",
                    title: "about_popos.features.smart_discovery.title".localized,
                    description: "about_popos.features.smart_discovery.description".localized,
                    isPrimary: true,
                    delay: 1.0,
                    appear: appear
                )
                
                // Favorites Card
                FeatureCard(
                    icon: "heart.fill",
                    title: "about_popos.features.favorites.title".localized,
                    description: "about_popos.features.favorites.description".localized,
                    isPrimary: false,
                    delay: 1.1,
                    appear: appear
                )
                
                // Detailed Information Card
                FeatureCard(
                    icon: "info.circle.fill",
                    title: "about_popos.features.detailed_info.title".localized,
                    description: "about_popos.features.detailed_info.description".localized,
                    isPrimary: false,
                    delay: 1.2,
                    appear: appear
                )
            }
        }
    }
}

// Feature Card Component
struct FeatureCard: View {
    let icon: String
    let title: String
    let description: String
    let isPrimary: Bool
    var badge: String? = nil
    let delay: Double
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var iconSize: CGFloat {
        horizontalSizeClass == .compact ? 28 : 32
    }
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 20 : 24
    }
    
    private var descriptionFontSize: CGFloat {
        horizontalSizeClass == .compact ? 13 : 14
    }
    
    private var backgroundIconSize: CGFloat {
        horizontalSizeClass == .compact ? 100 : 120
    }
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 10 : 12) {
                HStack {
                    Image(systemName: icon)
                        .font(.system(size: iconSize))
                        .foregroundColor(isPrimary ? .white : Color(red: 0.075, green: 0.925, blue: 0.427))
                    
                    if let badge = badge {
                        Spacer()
                        Text(badge)
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(Color(red: 0.075, green: 0.925, blue: 0.427))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color(red: 0.075, green: 0.925, blue: 0.427).opacity(0.2))
                            .cornerRadius(4)
                    }
                }
                
                Text(title)
                    .font(.system(size: titleFontSize, weight: .black))
                    .foregroundColor(isPrimary ? .white : .primary)
                
                Text(description)
                    .font(.system(size: descriptionFontSize))
                    .foregroundColor(isPrimary ? .white.opacity(0.9) : .secondary)
                    .lineSpacing(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(horizontalSizeClass == .compact ? 18 : 24)
            .background {
                if isPrimary {
                    ZStack {
                        Color(red: 0.075, green: 0.925, blue: 0.427)
                        Image(systemName: "location.fill")
                            .font(.system(size: backgroundIconSize))
                            .foregroundColor(.white.opacity(0.1))
                            .offset(x: 30, y: 30)
                    }
                } else {
                    Color(.systemBackground)
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                        }
                }
            }
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
        }
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 20)
        .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(delay), value: appear)
    }
}

// About Footer
struct AboutFooter: View {
    @State private var selectedURL: URL?
    
    var body: some View {
        VStack(spacing: 16) {
            Text("about_popos.footer.app_name".localized)
                .font(.system(size: 12, weight: .black))
                .foregroundColor(.primary)
                .tracking(3)
            
            Text("about_popos.footer.description".localized)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .padding(.horizontal, 20)
            
            HStack(spacing: 24) {
                Button(action: {
                    if let url = URL(string: "https://sfpopos.app") {
                        openURL(url, selectedURL: $selectedURL)
                    }
                }) {
                    Image(systemName: "globe")
                        .font(.system(size: 16))
                        .foregroundColor(.secondary.opacity(0.4))
                }
                
                Image(systemName: "heart.fill")
                    .font(.system(size: 16))
                    .foregroundColor(.secondary.opacity(0.4))
                
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 16))
                    .foregroundColor(.secondary.opacity(0.4))
            }
        }
        .padding(.vertical, 32)
        .inAppSafariSheet(url: $selectedURL)
    }
}

// Speech Bubble Component
struct SpeechBubbleView<Content: View>: View {
    let text: String
    let isLarge: Bool
    let delay: Double
    @ViewBuilder let content: Content
    @State private var appear = false
    
    var body: some View {
                    VStack(alignment: .leading, spacing: 12) {
            Text(text)
                .font(isLarge ? .title : .headline)
                .fontWeight(.bold)
            
            content
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 4)
        }
        .overlay(alignment: .bottomLeading) {
            // Speech bubble tail
            Triangle()
                .fill(Color(.systemBackground))
                .frame(width: 20, height: 15)
                .offset(x: 30, y: 10)
                .shadow(color: .black.opacity(0.1), radius: 5, x: 0, y: 2)
        }
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 30)
        .scaleEffect(appear ? 1 : 0.9)
        .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(delay), value: appear)
        .onAppear {
            appear = true
        }
    }
}

// Triangle shape for speech bubble tail
struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

// Animated Rounded Box Component
struct AnimatedRoundedBox<Content: View>: View {
    let delay: Double
    @ViewBuilder let content: Content
    @State private var appear = false
    
    var body: some View {
        content
            .background {
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(.systemBackground))
                    .shadow(color: .black.opacity(0.08), radius: 12, x: 0, y: 4)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 20)
                    .stroke(
                        LinearGradient(
                            colors: [.blue.opacity(0.3), .purple.opacity(0.2)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 20)
            .scaleEffect(appear ? 1 : 0.95)
            .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(delay), value: appear)
            .onAppear {
                appear = true
            }
    }
}

// Feature Speech Bubble Component
struct FeatureSpeechBubble: View {
    let icon: String
    let text: String
    let delay: Double
    @State private var appear = false
    
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(
                    LinearGradient(
                        colors: [.blue, .purple],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 28)
            
            Text(text)
                .font(.body)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.secondarySystemBackground))
                .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
        }
        .opacity(appear ? 1 : 0)
        .offset(x: appear ? 0 : -20)
        .animation(.spring(response: 0.5, dampingFraction: 0.75).delay(delay), value: appear)
        .onAppear {
            appear = true
        }
    }
}

// Feature Row Component
struct FeatureRow: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundColor(.blue)
                .frame(width: 24)
            
            Text(text)
                .font(.body)
                .foregroundColor(.primary)
        }
    }
}

// Quick Fact Row Component
struct QuickFactRow: View {
    let icon: String
    let title: String
    let subtitle: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.blue)
                .frame(width: 32)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding(.vertical, 8)
    }
}

struct ShareFeedbackView: View {
    var body: some View {
        List {
            Section {
                Text("Share Your Feedback")
                    .font(.headline)
                    .padding(.vertical, 8)
            }
        }
        .navigationTitle("nav.share_feedback".localized)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct RoadmapView: View {
    var body: some View {
        List {
            Section {
                Text("Roadmap")
                    .font(.headline)
                    .padding(.vertical, 8)
            }
        }
        .navigationTitle("nav.roadmap".localized)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct HelpSupportView: View {
    var body: some View {
        List {
            Section {
                Text("Help and Support")
                    .font(.headline)
                    .padding(.vertical, 8)
            }
        }
        .navigationTitle("nav.help_support".localized)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Notification OnBoarding Component
struct NotificationOnBoardingConfig {
    var title: String
    var content: String
    /// Notification Properties
    var notificationTitle: String
    var notificationContent: String
    /// Other Properties
    var primaryButtonTitle: String
    var secondaryButtonTitle: String
}

struct NotificationOnBoarding<NotificationLogo: View>: View {
    var config: NotificationOnBoardingConfig
    @ViewBuilder var notificationLogo: NotificationLogo
    var onPermissionChange: (_ isApproved: Bool) -> ()
    var onPrimaryButtonTap: () -> ()
    var onSecondaryButtonTap: () -> ()
    /// View Properties
    @State private var animateNotification: Bool = false
    @State private var loopContinues: Bool = true
    @State private var askPermission: Bool = false
    @State private var showArrow: Bool = false
    @State private var authorization: UNAuthorizationStatus = .notDetermined
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL
    var body: some View {
        ZStack {
            ZStack {
                Rectangle()
                    .fill(backgroundColor)
                    .ignoresSafeArea()
                    .blurOpacity(askPermission)
                
                /// Allow Button Pointing Arrow
                Image(systemName: "arrow.up")
                    .font(.system(size: 80, weight: .bold))
                    .foregroundStyle(foregroundColor)
                    /// Using Offset to adjust the arrow to point the allow button
                    /// iOS 26 have slightly different offset, since it's having larger button padding!
                    .offset(x: isiOS26 ? 75 : 70, y: 155)
                    .blurOpacity(showArrow)
            }
            .allowsHitTesting(false)
            
            /// Animated Mobile Like Notification UI
            VStack(spacing: 0) {
                iPhonePreview()
                    .padding(.top, 15)
                
                VStack(spacing: 20) {
                    Text(config.title)
                        .font(.largeTitle.bold())
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    
                    Text(config.content)
                        .font(.callout)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                    
                    Spacer(minLength: 0)
                    
                    /// Primary & Secondary Button's
                    Button {
                        if authorization == .authorized {
                            onPrimaryButtonTap()
                        } else if authorization == .denied {
                            /// Visit Settings
                            if let settingsURL = URL(string: UIApplication.openNotificationSettingsURLString) {
                                openURL(settingsURL)
                            }
                        } else {
                            askNotificationPermission()
                        }
                    } label: {
                        Text(authorization == .authorized ? "button.all_set".localized : authorization == .denied ? "button.go_to_settings".localized : config.primaryButtonTitle)
                            .fontWeight(.medium)
                            .frame(maxWidth: .infinity)
                            .foregroundStyle(foregroundColor)
                            .frame(height: 55)
                            .background(backgroundColor, in: .rect(cornerRadius: 20))
                    }
                    .geometryGroup()
                    
                    if authorization == .notDetermined {
                        Button {
                            onSecondaryButtonTap()
                        } label: {
                            Text(config.secondaryButtonTitle)
                                .fontWeight(.semibold)
                                .foregroundStyle(backgroundColor)
                        }
                    }
                }
                .padding(.horizontal, 15)
                .padding(.bottom, 20)
            }
            .blurOpacity(!askPermission)
        }
        /// To Cut off the infinite loop!
        .onDisappear { loopContinues = false }
        .task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            let authorization = settings.authorizationStatus
            self.authorization = authorization
            
            if authorization == .authorized {
                onPermissionChange(true)
            }
            
            if authorization == .denied {
                onPermissionChange(false)
            }
        }
        .interactiveDismissDisabled()
    }
    
    @ViewBuilder
    private func iPhonePreview() -> some View {
        GeometryReader {
            let size = $0.size
            /// Scaling to fit the Preview for smaller devices
            /// You can increase the value 340 to more to have more scaling!
            let scale = min(size.height / 340, 1)
            let width: CGFloat = 320
            let cornerRadius: CGFloat = 30
            
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(backgroundColor.opacity(0.06))
                
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(.gray.opacity(0.5), lineWidth: 1.5)
                
                /// Mock Widgets & App's
                VStack(spacing: 15) {
                    HStack(spacing: 15) {
                        RoundedRectangle(cornerRadius: 20)
                        
                        RoundedRectangle(cornerRadius: 20)
                    }
                    .frame(height: 130)
                    
                    LazyVGrid(columns: Array(repeating: GridItem(spacing: 15), count: 4), spacing: 15) {
                        ForEach(1...12, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 10)
                                .frame(height: 55)
                        }
                    }
                }
                .padding(20)
                .padding(.top, 20)
                .foregroundStyle(backgroundColor.opacity(0.1))
                
                /// Status Bar
                HStack(spacing: 4) {
                    Text("9:41")
                        .fontWeight(.bold)
                    
                    Spacer()
                    
                    Image(systemName: "cellularbars")
                    
                    Image(systemName: "wifi")
                    
                    Image(systemName: "battery.50percent")
                }
                .font(.caption2)
                .padding(.horizontal, 20)
                .padding(.top, 15)
                
                /// Notification View
                NotificationView()
            }
            .frame(width: width)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            /// Gradient Mask
            .mask {
                LinearGradient(stops: [
                    .init(color: .white, location: 0),
                    .init(color: .clear, location: 0.9)
                ], startPoint: .top, endPoint: .bottom)
                /// For the visibility of the border!
                .padding(-1)
            }
            .scaleEffect(scale, anchor: .top)
        }
    }
    
    @ViewBuilder
    private func NotificationView() -> some View {
        HStack(alignment: .center, spacing: 8) {
            notificationLogo
            
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(config.notificationTitle)
                        .font(.callout)
                        .fontWeight(.medium)
                        .lineLimit(1)
                    
                    Spacer(minLength: 0)
                    
                    Text("Now")
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundStyle(.gray)
                }
                
                Text(config.notificationContent)
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundStyle(.gray)
                    .lineLimit(2)
            }
        }
        .padding(12)
        .background(.background)
        .clipShape(.rect(cornerRadius: 20))
        .shadow(color: .gray.opacity(0.5), radius: 1.5)
        .padding(.horizontal, 12)
        .padding(.top, 40)
        .offset(y: animateNotification ? 0 : -200)
        .clipped()
        .task {
            await loopAnimation()
        }
    }
    
    private func loopAnimation() async {
        try? await Task.sleep(for: .seconds(0.5))
        
        withAnimation(.smooth(duration: 1)) {
            animateNotification = true
        }
        
        try? await Task.sleep(for: .seconds(4))
        
        withAnimation(.smooth(duration: 1)) {
            animateNotification = false
        }
        
        guard loopContinues else { return }
        try? await Task.sleep(for: .seconds(1.3))
        await loopAnimation()
    }
    
    private func askNotificationPermission() {
        Task { @MainActor in
            withAnimation(.smooth(duration: 0.3, extraBounce: 0)) {
                askPermission = true
            }
            
            try? await Task.sleep(for: .seconds(0.3))
            
            withAnimation(.linear(duration: 0.3)) {
                showArrow = true
            }
            
            /// Asking Notification Permission!
            let status = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])) ?? false
            let authorization = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            onPermissionChange(status)
            
            /// Removing dark background and arrow view!
            withAnimation(.smooth(duration: 0.3, extraBounce: 0)) {
                askPermission = false
                showArrow = false
                self.authorization = authorization
            }
        }
    }
    
    var backgroundColor: Color {
        colorScheme == .dark ? .white : .black
    }
    
    var foregroundColor: Color {
        colorScheme != .dark ? .white : .black
    }
}

fileprivate extension View {
    @ViewBuilder
    func blurOpacity(_ status: Bool) -> some View {
        self
            .compositingGroup()
            .opacity(status ? 1 : 0)
            .blur(radius: status ? 0 : 10)
    }
    
    var isiOS26: Bool {
        if #available(iOS 26, *) {
            return true
        }
        
        return false
    }
}

// App Update View
struct AppUpdateView: View {
    var appInfo: VersionCheckManager.ReturnResult
    @Binding var forcedUpdate: Bool
    @Binding var safariURL: URL?
    /// View Properties
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(spacing: 15) {
            // App Icon
            if let appLogo = URL(string: appInfo.appLogo) {
                AsyncImage(url: appLogo) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Image(systemName: "app.badge")
                        .font(.system(size: 80))
                        .foregroundColor(.secondary)
                }
                .frame(width: 100, height: 100)
                .clipShape(.rect(cornerRadius: 20))
                .shadow(radius: 10)
            }
            
            VStack(spacing: 8) {
                Text("App Update Available")
                    .font(.title.bold())
                
                Text("There is an app update available from\nversion **\(appInfo.currentVersion)** to version **\(appInfo.availableVersion)**!")
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .padding(.horizontal, 20)
            .padding(.top, 15)
            .padding(.bottom, 5)
            
            VStack(spacing: 8) {
                if let appURL = URL(string: appInfo.appURL) {
                    Button {
                        openURL(appURL, selectedURL: $safariURL)
                        if !forcedUpdate {
                            dismiss()
                        }
                    } label: {
                        Text("Update App")
                            .fontWeight(.medium)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                }
                
                if !forcedUpdate {
                    Button {
                        dismiss()
                    } label: {
                        Text("No Thanks!")
                            .fontWeight(.medium)
                            .padding(.vertical, 5)
                            .contentShape(.rect)
                    }
                }
            }
        }
        .fontDesign(.rounded)
        .padding([.horizontal, .top], 20)
        .padding(.bottom, isiOS26 ? 30 : 10)
        .presentationDetents([.height(450)])
        .presentationCornerRadius(isiOS26 ? nil : 30)
        .interactiveDismissDisabled(forcedUpdate)
        .presentationBackground(.background)
        .ignoresSafeArea(.all, edges: isiOS26 ? .all : [])
    }
    
    var isiOS26: Bool {
        if #available(iOS 26, *) {
            return true
        }
        
        return false
    }
}

// Helper functions for tab bar control (shared across views)
func findTabBarController(in viewController: UIViewController?) -> UITabBarController? {
    if let tabBarController = viewController as? UITabBarController {
        return tabBarController
    }
    
    for child in viewController?.children ?? [] {
        if let tabBarController = findTabBarController(in: child) {
            return tabBarController
        }
    }
    
    if let presented = viewController?.presentedViewController {
        return findTabBarController(in: presented)
    }
    
    return nil
}

func hideTabBar() {
    guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
          let window = windowScene.windows.first else { return }
    
    func attemptHideTabBar(attempt: Int = 0) {
        if let tabBarController = findTabBarController(in: window.rootViewController) {
            DispatchQueue.main.async {
                if #available(iOS 26.0, *) {
                    tabBarController.setTabBarHidden(true, animated: true)
                } else {
                    tabBarController.tabBar.isHidden = true
                }
                tabBarController.tabBar.isUserInteractionEnabled = false
            }
        } else if attempt < 3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                attemptHideTabBar(attempt: attempt + 1)
            }
        }
    }
    
    attemptHideTabBar()
}

func showTabBar() {
    guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
          let window = windowScene.windows.first else { return }
    
    func attemptShowTabBar(attempt: Int = 0) {
        if let tabBarController = findTabBarController(in: window.rootViewController) {
            DispatchQueue.main.async {
                if #available(iOS 26.0, *) {
                    tabBarController.setTabBarHidden(false, animated: true)
                } else {
                    tabBarController.tabBar.isHidden = false
                }
                tabBarController.tabBar.isUserInteractionEnabled = true
            }
        } else if attempt < 3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                attemptShowTabBar(attempt: attempt + 1)
            }
        }
    }
    
    attemptShowTabBar()
}

#Preview {
    MainTabView()
}
