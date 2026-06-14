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

struct ContentView: View {
    @State private var searchText = ""
    @State private var selectedLocation: POPOSLocation?
    @State private var showFilterSheet = false
    @State private var sortOption: SortOption = .distance
    @State private var areaFilter: AreaFilter = .all
    @State private var selectedAmenityFilters: Set<AmenityListFilterOption> = []
    @State private var visitedFilter: VisitedFilter = .all
    @State private var showOpenNowOnly = false
    @State private var show24HoursOnly = false
    @State private var showSurpriseMeLoading = false
    @State private var showNoLocationsMessage = false
    @StateObject private var locationManager = LocationManager()
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    
    let mockLocations = LocationDataManager.shared.allLocations
    
    var filteredLocations: [POPOSLocation] {
        _ = overrideManager.lastUpdated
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
                !isPermanentlyClosed(location) && isOpen24Hours(location)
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
                    if filteredLocations.isEmpty && hasActiveFilters {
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
                    if filteredLocations.isEmpty && hasActiveFilters {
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
                    LocationDetailView(location: location)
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
            .onAppear {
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

struct LocationRowView: View {
    let location: POPOSLocation
    @ObservedObject var locationManager: LocationManager
    @State private var loadedImage: UIImage?
    @ObservedObject private var favoritesManager = FavoritesManager.shared
    @ObservedObject private var visitedManager = VisitedManager.shared
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    @State private var showReviewDetails = false
    
    // Check if this location is permanently closed
    private var isPermanentlyClosed: Bool {
        _ = overrideManager.lastUpdated
        return LocationOverrides.isPermanentlyClosed(location)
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
        .presentationFittedSizingIfAvailable()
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

/// Walks `presentedViewController` / nav visible / tab selected so `UIActivityViewController` and
/// `UIAlertController` present from the same VC tree as SwiftUI (e.g. `fullScreenCover`), not only `rootViewController`.
private func poposTopViewControllerForModalPresentation() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
    guard let windowScene = scene,
          let root = (windowScene.windows.first { $0.isKeyWindow } ?? windowScene.windows.first)?.rootViewController
    else { return nil }
    return poposCanonicalTopViewController(from: root)
}

private func poposCanonicalTopViewController(from vc: UIViewController) -> UIViewController {
    if let presented = vc.presentedViewController {
        return poposCanonicalTopViewController(from: presented)
    }
    if let nav = vc as? UINavigationController, let visible = nav.visibleViewController {
        return poposCanonicalTopViewController(from: visible)
    }
    if let tab = vc as? UITabBarController, let selected = tab.selectedViewController {
        return poposCanonicalTopViewController(from: selected)
    }
    return vc
}

// Location Detail View
struct LocationDetailView: View {
    @State private var currentLocation: POPOSLocation
    @State private var currentImageIndex = 0
    @State private var loadedImages: [UIImage] = []
    @State private var isHoursExpanded = false
    @State private var showReviewDetails = false
    @State private var showsNavBarTitle = false
    @ObservedObject private var favoritesManager = FavoritesManager.shared
    @ObservedObject private var visitedManager = VisitedManager.shared
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    @State private var showReportSheet = false
    @State private var showReportSuccessAlert = false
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
    
    private var effectiveHours: String {
        _ = overrideManager.lastUpdated
        return LocationOverrides.effectiveHours(for: location)
    }
    
    private var showsLocationImages: Bool {
        _ = overrideManager.lastUpdated
        return LocationOverrides.showsImages(for: location)
    }
    
    // Check if this location is permanently closed
    private var isPermanentlyClosed: Bool {
        _ = overrideManager.lastUpdated
        return LocationOverrides.isPermanentlyClosed(location)
    }
    
    // Get the banner message for permanently closed locations
    private var permanentlyClosedMessage: String {
        if let custom = LocationOverrides.customClosedMessage(for: location.name) {
            return custom
        }
        if location.name == "543 Howard" {
            return "detail.closed.543_howard".localized
        } else if location.name == "Crocker Galleria" {
            return "detail.closed.crocker_galleria".localized
        }
        return "status.permanently_closed".localized
    }
    
    init(location: POPOSLocation) {
        self._currentLocation = State(initialValue: location)
    }
    
    // Check if hours are 24/7
    private var is24Hours: Bool {
        let hoursLower = effectiveHours.lowercased()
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
            return localizeHours(effectiveHours)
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
        let hours = effectiveHours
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
                        if !showsLocationImages {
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
                        if !effectiveHours.isEmpty {
                            VStack(alignment: .leading, spacing: 0) {
                                if is24Hours {
                                    // Non-clickable 24/7 hours
                                    VStack(alignment: .leading, spacing: 12) {
                                        Text("detail.hours".localized)
                                            .font(.headline)
                                            .padding(.horizontal, 20)
                                        
                                        Text(localizeHours(effectiveHours))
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
                                                        
                                                        Text(dayHours[englishDay] ?? localizeHours(effectiveHours))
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
                    Button(action: { showReportSheet = true }) {
                        Image(systemName: "flag")
                            .foregroundStyle(.primary)
                    }
                    .tint(.primary)
                    .accessibilityLabel("report.button.accessibility".localized)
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
        .sheet(isPresented: $showReviewDetails) {
            if let rating = location.rating, let reviewCount = location.reviewCount {
                ReviewDetailsSheet(rating: rating, reviewCount: reviewCount)
            }
        }
        .sheet(isPresented: $showReportSheet) {
            LocationReportSheet(
                location: location,
                onDismiss: { showReportSheet = false },
                onSubmitted: {
                    showReportSheet = false
                    showReportSuccessAlert = true
                }
            )
        }
        .alert("report.success.title".localized, isPresented: $showReportSuccessAlert) {
            Button("button.ok".localized, role: .cancel) { }
        } message: {
            Text("report.success.message".localized)
        }
        .onAppear {
            loadAllImages()
        }
    }
    
    private func loadAllImages() {
        guard showsLocationImages else { return }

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

            guard let presenter = poposTopViewControllerForModalPresentation() else { return }
            if let popover = alert.popoverPresentationController {
                popover.sourceView = presenter.view
                let b = presenter.view.bounds
                popover.sourceRect = CGRect(x: b.midX, y: b.maxY - 8, width: 0, height: 0)
                popover.permittedArrowDirections = []
            }
            presenter.present(alert, animated: true)
        }
    }
    
    private func shareLocation() {
        // Create a clean, formatted share text
        var shareText = "\(location.localizedName)\n\n"
        
        // Address
        shareText += "📍 \(location.address)\n\n"
        
        // Hours (localized)
        if !effectiveHours.isEmpty {
            shareText += "🕐 \(localizeHours(effectiveHours))\n\n"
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

        guard let presenter = poposTopViewControllerForModalPresentation() else { return }
        if let popover = activityVC.popoverPresentationController {
            popover.sourceView = presenter.view
            let b = presenter.view.bounds
            popover.sourceRect = CGRect(x: b.midX, y: b.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        presenter.present(activityVC, animated: true)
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
    @State private var selectedURL: URL?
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

                    HStack(spacing: 8) {
                        Button {
                            openURL(LegalWebURLs.privacy, selectedURL: $selectedURL)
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
                            openURL(LegalWebURLs.terms, selectedURL: $selectedURL)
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
        .inAppSafariSheet(url: $selectedURL)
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
                    LocationDetailView(location: location)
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
    @ObservedObject private var authManager = AuthManager.shared
    @State private var showSessionInvalidationToast = false
    @State private var showWhatsNew = false
    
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

    private var homeTabContent: some View {
        ContentView()
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("OpenLocationFromWidget"))) { notification in
                if let location = notification.object as? POPOSLocation {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        NotificationCenter.default.post(name: NSNotification.Name("SetSelectedLocation"), object: location)
                    }
                }
            }
    }

    var body: some View {
        Group {
            if #available(iOS 18.0, *) {
                AnimatedTabView(selection: tabSelectionBinding) {
                    Tab(TabValue.home.title, systemImage: TabValue.home.symbolImage, value: .home) {
                        homeTabContent
                    }

                    Tab(TabValue.map.title, systemImage: TabValue.map.symbolImage, value: .map) {
                        MapView()
                    }

                    Tab(TabValue.favorites.title, systemImage: TabValue.favorites.symbolImage, value: .favorites) {
                        FavoritesView()
                    }

                    Tab(TabValue.settings.title, systemImage: TabValue.settings.symbolImage, value: .settings) {
                        SettingsView()
                    }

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
            } else {
                TabView(selection: tabSelectionBinding) {
                    homeTabContent
                        .tabItem {
                            Label(TabValue.home.title, systemImage: TabValue.home.symbolImage)
                        }
                        .tag(TabValue.home)

                    MapView()
                        .tabItem {
                            Label(TabValue.map.title, systemImage: TabValue.map.symbolImage)
                        }
                        .tag(TabValue.map)

                    FavoritesView()
                        .tabItem {
                            Label(TabValue.favorites.title, systemImage: TabValue.favorites.symbolImage)
                        }
                        .tag(TabValue.favorites)

                    SettingsView()
                        .tabItem {
                            Label(TabValue.settings.title, systemImage: TabValue.settings.symbolImage)
                        }
                        .tag(TabValue.settings)

                    SearchView(searchText: $searchText, isSearchFocused: $isSearchFocused)
                        .tabItem {
                            Label(TabValue.search.title, systemImage: TabValue.search.symbolImage)
                        }
                        .tag(TabValue.search)
                }
            }
        }
        .preferredColorScheme(themeManager.colorScheme)
        .id(languageRefreshID) // Force refresh when language changes
        .onAppear {
            themeManager.updateColorScheme()
            AuthManager.shared.validateSignedInAccount { _ in }
        }
        .onChange(of: authManager.sessionInvalidationMessage) { _, message in
            showSessionInvalidationToast = message != nil
        }
        .overlay(alignment: .bottom) {
            if showSessionInvalidationToast,
               let message = authManager.sessionInvalidationMessage {
                Text(message)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.85))
                    )
                    .padding(.bottom, 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                            withAnimation {
                                showSessionInvalidationToast = false
                                authManager.clearSessionInvalidationMessage()
                            }
                        }
                    }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showSessionInvalidationToast)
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
        .sheet(isPresented: $showWhatsNew, onDismiss: {
            WhatsNewPresentation.markShown()
        }) {
            WhatsNewSheet()
        }
        .inAppSafariSheet(url: $appUpdateSafariURL)
        .task {
            try? await Task.sleep(nanoseconds: 450_000_000)
            if WhatsNewPresentation.shouldShow {
                showWhatsNew = true
            }
        }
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
    let location: POPOSLocation
    var id: UUID { location.id }
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: location.latitude ?? 37.7749,
            longitude: location.longitude ?? -122.4194
        )
    }
}

// Pulse ring behind the selected map pin (Kavsoft-style carousel map tutorial)
private struct MapCarouselPulseRingView: View {
    var tint: Color
    var size: CGFloat
    @State private var animate: [Bool] = [false, false, false]
    @State private var showView: Bool = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            if showView {
                ZStack {
                    ring(index: 0)
                    ring(index: 1)
                    ring(index: 2)
                }
            }
        }
        .onChange(of: scenePhase, initial: true) { _, newValue in
            showView = newValue != .background
            if showView {
                startAnimation()
            } else {
                resetAnimation()
            }
        }
        .onAppear {
            showView = true
            startAnimation()
        }
        .onDisappear {
            showView = false
            resetAnimation()
        }
        .frame(width: size, height: size)
    }

    private func startAnimation() {
        for index in 0..<animate.count {
            let delay = Double(index) * 0.2
            withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: false).delay(delay)) {
                animate[index] = true
            }
        }
    }

    private func resetAnimation() {
        animate = [false, false, false]
    }

    @ViewBuilder
    private func ring(index: Int) -> some View {
        Circle()
            .fill(tint)
            .opacity(animate[index] ? 0 : 0.4)
            .scaleEffect(animate[index] ? 2 : 0)
    }
}

// Map View
struct MapView: View {
    @State private var cameraPosition: MapCameraPosition
    @State private var selectedLocationID: UUID?
    @State private var detailLocation: POPOSLocation?
    @State private var isMapCarouselVisible = true
    @State private var suppressInitialCameraFocus = false
    @StateObject private var locationManager = LocationManager()
    @State private var showFilterSheet = false
    @State private var neighborhoodFilter: AreaFilter = .all
    @State private var selectedAmenityFilters: Set<AmenityListFilterOption> = []
    @State private var hasArtFilter: Bool = false
    @State private var hasAccessibilityFilter: Bool = false
    @State private var isOpenNowFilter: Bool = false
    @Environment(\.colorScheme) private var colorScheme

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

    /// Locations that appear on the map and in the bottom carousel (must have coordinates).
    var mapLocations: [POPOSLocation] {
        filteredLocations.filter { $0.latitude != nil && $0.longitude != nil }
    }

    private var mapCarouselAnimation: Animation {
        .smooth(duration: 0.45, extraBounce: 0)
    }

    private func focusMapOn(_ location: POPOSLocation) {
        guard let lat = location.latitude, let lon = location.longitude else { return }
        let coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        withAnimation(mapCarouselAnimation) {
            cameraPosition = .camera(MapCamera(centerCoordinate: coordinate, distance: 3500))
        }
    }

    private func reconcileSelectionAfterMapLocationsChange() {
        guard !mapLocations.isEmpty else {
            selectedLocationID = nil
            return
        }
        if let id = selectedLocationID, mapLocations.contains(where: { $0.id == id }) {
            return
        }
        let wasNil = selectedLocationID == nil
        selectedLocationID = mapLocations.first?.id
        if wasNil {
            suppressInitialCameraFocus = true
        }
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
                Map(position: $cameraPosition) {
                    ForEach(mapLocations) { location in
                        Annotation(location.localizedName, coordinate: coordinate(for: location)) {
                            mapPin(for: location)
                        }
                    }
                }
                .mapStyle(.standard)
                .mapControls {
                    MapCompass()
                    MapUserLocationButton()
                }
                .ignoresSafeArea(edges: .bottom)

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

                if mapLocations.isEmpty {
                    VStack {
                        Text("home.no_locations".localized)
                            .padding()
                            .background(Color(.systemBackground))
                            .cornerRadius(8)
                    }
                }
            }
            .navigationBarHidden(true)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !mapLocations.isEmpty && isMapCarouselVisible {
                    GeometryReader { geo in
                        mapBottomCarousel(size: geo.size)
                    }
                    .frame(height: 200)
                }
            }
            .fullScreenCover(item: $detailLocation) { location in
                NavigationStack {
                    LocationDetailView(location: location)
                        .toolbar {
                            ToolbarItem(placement: .topBarLeading) {
                                Button {
                                    detailLocation = nil
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                }
            }
            .onChange(of: mapLocations.map(\.id)) { _, _ in
                reconcileSelectionAfterMapLocationsChange()
            }
            .onChange(of: selectedLocationID) { _, newId in
                guard let id = newId,
                      let location = mapLocations.first(where: { $0.id == id }) else { return }
                if suppressInitialCameraFocus {
                    suppressInitialCameraFocus = false
                    return
                }
                focusMapOn(location)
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
                NotificationManager.shared.sendMapWelcomeNotificationIfNeeded()

                locationManager.requestLocationPermission()
                locationManager.requestLocation()

                if selectedLocationID == nil, mapLocations.first != nil {
                    suppressInitialCameraFocus = true
                    selectedLocationID = mapLocations.first?.id
                }
            }
        }
    }

    private func coordinate(for location: POPOSLocation) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: location.latitude ?? 37.7749,
            longitude: location.longitude ?? -122.4194
        )
    }

    @ViewBuilder
    private func mapPin(for location: POPOSLocation) -> some View {
        let isSelected = location.id == selectedLocationID
        Button {
            withAnimation(mapCarouselAnimation) {
                isMapCarouselVisible = true
                selectedLocationID = location.id
            }
        } label: {
            Image(systemName: "mappin.circle.fill")
                .font(.system(size: isSelected ? 40 : 28))
                .foregroundColor(.red)
                .background(
                    Circle()
                        .fill(Color.white)
                        .frame(width: isSelected ? 34 : 26, height: isSelected ? 34 : 26)
                )
                .shadow(radius: 3)
                .animation(mapCarouselAnimation, value: isSelected)
        }
        .buttonStyle(.plain)
        .background {
            if isSelected {
                MapCarouselPulseRingView(tint: colorScheme == .dark ? .white : .gray, size: 76)
            }
        }
    }

    @ViewBuilder
    private func mapBottomCarousel(size: CGSize) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(mapLocations) { location in
                    mapCarouselCard(for: location, pageSize: size)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $selectedLocationID, anchor: .center)
    }

    @ViewBuilder
    private func mapCarouselCard(for location: POPOSLocation, pageSize: CGSize) -> some View {
        let horizontalGutter: CGFloat = 22
        let cardWidth = max(0, pageSize.width - horizontalGutter * 2)

        HStack {
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    mapCarouselThumbnail(for: location)
                        .frame(width: 76, height: 76)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color.secondary.opacity(0.22), lineWidth: 1)
                        }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(location.localizedName)
                            .font(.title3)
                            .fontWeight(.semibold)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(location.address)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)

                        if let type = location.type, !type.isEmpty {
                            Text(type)
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.trailing, 32)

                Spacer(minLength: 0)

                Button {
                    detailLocation = location
                } label: {
                    Text("button.view_details".localized)
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .buttonBorderShape(.capsule)
            }
            .padding(14)
            .frame(width: cardWidth, height: pageSize.height - 16, alignment: .topLeading)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color(.systemBackground).opacity(colorScheme == .dark ? 0.92 : 0.96))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
            }
            .overlay(alignment: .topTrailing) {
                Button {
                    withAnimation(mapCarouselAnimation) {
                        isMapCarouselVisible = false
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("map.carousel.dismiss".localized))
                .padding(6)
            }
            Spacer(minLength: 0)
        }
        .frame(width: pageSize.width, height: pageSize.height)
    }

    /// First on-disk image path for carousel thumbnails (same resolution rules as `LocationDetailView`).
    private func mapCarouselThumbnailPath(for location: POPOSLocation) -> String? {
        guard location.hasBundledImage else { return nil }
        for pathKey in location.getAllImagePaths() {
            if let path = Self.resolvedBundledPOPOSImageFilePath(imageName: pathKey) {
                return path
            }
        }
        return Self.resolvedBundledPOPOSImageFilePath(imageName: location.imageName)
    }

    private static func resolvedBundledPOPOSImageFilePath(imageName: String) -> String? {
        let components = imageName.split(separator: "/")
        let filename = String(components.last!)

        if components.count >= 2 {
            let directory = components.dropLast().joined(separator: "/")
            if let path = Bundle.main.path(forResource: filename, ofType: "jpg", inDirectory: directory) {
                return path
            }
            if let path = Bundle.main.path(forResource: filename, ofType: "jpeg", inDirectory: directory) {
                return path
            }
        }

        if let path = Bundle.main.path(forResource: "assets/\(imageName)", ofType: "jpg") {
            return path
        }
        if let path = Bundle.main.path(forResource: "assets/\(imageName)", ofType: "jpeg") {
            return path
        }

        if let path = Bundle.main.path(forResource: filename, ofType: "jpg") {
            return path
        }
        if let path = Bundle.main.path(forResource: filename, ofType: "jpeg") {
            return path
        }

        if let path = Bundle.main.path(forResource: imageName, ofType: "jpg") {
            return path
        }
        if let path = Bundle.main.path(forResource: imageName, ofType: "jpeg") {
            return path
        }

        return nil
    }

    @ViewBuilder
    private func mapCarouselThumbnail(for location: POPOSLocation) -> some View {
        Group {
            if let path = mapCarouselThumbnailPath(for: location),
               let uiImage = UIImage(contentsOfFile: path) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                LocationImagePlaceholderView(iconSize: 26, showSubtitle: false)
            }
        }
        .clipped()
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
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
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

