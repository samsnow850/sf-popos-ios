//
//  SettingsView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import UIKit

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
    @State private var supportEmailTopic: SupportEmailTopic?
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
                        Text("settings.language.chinese_traditional".localized).tag("zh-Hant")
                        Text("settings.language.japanese".localized).tag("ja")
                        Text("settings.language.filipino".localized).tag("fil")
                        Text("settings.language.korean".localized).tag("ko")
                        Text("settings.language.french".localized).tag("fr")
                        Text("settings.language.kazakh".localized).tag("kk")
                        Text("settings.language.cantonese".localized).tag("yue")
                        Text("settings.language.hebrew".localized).tag("he")
                        Text("settings.language.german".localized).tag("de")
                        Text("settings.language.hindi".localized).tag("hi")
                        Text("settings.language.polish".localized).tag("pl")
                        Text("settings.language.portuguese".localized).tag("pt-BR")
                        Text("settings.language.vietnamese".localized).tag("vi")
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
                        Text("settings.accent_color.black".localized).tag(AccentColorOption.black)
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

                // Offline photos — download every POPOS photo for use without a connection.
                OfflinePhotosSettingsSection()

                // About the App Section
                Section {
                    NavigationLink(destination: AboutPOPOSView()) {
                        Label("settings.about_popos".localized, systemImage: "leaf")
                    }
                    
                    NavigationLink(destination: FAQView()) {
                        Label("settings.faq".localized, systemImage: "questionmark.bubble")
                    }
                    
                    NavigationLink(destination: WhatsNewView()) {
                        Label("settings.changelog".localized, systemImage: "clock.arrow.circlepath")
                    }
                    
                    NavigationLink(destination: AboutMeView()) {
                        Label("settings.about_me".localized, systemImage: "hand.wave")
                    }
                } header: {
                    Text("settings.about_app".localized)
                        .textCase(nil)
                }
                
                // External Links Section
                Section {
                    settingsExternalLinkButton(
                        title: "settings.contact_us".localized,
                        systemImage: "envelope"
                    ) {
                        supportEmailTopic = .general
                    }

                    settingsExternalLinkButton(
                        title: "settings.rate_us".localized,
                        systemImage: "star"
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
                        systemImage: "hand.raised"
                    ) {
                        openURL(LegalWebURLs.privacy, selectedURL: $selectedURL)
                    }
                    settingsExternalLinkButton(
                        title: "settings.terms_of_use".localized,
                        systemImage: "doc.text"
                    ) {
                        openURL(LegalWebURLs.terms, selectedURL: $selectedURL)
                    }
                    NavigationLink(destination: SoftwareLicensesView()) {
                        Label("settings.software_licenses".localized, systemImage: "shippingbox")
                            .foregroundStyle(.primary)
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
                        NavigationLink(destination: AdminPlacesListView()) {
                            Label("settings.admin.places".localized, systemImage: "building.2")
                        }
                        NavigationLink(destination: LocationReportListView()) {
                            Label("settings.admin.reports".localized, systemImage: "flag")
                        }
                        NavigationLink(destination: PlaceContributionListView()) {
                            Label("settings.admin.contributions".localized, systemImage: "photo.badge.plus")
                        }
                        NavigationLink(destination: FeedbackListView()) {
                            Label("settings.admin.feedback".localized, systemImage: "exclamationmark.bubble")
                        }
                        NavigationLink(destination: AdminDebugView()) {
                            Label("settings.admin.debug".localized, systemImage: "ladybug")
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
            .neutralAlerts { host in
                host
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
            }
            .inAppSafariSheet(url: $selectedURL)
            .supportEmailComposer(topic: $supportEmailTopic)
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
            .neutralAlerts { host in
                host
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
            .foregroundStyle(.primary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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

        // Discard downloaded offline photos, cached photos, and cached photo metadata
        Task {
            await OfflinePhotoPackManager.shared.removeDownload()
            await POPOSImageLoader.shared.clearTemporaryCache()
            POPOSImageMetadataService.shared.clearCachedCatalog()
            POPOSImageMetadataService.shared.refresh()
        }
        
        // Show completion alert
        showResetCompleteAlert = true
    }
}
