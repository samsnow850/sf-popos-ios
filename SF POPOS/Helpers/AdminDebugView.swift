//
//  AdminDebugView.swift
//  SF POPOS
//
//  Admin-only sandbox for testing app flows, Firebase, and platform behavior.
//

import SwiftUI
import POPOSShared
import WatchConnectivity
import UserNotifications
import FirebaseAuth
import CoreLocation
import UIKit

private struct DebugTestResult: Identifiable {
    let id = UUID()
    let name: String
    let passed: Bool
    let detail: String
}

struct AdminDebugView: View {
    @Environment(\.displayScale) private var displayScale
    @ObservedObject private var authManager = AuthManager.shared
    @ObservedObject private var themeManager = ThemeManager.shared
    @ObservedObject private var languageManager = LanguageManager.shared
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    @ObservedObject private var favoritesManager = FavoritesManager.shared
    @ObservedObject private var visitedManager = VisitedManager.shared
    @ObservedObject private var imageMetadata = POPOSImageMetadataService.shared
    @ObservedObject private var offlinePhotos = OfflinePhotoPackManager.shared
    @ObservedObject private var logoManager = AppLogoManager.shared

    @State private var searchText = ""

    @State private var testResults: [DebugTestResult] = []
    @State private var isRunningTests = false
    @State private var lastTestRun: Date?
    @State private var statusMessage: String?

    @State private var safariURL: URL?
    @State private var showReviewSheet = false
    @State private var showWhatsNew = false
    @State private var showUpdateCheckIn = false
    @State private var showAccount = false
    @State private var showLocationReport = false
    @State private var showAppUpdatePreview = false
    @State private var appUpdatePreviewInfo: VersionCheckManager.ReturnResult?
    @State private var notificationStatus = "—"
    @State private var showProgressAlertPreview = false
    @State private var progressAlertPreviewProgress = 0.0
    @State private var progressAlertPreviewTask: Task<Void, Never>?
    @State private var lastDashboardRefresh = Date()

    private var sampleLocation: POPOSLocation? {
        LocationDataManager.shared.allLocations.first
    }

