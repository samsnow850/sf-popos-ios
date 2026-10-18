//
//  MainTabView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import UIKit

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
    @State private var supportEmailTopic: SupportEmailTopic?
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

        // Keep navigation headers compact across all pages
        UINavigationBar.appearance().prefersLargeTitles = false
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

    /// `Tab`-based container with animated symbols (iOS 18+), or a classic `TabView` on iOS 17.
    /// Type-erased outside a view builder so the availability check doesn't need
    /// `buildLimitedAvailability`, which `ViewBuilder` doesn't implement.
    private var tabContainer: AnyView {
        if #available(iOS 18.0, *) {
            return AnyView(animatedTabView)
        }
        return AnyView(legacyTabView)
    }

    @available(iOS 18.0, *)
    private var animatedTabView: some View {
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
    }

    private var legacyTabView: some View {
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

    var body: some View {
        tabContainer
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
        .onReceive(NotificationCenter.default.publisher(for: .shortcutContactSupport)) { _ in
            supportEmailTopic = .general
        }
        .supportEmailComposer(topic: $supportEmailTopic)
        .neutralAlerts { host in
            host
                .alert(
                    "Open location from Apple Watch?",
                    isPresented: Binding(
                        // Wait for competing sheets so the alert isn't swallowed; the buttons clear the handoff.
                        get: { urlHandler.pendingWatchLocation != nil && !showWhatsNew && updateAppInfo == nil },
                        set: { _ in }
                    ),
                    presenting: urlHandler.pendingWatchLocation
                ) { _ in
                    Button("Open") { urlHandler.resolveWatchHandoff(open: true) }
                    Button("Not Now", role: .cancel) { urlHandler.resolveWatchHandoff(open: false) }
                } message: { location in
                    Text("\(location.name) was sent from your Apple Watch.")
                }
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
                if let location = LocationDataManager.shared.allLocations.first(where: { $0.id == locationID }),
                   !LocationOverrides.isHidden(location) {
                    locationToOpen = LocationOverrides.resolved(location)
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

#Preview {
    MainTabView()
}