/// Favorites tab list filter: All (saved + visited), Favorites (hearted), Visited (marked visited).
private enum FavoritesListFilter: CaseIterable, Hashable {
    case all
    case favoritesOnly
    case visitedOnly

    var localizedTitle: String {
        switch self {
        case .all: return "favorites.filter.all".localized
        case .favoritesOnly: return "favorites.filter.favorites".localized
        case .visitedOnly: return "favorites.filter.visited".localized
        }
    }

    /// Labels in the toolbar filter menu.
    var menuLabel: String {
        switch self {
        case .all: return "favorites.segment.all".localized
        case .favoritesOnly: return "favorites.segment.favorites".localized
        case .visitedOnly: return "favorites.segment.visited".localized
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

    private var hasFavoritesOrVisits: Bool {
        !favoriteLocations.isEmpty || !visitedManager.getVisitedLocations().isEmpty
    }

    private var allTabLocations: [POPOSLocation] {
        var byID: [UUID: POPOSLocation] = [:]
        for location in favoriteLocations {
            byID[location.id] = location
        }
        for location in visitedManager.getVisitedLocations() {
            byID[location.id] = location
        }
        return byID.values.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    var displayedFavoriteLocations: [POPOSLocation] {
        switch favoritesListFilter {
        case .all:
            return allTabLocations
        case .favoritesOnly:
            return favoriteLocations
        case .visitedOnly:
            return visitedManager.getVisitedLocations()
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if !hasFavoritesOrVisits {
                    favoritesEmptyNoItemsView
                } else if displayedFavoriteLocations.isEmpty {
                    favoritesEmptyFilterView
                } else if isIPad {
                    favoritesGridView(locations: displayedFavoriteLocations)
                } else {
                    favoritesListView(locations: displayedFavoriteLocations)
                }
            }
            .navigationTitle("favorites.title".localized)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if hasFavoritesOrVisits {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Menu {
                            Picker("favorites.title".localized, selection: $favoritesListFilter) {
                                ForEach(FavoritesListFilter.allCases, id: \.self) { filter in
                                    Text(filter.menuLabel).tag(filter)
                                }
                            }
                        } label: {
                            Image(systemName: "slider.horizontal.3")
                                .foregroundColor(favoritesListFilter == .all ? .primary : .blue)
                        }
                        .accessibilityLabel(Text("favorites.filter.accessibility".localized))
                    }
                }
            }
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
                    settingsExternalLinkButton(
                        title: "settings.contact_us".localized,
                        systemImage: "questionmark.circle.fill"
                    ) {
                        if let url = URL(string: "https://sfpopos.app/contact") {
                            openURL(url, selectedURL: $selectedURL)
                        }
                    }

                    settingsExternalLinkButton(
                        title: "settings.rate_us".localized,
                        systemImage: "star.fill"
                    ) {
                        rateApp()
                    }
                } header: {
                    Text("settings.links".localized)
                        .textCase(nil)
                }

                Section {
                    settingsExternalLinkButton(
                        title: "button.privacy_policy".localized,
                        systemImage: "doc.text"
                    ) {
                        openURL(LegalWebURLs.privacy, selectedURL: $selectedURL)
                    }
                    settingsExternalLinkButton(
                        title: "settings.terms_of_use".localized,
                        systemImage: "doc.plaintext"
                    ) {
                        openURL(LegalWebURLs.terms, selectedURL: $selectedURL)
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
                
                // Admin Section
                if authManager.isAdmin {
                    Section {
                        NavigationLink(destination: LocationReportListView()) {
                            Label("settings.admin.reports".localized, systemImage: "flag.fill")
                        }
                        NavigationLink(destination: FeedbackListView()) {
                            Label("settings.admin.feedback".localized, systemImage: "exclamationmark.bubble.fill")
                        }
                        NavigationLink(destination: AdminDebugView()) {
                            Label("settings.admin.debug".localized, systemImage: "ladybug.fill")
                        }
                    } header: {
                        Text("settings.admin.title".localized)
                            .textCase(nil)
                    } footer: {
                        Text("settings.admin.footer".localized)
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
            .navigationBarTitleDisplayMode(.large)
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

    /// Settings row for URLs opened outside the app (matches Android OpenInNew affordance).
    private func settingsExternalLinkButton(
        title: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                Label(title, systemImage: systemImage)
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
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
            // v1.8.1
            Section {
                ChangelogVersionView(
                    version: "v1.8.1",
                    date: "June 14, 2026",
                    newFeatures: [
                        "Report an issue with a place"
                    ],
                    uiImprovements: [
                        "Account has its own page",
                        "Updated delete account flow",
                        "Favorites: All, Favorites, and Visited"
                    ],
                    technicalImprovements: [
                        "iOS 17+ support"
                    ]
                )
            } header: {
                Text("v1.8.1")
            }

            // v1.8.0
            Section {
                ChangelogVersionView(
                    version: "v1.8.0",
                    date: "May 7, 2026",
                    newFeatures: [
                        "Added 28 new POPOS locations",
                        "Tab Bar Haptics setting"
                    ],
                    uiImprovements: [
                        "Updated Account page and delete account flow",
                        "Favorites filter: All, Favorites, and Visited",
                        "Home tab re-tap scrolls to the top",
                        "Login and Sign Up polish in Dark mode",
                        "Location detail title appears in the nav bar on scroll"
                    ],
                    bugFixes: [
                        "Apple Watch: new locations and Settings improvements",
                        "Minor bug fixes and improvements"
                    ]
                )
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
