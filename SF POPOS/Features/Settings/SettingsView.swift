//
//  SettingsView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import FirebaseAnalytics
import FirebaseAuth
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
    @AppStorage("tabBarHapticsEnabled") private var tabBarHapticsEnabled: Bool = true
    @State private var selectedURL: URL?
    @State private var supportEmailTopic: SupportEmailTopic?
    @State private var showFactoryResetAlert = false
    @State private var showResetCompleteAlert = false
    @State private var showDeleteAccountSheet = false
    @State private var deleteAccountProviders: [String] = []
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

    private func adminDestinationTitle(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).foregroundStyle(.primary)
            Text(subtitle).font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 3)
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
                                        .foregroundStyle(Color.primary)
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
                            Label {
                                Text("settings.edit_account".localized)
                            } icon: {
                                Image(systemName: "square.and.pencil")
                                    .foregroundStyle(Color.primary)
                            }
                        }
                    }
                } else {
                    Section {
                        Button {
                            showAuthSheet = true
                        } label: {
                            Label {
                                Text("settings.sign_in_up".localized)
                                    .foregroundStyle(Color.primary)
                            } icon: {
                                Image(systemName: "person.circle")
                                    .foregroundStyle(Color.primary)
                            }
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
                                .foregroundStyle(Color.primary)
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
                                .foregroundStyle(Color.primary)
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
                                .foregroundStyle(Color.primary)
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: languageManager.currentLanguage) { oldValue, newValue in
                        // Force UI refresh when language changes
                        refreshID = UUID()
                    }

                    Toggle(isOn: $tabBarHapticsEnabled) {
                        Label {
                            Text("settings.tab_bar_haptics".localized)
                        } icon: {
                            Image(systemName: "hand.tap")
                                .foregroundStyle(Color.primary)
                        }
                    }
                    .tint(Color("AccentColor"))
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
                                            PushNotificationManager.shared.syncAuthorization()
                                        }
                                    }
                                }
                            } else {
                                // User wants to disable - note: can't actually revoke system permission
                                // But we can track their preference
                                actualNotificationStatus = false
                                notificationsEnabled = false
                                PushNotificationManager.shared.syncAuthorization()
                                notificationManager.checkNotificationStatus(previousStatus: true, currentStatus: false, isFromSettings: true)
                            }
                        }
                    )) {
                        Label {
                            Text("settings.notifications".localized)
                        } icon: {
                            Image(systemName: "bell")
                                .foregroundStyle(Color.primary)
                        }
                    }
                    .tint(Color("AccentColor"))
                    .onChange(of: showNotificationOverlay) { oldValue, newValue in
                        // When overlay is dismissed, check the actual status
                        if !newValue {
                            UNUserNotificationCenter.current().getNotificationSettings { settings in
                                DispatchQueue.main.async {
                                    actualNotificationStatus = settings.authorizationStatus == .authorized && notificationsEnabled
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

                // About Section
                Section {
                    NavigationLink(destination: AboutPOPOSView()) {
                        Label {
                            Text("settings.about_the_app".localized)
                        } icon: {
                            Image(systemName: "info.circle")
                                .foregroundStyle(Color.primary)
                        }
                    }

                    NavigationLink(destination: AboutMeView()) {
                        Label {
                            Text("settings.about_the_developer".localized)
                        } icon: {
                            Image(systemName: "person.circle")
                                .foregroundStyle(Color.primary)
                        }
                    }
                } header: {
                    Text("settings.about".localized)
                        .textCase(nil)
                }

                // Help & Support Section
                Section {
                    NavigationLink(destination: FAQView()) {
                        Label {
                            Text("settings.faq".localized)
                        } icon: {
                            Image(systemName: "questionmark.bubble")
                                .foregroundStyle(Color.primary)
                        }
                    }

                    NavigationLink(destination: WhatsNewView()) {
                        Label {
                            Text("settings.changelog".localized)
                        } icon: {
                            Image(systemName: "clock.arrow.circlepath")
                                .foregroundStyle(Color.primary)
                        }
                    }

                    settingsExternalLinkButton(
                        title: "settings.contact_us".localized,
                        systemImage: "envelope"
                    ) {
                        supportEmailTopic = .general
                    }
                } header: {
                    Text("settings.help_and_support".localized)
                        .textCase(nil)
                }

                // Rate App Section
                Section {
                    settingsExternalLinkButton(
                        title: "settings.rate_us".localized,
                        systemImage: "star"
                    ) {
                        rateApp()
                    }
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
                        Label {
                            Text("settings.software_licenses".localized)
                        } icon: {
                            Image(systemName: "shippingbox")
                                .foregroundStyle(Color.primary)
                        }
                            .foregroundStyle(Color.primary)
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
                        Label {
                            Text("settings.reset_data".localized)
                        } icon: {
                            Image(systemName: "trash")
                                .foregroundStyle(Color.red)
                        }
                            .foregroundColor(.red)
                    }

                    // Same confirmation + re-authentication flow as Account → Delete Account.
                    if authManager.isAuthenticated {
                        Button(action: presentDeleteAccount) {
                            Label {
                                Text("account.delete_account".localized)
                            } icon: {
                                Image(systemName: "person.crop.circle.badge.minus")
                                    .foregroundStyle(Color.red)
                            }
                                .foregroundColor(.red)
                        }
                        .accessibilityIdentifier("settings-delete-account")
                    }
                } header: {
                    Text("settings.reset".localized)
                        .textCase(nil)
                }

                // Admin Section
                if authManager.isAdmin {
                    Section {
                        NavigationLink(destination: AdminPlacesListView()) {
                            Label {
                                adminDestinationTitle("settings.admin.places".localized, subtitle: "Edit details, hours, visibility & photos")
                            } icon: {
                                Image(systemName: "building.2")
                                    .foregroundStyle(Color.primary)
                            }
                        }
                        NavigationLink(destination: LocationReportListView()) {
                            Label {
                                adminDestinationTitle("settings.admin.reports".localized, subtitle: "Review issues and publish corrections")
                            } icon: {
                                Image(systemName: "flag")
                                    .foregroundStyle(Color.primary)
                            }
                        }
                        NavigationLink(destination: PlaceContributionListView()) {
                            Label {
                                adminDestinationTitle("settings.admin.contributions".localized, subtitle: "Review community updates")
                            } icon: {
                                Image(systemName: "photo.badge.plus")
                                    .foregroundStyle(Color.primary)
                            }
                        }
                        NavigationLink(destination: AdminUpdateCheckInsView()) {
                            Label {
                                adminDestinationTitle("Update Check-ins", subtitle: "Review post-update ratings and sentiment")
                            } icon: {
                                Image(systemName: "chart.pie")
                                    .foregroundStyle(Color.primary)
                            }
                        }
                        NavigationLink(destination: AdminAuditLogView()) {
                            Label {
                                adminDestinationTitle("Audit Log", subtitle: "See changes made by admins")
                            } icon: {
                                Image(systemName: "clock.arrow.circlepath")
                                    .foregroundStyle(Color.primary)
                            }
                        }
                        NavigationLink(destination: AdminDebugView()) {
                            Label {
                                adminDestinationTitle("settings.admin.debug".localized, subtitle: "Diagnostics and testing tools")
                            } icon: {
                                Image(systemName: "ladybug")
                                    .foregroundStyle(Color.primary)
                            }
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
            .navigationBarTitleDisplayMode(.inline)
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
            .sheet(isPresented: $showDeleteAccountSheet) {
                UnifiedDeleteAccountSheetView(
                    providers: deleteAccountProviders,
                    userEmail: authManager.user?.email?.trimmingCharacters(in: .whitespacesAndNewlines),
                    onAccountDeleted: { showDeleteAccountSheet = false }
                )
            }
            .fullScreenCover(isPresented: $showAuthSheet) {
                AuthFlowSheet(entry: .signIn)
            }
            .analyticsScreen(name: "settings", class: "SettingsView")
            .onAppear {
                // Check actual notification permission status
                UNUserNotificationCenter.current().getNotificationSettings { settings in
                    DispatchQueue.main.async {
                        actualNotificationStatus = settings.authorizationStatus == .authorized && notificationsEnabled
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
                            actualNotificationStatus = settings.authorizationStatus == .authorized && notificationsEnabled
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
                Label {
                    Text(title)
                } icon: {
                    Image(systemName: systemImage)
                        .foregroundStyle(Color.primary)
                }
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(Color.primary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Same provider list Account → Delete Account builds before showing the confirmation sheet.
    private func presentDeleteAccount() {
        var providerIDs = authManager.orderedLinkedProviderIDs
        if providerIDs.isEmpty, let user = authManager.user {
            for provider in user.providerData where provider.providerID != "firebase" && !providerIDs.contains(provider.providerID) {
                providerIDs.append(provider.providerID)
            }
        }
        if providerIDs.isEmpty, authManager.user?.email != nil {
            providerIDs.append(EmailAuthProviderID)
        }
        deleteAccountProviders = providerIDs
        showDeleteAccountSheet = true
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
