//
//  SF_POPOSApp.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//

import SwiftUI
import UserNotifications

@main
struct SF_POPOSApp: App {
    // This gives us access to our app delegate in SwiftUI for remote push notifications
    @UIApplicationDelegateAdaptor private var appDelegate: CustomAppDelegate
    
    /// `ObservedObject` so the root view updates when `OnboardingManager.shared` changes (singleton is not owned here).
    @ObservedObject private var onboardingManager = OnboardingManager.shared
    @StateObject private var urlHandler = WidgetURLHandler.shared
    @Environment(\.scenePhase) private var scenePhase
    
    init() {
        // Ensure notification delegate is set up early
        _ = NotificationManager.shared
        UserDefaults.standard.removeObject(forKey: "accentColorPreference")
        // Alert actions stay neutral even though the rest of the app uses blue.
        UIView.appearance(whenContainedInInstancesOf: [UIAlertController.self]).tintColor = .label
        UISwitch.appearance().onTintColor = .label
        UISwitch.appearance().thumbTintColor = .systemBackground
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ui-testing") {
            OnboardingManager.shared.completeOnboarding()
        }
        #endif
    }
    
    var body: some Scene {
        WindowGroup {
            AppTintRoot {
                if onboardingManager.hasCompletedOnboarding {
                    MainTabView()
                        .environmentObject(urlHandler)
                        .onOpenURL { url in
                            urlHandler.handleURL(url)
                        }
                } else {
                    OnboardingFlowView()
                }
            }
            .modifier(SoftHeaderScrollEdgeModifier())
            .onChange(of: scenePhase, initial: true) { _, phase in
                if phase == .active {
                    SeasonalAppIconManager.syncWithCurrentSeason()
                } else if phase == .background {
                    OfflinePhotoPackManager.shared.applicationDidEnterBackground()
                }
            }
        }
    }
}

// Keep the monochrome accent readable in both appearances.
private struct AppTintRoot<Content: View>: View {
    @ViewBuilder let content: () -> Content
    
    var body: some View {
        content()
            .tint(Color("AccentColor"))
            .accentColor(Color("AccentColor"))
    }
}

// MARK: - Widget URL Handler
class WidgetURLHandler: ObservableObject {
    static let shared = WidgetURLHandler()
    
    @Published var locationIDToOpen: UUID?
    @Published var shouldOpenFavorites = false
    @Published var shouldOpenMap = false
    /// Location sent from the Apple Watch, awaiting the user's confirmation to open.
    @Published var pendingWatchLocation: POPOSLocation?
    
    static let watchHandoffCategory = "watch-location-handoff"
    static let watchHandoffNameKey = "watchHandoffLocationName"
    private static let handledWatchHandoffIDsKey = "handledWatchHandoffIDs"
    /// `[name: String, receivedAt: Date]` for a handoff the user hasn't answered yet.
    private static let pendingWatchHandoffKey = "pendingWatchHandoff"
    /// A handoff left unanswered longer than this is dropped instead of prompting on a later launch.
    private static let watchHandoffLifetime: TimeInterval = 60 * 60
    
    private init() {
        // Restore a recent unanswered handoff (the app may have been woken in the background, then terminated).
        // The legacy key is cleared and no longer read: a stale value there re-prompted on every launch.
        UserDefaults.standard.removeObject(forKey: Self.watchHandoffNameKey)
        if let saved = UserDefaults.standard.dictionary(forKey: Self.pendingWatchHandoffKey),
           let name = saved["name"] as? String,
           let receivedAt = saved["receivedAt"] as? Date,
           Date().timeIntervalSince(receivedAt) < Self.watchHandoffLifetime {
            pendingWatchLocation = Self.resolveLocation(named: name)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.pendingWatchHandoffKey)
        }
    }
    
    func receiveWatchHandoff(locationName: String, handoffID: String? = nil, notify: Bool = true) {
        if let handoffID {
            // The watch may deliver one handoff twice (live message + queued fallback); only act once.
            var handled = UserDefaults.standard.stringArray(forKey: Self.handledWatchHandoffIDsKey) ?? []
            guard !handled.contains(handoffID) else { return }
            handled.append(handoffID)
            UserDefaults.standard.set(Array(handled.suffix(20)), forKey: Self.handledWatchHandoffIDsKey)
        }
        guard let location = Self.resolveLocation(named: locationName) else { return }
        UserDefaults.standard.set(["name": locationName, "receivedAt": Date()], forKey: Self.pendingWatchHandoffKey)
        pendingWatchLocation = location
        
        guard notify, UIApplication.shared.applicationState != .active else { return }
        let content = UNMutableNotificationContent()
        content.title = "Sent from your Apple Watch"
        content.body = "Tap to open \(location.name)."
        content.sound = .default
        content.categoryIdentifier = Self.watchHandoffCategory
        content.userInfo = [Self.watchHandoffNameKey: locationName]
        let request = UNNotificationRequest(identifier: "\(Self.watchHandoffCategory)-\(UUID().uuidString)", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
    
    /// Opens the pending Watch location (reusing the widget deep-link path) or discards it.
    func resolveWatchHandoff(open: Bool) {
        if open, let location = pendingWatchLocation {
            locationIDToOpen = location.id
        }
        pendingWatchLocation = nil
        UserDefaults.standard.removeObject(forKey: Self.pendingWatchHandoffKey)
    }
    
    private static func resolveLocation(named name: String) -> POPOSLocation? {
        LocationDataManager.shared.allLocations.first { $0.name == name && !LocationOverrides.isHidden($0) }
    }
    
    func handleURL(_ url: URL) {
        guard url.scheme == "sfpopos" else { return }
        
        if url.host == "location" {
            // Extract location ID from query parameter
            if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
               let queryItems = components.queryItems,
               let idItem = queryItems.first(where: { $0.name == "id" }),
               let idString = idItem.value,
               let locationID = UUID(uuidString: idString) {
                locationIDToOpen = locationID
            }
        } else if url.host == "favorites" {
            shouldOpenFavorites = true
        } else if url.host == "map" {
            shouldOpenMap = true
        }
    }
}

/// Sets the header transition for descendant scroll views. Apply inside sheet content as well.
struct SoftHeaderScrollEdgeModifier: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            content
        }
    }
}
