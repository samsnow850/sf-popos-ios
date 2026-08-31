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
    
    init() {
        // Ensure notification delegate is set up early
        _ = NotificationManager.shared
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ui-testing") {
            OnboardingManager.shared.completeOnboarding()
        }
        #endif
    }
    
    var body: some Scene {
        WindowGroup {
            AccentColorRoot {
                if onboardingManager.hasCompletedOnboarding {
                    PostLoginOnboardingGate()
                        .environmentObject(urlHandler)
                        .onOpenURL { url in
                            urlHandler.handleURL(url)
                        }
                } else {
                    OnboardingView()
                }
            }
        }
    }
}

// Wraps content and applies user-chosen accent color (tint) app-wide
private struct AccentColorRoot<Content: View>: View {
    @AppStorage("accentColorPreference") private var accentKey: String = AccentColorOption.blue.rawValue
    @ViewBuilder let content: () -> Content
    
    var body: some View {
        content()
            .tint(AccentColorOption(rawValue: accentKey)?.color ?? .blue)
    }
}

// MARK: - Widget URL Handler
class WidgetURLHandler: ObservableObject {
    static let shared = WidgetURLHandler()
    
    @Published var locationIDToOpen: UUID?
    @Published var shouldOpenFavorites = false
    @Published var shouldOpenMap = false
    
    private init() {}
    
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