    private func sectionMatches(_ title: String, keywords: [String] = []) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return true }
        if title.lowercased().contains(query) { return true }
        return keywords.contains { $0.lowercased().contains(query) }
    }

    private var matchesAppIconSection: Bool {
        sectionMatches("App Icon", keywords: ["logo", "icon", "appicon", "default", "haunted", "halloween", "christmas", "holiday"])
    }

    private var hasAnyMatchingSection: Bool {
        matchesAppIconSection
            || sectionMatches("Overview", keywords: ["dashboard", "health", "places", "photos", "overrides", "saved", "diagnostics"])
            || sectionMatches("Environment", keywords: ["ios", "device", "hardware", "version", "bundle", "locale", "timezone", "theme", "language", "scale"])
            || sectionMatches("Authentication & Permissions", keywords: ["auth", "signed in", "email", "uid", "providers", "admin", "session", "toast", "account"])
            || sectionMatches("Data & Overrides", keywords: ["locations", "places", "public", "hidden", "closed", "hours", "overrides", "favorites", "visited", "sync"])
            || sectionMatches("Photos & Offline Storage", keywords: ["catalog", "storage", "coverage", "missing", "payload", "download", "offline", "wifi", "cache"])
            || sectionMatches("Permissions & Runtime", keywords: ["location", "notification", "permission", "protected", "battery", "thermal", "memory", "disk", "uptime", "power"])
            || sectionMatches("Watch & Connectivity", keywords: ["watch", "applewatch", "paired", "installed", "reachable", "activation", "tests", "test suite"])
            || sectionMatches("Photo Download Progress Alerts", keywords: ["progress", "alert", "download", "preview", "test"])
            || sectionMatches("UI Flows & Sandbox", keywords: ["safari", "sheet", "whats new", "update", "location report", "delete", "animated"])
            || (!testResults.isEmpty && sectionMatches("Test Results", keywords: ["tests", "results", "passed", "failed"]))
    }

    var body: some View {
        List {
            if sectionMatches("Environment", keywords: ["ios", "device", "hardware", "version", "bundle", "locale", "timezone", "theme", "language", "scale"]) {
                environmentSection
            }
            if sectionMatches("Authentication & Permissions", keywords: ["auth", "signed in", "email", "uid", "providers", "admin", "session", "toast", "account"]) {
                authSection
            }
            if sectionMatches("Data & Overrides", keywords: ["locations", "places", "public", "hidden", "closed", "hours", "overrides", "favorites", "visited", "sync"]) {
                dataSection
            }
            if sectionMatches("Photos & Offline Storage", keywords: ["catalog", "storage", "coverage", "missing", "payload", "download", "offline", "wifi", "cache"]) {
                photoDiagnosticsSection
            }
            if sectionMatches("Permissions & Runtime", keywords: ["location", "notification", "permission", "protected", "battery", "thermal", "memory", "disk", "uptime", "power"]) {
                permissionsAndRuntimeSection
            }
            if sectionMatches("Watch & Connectivity", keywords: ["watch", "applewatch", "paired", "installed", "reachable", "activation", "tests", "test suite"]) {
                connectivitySection
            }
            if sectionMatches("Photo Download Progress Alerts", keywords: ["progress", "alert", "download", "preview", "test"]) {
                progressAlertsSection
            }
            if sectionMatches("UI Flows & Sandbox", keywords: ["safari", "sheet", "whats new", "update", "location report", "delete", "animated"]) {
                uiFlowsSection
            }

            if sectionMatches("Overview", keywords: ["dashboard", "health", "places", "photos", "overrides", "saved", "diagnostics"]) {
                dashboardSection
            }
            if matchesAppIconSection {
                appIconSection
            }
            if !testResults.isEmpty && sectionMatches("Test Results", keywords: ["tests", "results", "passed", "failed"]) {
                testResultsSection
            }
        }
        .searchable(text: $searchText, prompt: "Search diagnostics & tools...")
        .overlay {
            if !searchText.isEmpty && !hasAnyMatchingSection {
                ContentUnavailableView {
                    Label("No matching debug items", systemImage: "magnifyingglass")
                } description: {
                    Text("Try searching for another setting, diagnostic, or tool.")
                } actions: {
                    Button("Clear Search") {
                        searchText = ""
                    }
                }
            }
        }
        .navigationTitle("settings.admin.debug".localized)
        .hideTabBarWhenVisible()
        .onAppear {
            UIDevice.current.isBatteryMonitoringEnabled = true
            refreshNotificationStatus()
            Task { await offlinePhotos.refreshState() }
        }
        .navigationBarTitleDisplayMode(.inline)
        .listStyle(.insetGrouped)
        .tint(.primary)
        .toolbar(.hidden, for: .tabBar)
        .refreshable {
            await refreshDashboard()
        }
        .poposProgressAlert(
            config: progressAlertPreviewConfiguration,
            isPresented: progressAlertPreviewIsPresented,
            progress: $progressAlertPreviewProgress
        ) {
            Button("button.cancel".localized, role: .cancel) {
                stopProgressAlertPreview()
            }
        }
        .inAppSafariSheet(url: $safariURL)
        .sheet(isPresented: $showReviewSheet) {
            Group {
                ReviewDetailsSheet(rating: 4.4, reviewCount: 46)
            }
        }
        .sheet(isPresented: $showWhatsNew) {
            Group {
                WhatsNewSheet()
            }
        }
        .sheet(isPresented: $showUpdateCheckIn) {
            UpdateCheckInSheet()
        }
        .sheet(isPresented: $showAccount) {
            Group {
                AccountView()
            }
        }
        .sheet(isPresented: $showLocationReport) {
            Group {
                if let sampleLocation {
                    LocationReportSheet(
                        location: sampleLocation,
                        onDismiss: { showLocationReport = false },
                        onSubmitted: {
                            showLocationReport = false
                            statusMessage = "settings.admin.debug.report_submitted".localized
                        }
                    )
                }
            }
        }
        .sheet(isPresented: $showAppUpdatePreview) {
            Group {
                if let appUpdatePreviewInfo {
                    AppUpdateView(
                        appInfo: appUpdatePreviewInfo,
                        forcedUpdate: .constant(false),
                        safariURL: $safariURL
                    )
                }
            }
        }
        .onDisappear {
            stopProgressAlertPreview()
        }
    }

    // MARK: - Sections

    private var dashboardSection: some View {
        Section {
            Label {
                VStack(alignment: .leading, spacing: 4) {
                    Text(dashboardHasWarnings ? "Attention needed" : "Systems healthy")
                        .font(.headline)
                    Text("Refreshed \(lastDashboardRefresh.formatted(date: .omitted, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: dashboardHasWarnings ? "exclamationmark.triangle" : "checkmark.shield")
                    .foregroundStyle(dashboardHasWarnings ? Color.orange : Color.primary)
            }
            .padding(.vertical, 4)

            debugRow("Places", "\(publicLocationCount)/\(allLocationCount)", icon: "map")
            debugRow("Cloud photos", "\(imageMetadata.catalog.setsByPOPOID.count)", icon: "photo.stack")
            debugRow("Overrides", "\(LocationOverrides.byLocationName.count)", icon: "slider.horizontal.3")
            debugRow("Saved", "\(favoritesManager.favoriteIDs.count + visitedManager.visitedIDs.count)", icon: "bookmark")

            Button {
                Task { await refreshDashboard() }
            } label: {
                Label("Refresh all", systemImage: "arrow.clockwise")
            }
            Button {
                UIPasteboard.general.string = diagnosticsReport
                statusMessage = "Diagnostics copied"
            } label: {
                Label("Copy diagnostics", systemImage: "doc.on.doc")
            }
        } header: {
            Text("Overview").textCase(nil)
        }
    }

    private var environmentSection: some View {
        Section {
            debugRow("settings.admin.debug.ios_version".localized, UIDevice.current.systemVersion, icon: "iphone")
            debugRow("settings.admin.debug.device".localized, UIDevice.current.model, icon: "iphone")
            debugRow("Hardware", hardwareIdentifier, icon: "cpu")
            debugRow("settings.admin.debug.app_version".localized, appVersionString, icon: "app.badge")
            debugRow("Bundle ID", Bundle.main.bundleIdentifier ?? "—", icon: "app")
            debugRow("Locale", Locale.current.identifier, icon: "globe")
            debugRow("Time zone", TimeZone.current.identifier, icon: "clock")
            debugRow("settings.admin.debug.tab_api".localized, tabAPILabel, icon: "rectangle.3.group")
            debugRow("settings.admin.debug.presentation_sizing".localized, presentationSizingLabel, icon: "rectangle.bottomhalf.inset.filled")
            debugRow("settings.admin.debug.theme".localized, themeManager.selectedTheme, icon: "circle.lefthalf.filled")
            debugRow("settings.admin.debug.language".localized, languageManager.currentLanguage, icon: "character.bubble")
            debugRow("Display scale", String(format: "%.1fx", displayScale), icon: "viewfinder")
        } header: {
            Text("settings.admin.debug.section.environment".localized)
                .textCase(nil)
        }
    }

    private var authSection: some View {
        Section {
            debugRow("settings.admin.debug.signed_in".localized, authManager.isAuthenticated ? "Yes" : "No", icon: "person.crop.circle.badge.checkmark")
            if let email = authManager.user?.email {
                debugRow("settings.admin.debug.email".localized, email, icon: "envelope")
            }
            if let uid = authManager.user?.uid {
                debugRow("settings.admin.debug.uid".localized, String(uid.prefix(12)) + "…", icon: "person.text.rectangle")
            }
            debugRow(
                "settings.admin.debug.providers".localized,
                authManager.orderedLinkedProviderIDs
                    .map { AuthManager.displayTitle(forFirebaseProviderID: $0) }
                    .joined(separator: ", ")
                    .ifEmpty("—"),
                icon: "key"
            )
            debugRow("settings.admin.debug.admin".localized, authManager.isAdmin ? "Yes" : "No", icon: "checkmark.shield")

            Button {
                authManager.sessionInvalidationMessage = "settings.admin.debug.session_toast".localized
            } label: {
                Label("settings.admin.debug.trigger_session_toast".localized, systemImage: "exclamationmark.bubble")
            }

            Button {
                showAccount = true
            } label: {
                Label("settings.admin.debug.open_account".localized, systemImage: "person.crop.circle")
            }
        } header: {
            Text("settings.admin.debug.section.auth".localized)
                .textCase(nil)
        }
    }

    private var dataSection: some View {
        Section {
            debugRow("settings.admin.debug.locations".localized, "\(allLocationCount)", icon: "map")
            debugRow("Public / visible", "\(publicLocationCount)", icon: "eye")
            debugRow("Hidden", "\(hiddenOverrideCount)", icon: "eye.slash")
            debugRow("Permanently closed", "\(closedOverrideCount)", icon: "xmark.circle")
            debugRow("Custom hours", "\(hoursOverrideCount)", icon: "clock")
            debugRow("Info overrides", "\(infoOverrideCount)", icon: "slider.horizontal.3")
            debugRow("Photos suppressed", "\(suppressedImageCount)", icon: "photo")
            debugRow("settings.admin.debug.favorites".localized, "\(favoritesManager.favoriteIDs.count)", icon: "heart")
            debugRow("settings.admin.debug.visited".localized, "\(visitedManager.visitedIDs.count)", icon: "checkmark.circle")
            debugRow("settings.admin.debug.overrides".localized, "\(LocationOverrides.byLocationName.count)", icon: "slider.horizontal.3")

            Button {
                overrideManager.fetchOverrides { result in
                    switch result {
                    case .success:
                        statusMessage = "settings.admin.debug.overrides_refreshed".localized
                    case .failure(let error):
                        statusMessage = error.localizedDescription
                    }
                }
            } label: {
                Label("settings.admin.debug.refresh_overrides".localized, systemImage: "arrow.clockwise")
            }

            Button {
                FavoritesSyncManager.shared.syncFavoritesToFirestore()
                FavoritesSyncManager.shared.syncVisitedToFirestore()
                statusMessage = "settings.admin.debug.sync_triggered".localized
            } label: {
                Label("settings.admin.debug.sync_firestore".localized, systemImage: "icloud.and.arrow.up")
            }
            .disabled(!authManager.isAuthenticated)
        } header: {
            Text("settings.admin.debug.section.data".localized)
                .textCase(nil)
        }
    }

    private var photoDiagnosticsSection: some View {
        Section {
            debugRow("Catalog documents", "\(imageMetadata.catalog.setsByPOPOID.count)", icon: "photo.stack")
            debugRow("Storage objects", "\(imageMetadata.catalog.offlineAssets.count)", icon: "externaldrive")
            debugRow("Catalog coverage", "\(photoCoveragePercent)%", icon: "chart.bar")
            debugRow("Places missing photos", "\(missingPhotoCount)", icon: "photo.badge.exclamationmark")
            debugRow("Catalog payload", formattedBytes(imageMetadata.catalog.offlineTotalBytes), icon: "externaldrive")
            debugRow("Catalog fetched", imageMetadata.catalog.fetchedAt?.formatted(date: .abbreviated, time: .shortened) ?? "Cached / never", icon: "clock")
            debugRow("Catalog refresh", imageMetadata.isRefreshing ? "Refreshing" : "Idle", icon: "arrow.clockwise")
            debugRow("Offline state", offlineStatusLabel, icon: "arrow.down.circle")
            debugRow("Offline files", "\(offlinePhotos.downloadedFileCount)/\(offlinePhotos.totalFileCount)", icon: "doc.on.doc")
            debugRow("Offline storage", formattedBytes(offlinePhotos.usageBytes), icon: "internaldrive")
            debugRow("Pending download", formattedBytes(offlinePhotos.pendingDownloadBytes), icon: "arrow.down")
            debugRow("Failed files", "\(offlinePhotos.failures.count)", icon: "exclamationmark.triangle")
            debugRow("Wi-Fi only", offlinePhotos.restrictToWiFi ? "Yes" : "No", icon: "wifi")
            if let error = imageMetadata.lastErrorMessage ?? offlinePhotos.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            Button {
                Task {
                    await imageMetadata.refreshAndWait()
                    await offlinePhotos.refreshState()
                    lastDashboardRefresh = Date()
                }
            } label: {
                Label("Refresh photo catalog", systemImage: "photo.badge.arrow.down")
            }
        } header: {
            Text("Photos & Offline Storage").textCase(nil)
        }
    }

    private var permissionsAndRuntimeSection: some View {
        Section {
            debugRow("Location permission", locationPermissionLabel, icon: "location")
            debugRow("Notification permission", notificationStatus, icon: "bell")
            debugRow("Protected data", UIApplication.shared.isProtectedDataAvailable ? "Available" : "Locked", icon: "lock")
            debugRow("Low Power Mode", ProcessInfo.processInfo.isLowPowerModeEnabled ? "On" : "Off", icon: "battery.25percent")
            debugRow("Thermal state", thermalStateLabel, icon: "thermometer.medium")
            debugRow("Battery", batteryLabel, icon: "battery.100percent")
            debugRow("Physical memory", formattedBytes(Int64(ProcessInfo.processInfo.physicalMemory)), icon: "memorychip")
            debugRow("Free disk", freeDiskLabel, icon: "internaldrive")
            debugRow("Process uptime", uptimeLabel, icon: "timer")
        } header: {
            Text("Permissions & Runtime").textCase(nil)
        }
    }

    private var connectivitySection: some View {
        Section {
            debugRow("settings.admin.debug.watch_support".localized, WCSession.isSupported() ? "Yes" : "No", icon: "applewatch")
            if WCSession.isSupported() {
                let session = WCSession.default
                debugRow("settings.admin.debug.watch_paired".localized, session.isPaired ? "Yes" : "No", icon: "applewatch")
                debugRow("settings.admin.debug.watch_installed".localized, session.isWatchAppInstalled ? "Yes" : "No", icon: "app")
                debugRow("settings.admin.debug.watch_reachable".localized, session.isReachable ? "Yes" : "No", icon: "antenna.radiowaves.left.and.right")
                debugRow("settings.admin.debug.watch_activation".localized, "\(session.activationState.rawValue)", icon: "link")
            }
            debugRow("settings.admin.debug.notifications".localized, notificationStatus, icon: "bell")

            Button {
                WatchConnectivityManager.shared.sendFavoritesIfReachable()
                statusMessage = "settings.admin.debug.watch_sync_sent".localized
            } label: {
                Label("settings.admin.debug.push_watch_favorites".localized, systemImage: "applewatch")
            }

            Button(role: .none) {
                runAllTests()
            } label: {
                HStack {
                    Label("settings.admin.debug.run_tests".localized, systemImage: "play.circle.fill")
                    Spacer()
                    if isRunningTests {
                        ProgressView()
                    }
                }
            }
            .disabled(isRunningTests)

            if let lastTestRun {
                Text("settings.admin.debug.last_run".localized(with: lastTestRun.formatted(date: .omitted, time: .standard)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let statusMessage {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("settings.admin.debug.section.connectivity".localized)
                .textCase(nil)
        }
    }

    private var uiFlowsSection: some View {
        Section {
            Button {
                safariURL = URL(string: "https://snowstudios.app/sf-popos")
            } label: {
                Label("settings.admin.debug.safari_sheet".localized, systemImage: "safari")
            }

            Button {
                showReviewSheet = true
            } label: {
                Label("settings.admin.debug.fitted_sheet".localized, systemImage: "rectangle.bottomhalf.inset.filled")
            }

            Button {
                WhatsNewPresentation.resetForTesting()
                showWhatsNew = true
            } label: {
                Label("settings.admin.debug.whats_new".localized, systemImage: "sparkles")
            }

            Button {
                UpdateCheckInPresentation.resetForTesting()
                showUpdateCheckIn = true
            } label: {
                Label("Update Check-in Sheet", systemImage: "face.smiling")
            }

            Button {
                Task {
                    if let result = await VersionCheckManager.shared.checkIfAppUpdateAvailable() {
                        appUpdatePreviewInfo = result
                        showAppUpdatePreview = true
                    } else {
                        statusMessage = "settings.admin.debug.no_update".localized
                    }
                }
            } label: {
                Label("settings.admin.debug.check_app_store".localized, systemImage: "arrow.down.app")
            }

            Button {
                showLocationReport = sampleLocation != nil
                if sampleLocation == nil {
                    statusMessage = "settings.admin.debug.no_sample_location".localized
                }
            } label: {
                Label("settings.admin.debug.location_report".localized, systemImage: "flag")
            }

            AnimatedDeleteButton(destructiveHoldSeconds: 2) {
                Text("settings.admin.debug.delete_confirm_body".localized)
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            } label: {
                Label("settings.admin.debug.delete_hold".localized, systemImage: "trash")
                    .foregroundStyle(.red)
            } action: { confirmed in
                statusMessage = confirmed
                    ? "settings.admin.debug.delete_confirmed".localized
                    : "settings.admin.debug.delete_cancelled".localized
            }
        } header: {
            Text("settings.admin.debug.section.ui".localized)
                .textCase(nil)
        }
    }

    private var progressAlertsSection: some View {
        Section {
            Button {
                startProgressAlertPreview()
            } label: {
                Label("Test Photo Download Alert", systemImage: "arrow.down.circle.fill")
            }
        } header: {
            Text("Photo Download Progress Alerts")
                .textCase(nil)
        } footer: {
            Text("This is the alert used by the real offline-photo download.")
        }
    }

    private var appIconSection: some View {
        Section {
            HStack(spacing: 12) {
                ForEach(AppLogoManager.AppIconChoice.allCases) { choice in
                    appIconCard(for: choice)
                }
            }
            .padding(.vertical, 4)
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            .listRowBackground(Color.clear)

            if let status = logoManager.statusMessage {
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if logoManager.isManualOverrideActive {
                Button {
                    logoManager.restoreSeasonalSchedule()
                } label: {
                    Label("Restore Seasonal Schedule (Automatic)", systemImage: "calendar.badge.clock")
                }
            }
        } header: {
            Text("App Icon").textCase(nil)
        } footer: {
            Text("Tap an icon to switch to it. The active icon is highlighted with a blue outline.")
        }
    }

    private func appIconCard(for choice: AppLogoManager.AppIconChoice) -> some View {
        let isSelected = logoManager.activeChoice == choice

        return Button {
            logoManager.selectIcon(choice)
        } label: {
            VStack(spacing: 8) {
                Image(choice.assetName)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: Color.black.opacity(0.12), radius: 4, x: 0, y: 2)

                Text(choice.displayName)
                    .font(.subheadline.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(Color.primary)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isSelected ? Color.accentColor : Color(uiColor: .separator).opacity(0.35), lineWidth: isSelected ? 3 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var testResultsSection: some View {
        Section {
            ForEach(testResults) { result in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: result.passed ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(result.passed ? .green : .red)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(result.name)
                            .font(.subheadline)
                        Text(result.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("settings.admin.debug.section.results".localized)
                .textCase(nil)
        }
    }

    // MARK: - Helpers

    private func debugRow(_ title: String, _ value: String, icon: String) -> some View {
        LabeledContent {
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        } label: {
            Label {
                Text(title)
            } icon: {
                Image(systemName: icon)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var allLocationCount: Int { LocationDataManager.shared.allLocations.count }
    private var publicLocationCount: Int { LocationOverrides.publicCatalog().count }
    private var hiddenOverrideCount: Int { LocationOverrides.byLocationName.values.filter(\.hidden).count }
    private var closedOverrideCount: Int { LocationOverrides.byLocationName.values.filter(\.permanentlyClosed).count }
    private var hoursOverrideCount: Int { LocationOverrides.byLocationName.values.filter(\.hasHoursOverride).count }
    private var infoOverrideCount: Int { LocationOverrides.byLocationName.values.filter(\.hasInfoOverride).count }
    private var suppressedImageCount: Int { LocationOverrides.byLocationName.values.filter(\.suppressImages).count }
    private var missingPhotoCount: Int {
        LocationDataManager.shared.allLocations.filter {
            imageMetadata.catalog.imageSet(for: $0)?.hasImages != true
        }.count
    }
    private var photoCoveragePercent: Int {
        guard allLocationCount > 0 else { return 0 }
        return Int(((Double(allLocationCount - missingPhotoCount) / Double(allLocationCount)) * 100).rounded())
    }
    private var dashboardHasWarnings: Bool {
        imageMetadata.lastErrorMessage != nil || offlinePhotos.hasFailures || !testResults.filter { !$0.passed }.isEmpty
    }

    private var offlineStatusLabel: String {
        switch offlinePhotos.status {
        case .loading: "Loading"
        case .notDownloaded: "Not downloaded"
        case .downloading: "Downloading"
        case .cancelling: "Cancelling"
        case .incomplete: "Incomplete"
        case .complete: "Complete"
        case .updateAvailable: "Update available"
        }
    }

    private var locationPermissionLabel: String {
        switch CLLocationManager().authorizationStatus {
        case .notDetermined: "Not determined"
        case .restricted: "Restricted"
        case .denied: "Denied"
        case .authorizedAlways: "Always"
        case .authorizedWhenInUse: "While using"
        @unknown default: "Unknown"
        }
    }

    private var thermalStateLabel: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: "Nominal"
        case .fair: "Fair"
        case .serious: "Serious"
        case .critical: "Critical"
        @unknown default: "Unknown"
        }
    }

    private var batteryLabel: String {
        let level = UIDevice.current.batteryLevel
        guard level >= 0 else { return "Unavailable" }
        let state: String = switch UIDevice.current.batteryState {
        case .charging: "charging"
        case .full: "full"
        case .unplugged: "unplugged"
        case .unknown: "unknown"
        @unknown default: "unknown"
        }
        return "\(Int((level * 100).rounded()))% • \(state)"
    }

    private var freeDiskLabel: String {
        guard let values = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
              let bytes = values.volumeAvailableCapacityForImportantUsage else { return "Unavailable" }
        return formattedBytes(bytes)
    }

    private var hardwareIdentifier: String {
        var info = utsname()
        uname(&info)
        return withUnsafePointer(to: &info.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
    }

    private var uptimeLabel: String {
        let seconds = Int(ProcessInfo.processInfo.systemUptime)
        return "\(seconds / 86_400)d \((seconds % 86_400) / 3_600)h \((seconds % 3_600) / 60)m"
    }

    private func formattedBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private var diagnosticsReport: String {
        let userLabel = authManager.user.map { String($0.uid.prefix(8)) + "…" } ?? "signed out"
        return """
        SF POPOS diagnostics
        App: \(appVersionString) • iOS \(UIDevice.current.systemVersion) • \(hardwareIdentifier)
        Account: \(userLabel) • admin \(authManager.isAdmin ? "yes" : "no")
        Places: \(publicLocationCount)/\(allLocationCount) visible • \(hiddenOverrideCount) hidden • \(closedOverrideCount) closed
        Live data: \(LocationOverrides.byLocationName.count) overrides • \(imageMetadata.catalog.setsByPOPOID.count) photo documents • \(imageMetadata.catalog.offlineAssets.count) objects
        Offline photos: \(offlineStatusLabel) • \(offlinePhotos.downloadedFileCount)/\(offlinePhotos.totalFileCount) files • \(formattedBytes(offlinePhotos.usageBytes))
        Permissions: location \(locationPermissionLabel) • notifications \(notificationStatus)
        Runtime: thermal \(thermalStateLabel) • low power \(ProcessInfo.processInfo.isLowPowerModeEnabled ? "on" : "off") • free disk \(freeDiskLabel)
        Generated: \(Date().formatted(date: .numeric, time: .standard))
        """
    }

    @MainActor
    private func refreshDashboard() async {
        refreshNotificationStatus()
        async let catalogRefresh: Void = imageMetadata.refreshAndWait()
        await catalogRefresh
        await offlinePhotos.refreshState()
        await withCheckedContinuation { continuation in
            overrideManager.fetchOverrides { _ in continuation.resume() }
        }
        lastDashboardRefresh = Date()
        statusMessage = "Dashboard refreshed"
    }

    private var appVersionString: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    private var tabAPILabel: String {
        if #available(iOS 18.0, *) {
            return "AnimatedTabView (iOS 18+)"
        }
        return "Legacy TabView (iOS 17)"
    }

    private var presentationSizingLabel: String {
        if #available(iOS 18.0, *) {
            return "Available"
        }
        return "Skipped on iOS 17"
    }

    private func refreshNotificationStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                switch settings.authorizationStatus {
                case .authorized: notificationStatus = "Authorized"
                case .denied: notificationStatus = "Denied"
                case .notDetermined: notificationStatus = "Not determined"
                case .provisional: notificationStatus = "Provisional"
                case .ephemeral: notificationStatus = "Ephemeral"
                @unknown default: notificationStatus = "Unknown"
                }
            }
        }
    }

    private var progressAlertPreviewConfiguration: POPOSProgressAlertConfiguration {
        POPOSProgressAlertConfiguration(
            tint: .accentColor,
            title: "Downloading photos",
            message: "settings.offline_photos.progress_files".localized(
                with: Int((progressAlertPreviewProgress * 100).rounded()),
                100
            )
        )
    }

    private var progressAlertPreviewIsPresented: Binding<Bool> {
        Binding(
            get: { showProgressAlertPreview },
            set: { isPresented in
                if !isPresented {
                    stopProgressAlertPreview()
                }
            }
        )
    }

    private func startProgressAlertPreview() {
        progressAlertPreviewTask?.cancel()
        progressAlertPreviewProgress = 0
        showProgressAlertPreview = true

        progressAlertPreviewTask = Task { @MainActor in
            for step in 1...100 {
                do {
                    try await Task.sleep(nanoseconds: 35_000_000)
                } catch {
                    return
                }
                guard showProgressAlertPreview else { return }
                progressAlertPreviewProgress = Double(step) / 100
            }

            do {
                try await Task.sleep(nanoseconds: 350_000_000)
            } catch {
                return
            }
            guard showProgressAlertPreview else { return }
            showProgressAlertPreview = false
            progressAlertPreviewTask = nil
        }
    }

    private func stopProgressAlertPreview() {
        progressAlertPreviewTask?.cancel()
        progressAlertPreviewTask = nil
        showProgressAlertPreview = false
        progressAlertPreviewProgress = 0
    }

    private func runAllTests() {
        isRunningTests = true
        testResults = []
        statusMessage = nil

        Task {
            var results: [DebugTestResult] = []

            results.append(await fetchFeedbackTest())
            results.append(await fetchReportsTest())
            results.append(await fetchOverridesTest())
            await POPOSImageMetadataService.shared.refreshAndWait()
            let catalog = POPOSImageMetadataService.shared.catalog
            results.append(DebugTestResult(
                name: "Photo catalog",
                passed: !catalog.isEmpty && POPOSImageMetadataService.shared.lastErrorMessage == nil,
                detail: "\(catalog.setsByPOPOID.count) documents, \(catalog.offlineAssets.count) objects"
            ))

            await OfflinePhotoPackManager.shared.refreshState()
            results.append(DebugTestResult(
                name: "Offline photo manifest",
                passed: !OfflinePhotoPackManager.shared.hasFailures,
                detail: "\(OfflinePhotoPackManager.shared.downloadedFileCount)/\(OfflinePhotoPackManager.shared.totalFileCount) files, \(OfflinePhotoPackManager.shared.failures.count) failures"
            ))

            if let updateResult = await VersionCheckManager.shared.checkIfAppUpdateAvailable() {
                results.append(DebugTestResult(
                    name: "settings.admin.debug.test.app_store".localized,
                    passed: true,
                    detail: "Store v\(updateResult.availableVersion)"
                ))
            } else {
                results.append(DebugTestResult(
                    name: "settings.admin.debug.test.app_store".localized,
                    passed: true,
                    detail: "settings.admin.debug.test.app_store_current".localized
                ))
            }

            results.append(DebugTestResult(
                name: "settings.admin.debug.test.auth".localized,
                passed: (Auth.auth().currentUser != nil) == authManager.isAuthenticated,
                detail: authManager.isAuthenticated
                    ? (authManager.user?.email ?? "Signed in")
                    : "Signed out"
            ))

            await MainActor.run {
                testResults = results
                lastTestRun = Date()
                isRunningTests = false
                let failures = results.filter { !$0.passed }.count
                statusMessage = failures == 0
                    ? "settings.admin.debug.tests_passed".localized(with: results.count)
                    : "settings.admin.debug.tests_failed".localized(with: failures, results.count)
            }
        }
    }

    private func fetchFeedbackTest() async -> DebugTestResult {
        await withCheckedContinuation { continuation in
            FeedbackManager.shared.fetchAllFeedback { result in
                switch result {
                case .success(let items):
                    continuation.resume(returning: DebugTestResult(
                        name: "settings.admin.debug.test.feedback".localized,
                        passed: true,
                        detail: "\(items.count) documents"
                    ))
                case .failure(let error):
                    continuation.resume(returning: DebugTestResult(
                        name: "settings.admin.debug.test.feedback".localized,
                        passed: false,
                        detail: error.localizedDescription
                    ))
                }
            }
        }
    }

    private func fetchReportsTest() async -> DebugTestResult {
        await withCheckedContinuation { continuation in
            LocationReportManager.shared.fetchAllReports { result in
                switch result {
                case .success(let items):
                    continuation.resume(returning: DebugTestResult(
                        name: "settings.admin.debug.test.reports".localized,
                        passed: true,
                        detail: "\(items.count) documents"
                    ))
                case .failure(let error):
                    continuation.resume(returning: DebugTestResult(
                        name: "settings.admin.debug.test.reports".localized,
                        passed: false,
                        detail: error.localizedDescription
                    ))
                }
            }
        }
    }

    private func fetchOverridesTest() async -> DebugTestResult {
        await withCheckedContinuation { continuation in
            LocationOverrideManager.shared.fetchOverrides { result in
                switch result {
                case .success:
                    let count = LocationOverrides.byLocationName.count
                    continuation.resume(returning: DebugTestResult(
                        name: "settings.admin.debug.test.overrides".localized,
                        passed: true,
                        detail: "\(count) loaded"
                    ))
                case .failure(let error):
                    continuation.resume(returning: DebugTestResult(
                        name: "settings.admin.debug.test.overrides".localized,
                        passed: false,
                        detail: error.localizedDescription
                    ))
                }
            }
        }
    }
}

private extension String {
    func ifEmpty(_ fallback: String) -> String {
        isEmpty ? fallback : self
    }
}
