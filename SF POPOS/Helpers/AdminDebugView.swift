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

private struct DebugTestResult: Identifiable {
    let id = UUID()
    let name: String
    let passed: Bool
    let detail: String
}

struct AdminDebugView: View {
    @ObservedObject private var authManager = AuthManager.shared
    @ObservedObject private var themeManager = ThemeManager.shared
    @ObservedObject private var languageManager = LanguageManager.shared
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    @ObservedObject private var favoritesManager = FavoritesManager.shared
    @ObservedObject private var visitedManager = VisitedManager.shared

    @State private var testResults: [DebugTestResult] = []
    @State private var isRunningTests = false
    @State private var lastTestRun: Date?
    @State private var statusMessage: String?

    @State private var safariURL: URL?
    @State private var showReviewSheet = false
    @State private var showWhatsNew = false
    @State private var showAccount = false
    @State private var showFeedbackForm = false
    @State private var showLocationReport = false
    @State private var showAppUpdatePreview = false
    @State private var appUpdatePreviewInfo: VersionCheckManager.ReturnResult?
    @State private var notificationStatus = "—"
    @State private var showProgressAlertPreview = false
    @State private var progressAlertPreviewProgress = 0.0
    @State private var progressAlertPreviewTask: Task<Void, Never>?

    private var sampleLocation: POPOSLocation? {
        LocationDataManager.shared.allLocations.first
    }

    var body: some View {
        List {
            environmentSection
            authSection
            dataSection
            connectivitySection
            progressAlertsSection
            uiFlowsSection
            navigationSection

            if !testResults.isEmpty {
                testResultsSection
            }
        }
        .navigationTitle("settings.admin.debug".localized)
        .navigationBarTitleDisplayMode(.inline)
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
            ReviewDetailsSheet(rating: 4.4, reviewCount: 46)
        }
        .sheet(isPresented: $showWhatsNew) {
            WhatsNewSheet()
        }
        .sheet(isPresented: $showAccount) {
            AccountView()
        }
        .sheet(isPresented: $showFeedbackForm) {
            FeedbackFormView()
        }
        .sheet(isPresented: $showLocationReport) {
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
        .sheet(isPresented: $showAppUpdatePreview) {
            if let appUpdatePreviewInfo {
                AppUpdateView(
                    appInfo: appUpdatePreviewInfo,
                    forcedUpdate: .constant(false),
                    safariURL: $safariURL
                )
            }
        }
        .onAppear {
            refreshNotificationStatus()
        }
        .onDisappear {
            stopProgressAlertPreview()
        }
    }

    // MARK: - Sections

    private var environmentSection: some View {
        Section {
            debugRow("settings.admin.debug.ios_version".localized, UIDevice.current.systemVersion)
            debugRow("settings.admin.debug.device".localized, UIDevice.current.model)
            debugRow("settings.admin.debug.app_version".localized, appVersionString)
            debugRow("settings.admin.debug.tab_api".localized, tabAPILabel)
            debugRow("settings.admin.debug.presentation_sizing".localized, presentationSizingLabel)
            debugRow("settings.admin.debug.theme".localized, themeManager.selectedTheme)
            debugRow("settings.admin.debug.language".localized, languageManager.currentLanguage)
        } header: {
            Text("settings.admin.debug.section.environment".localized)
                .textCase(nil)
        }
    }

    private var authSection: some View {
        Section {
            debugRow("settings.admin.debug.signed_in".localized, authManager.isAuthenticated ? "Yes" : "No")
            if let email = authManager.user?.email {
                debugRow("settings.admin.debug.email".localized, email)
            }
            if let uid = authManager.user?.uid {
                debugRow("settings.admin.debug.uid".localized, String(uid.prefix(12)) + "…")
            }
            debugRow(
                "settings.admin.debug.providers".localized,
                authManager.orderedLinkedProviderIDs
                    .map { AuthManager.displayTitle(forFirebaseProviderID: $0) }
                    .joined(separator: ", ")
                    .ifEmpty("—")
            )
            debugRow("settings.admin.debug.admin".localized, authManager.isAdmin ? "Yes" : "No")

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
            debugRow("settings.admin.debug.locations".localized, "\(LocationDataManager.shared.allLocations.count)")
            debugRow("settings.admin.debug.favorites".localized, "\(favoritesManager.favoriteIDs.count)")
            debugRow("settings.admin.debug.visited".localized, "\(visitedManager.visitedIDs.count)")
            debugRow("settings.admin.debug.overrides".localized, "\(LocationOverrides.byLocationName.count)")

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

    private var connectivitySection: some View {
        Section {
            debugRow("settings.admin.debug.watch_support".localized, WCSession.isSupported() ? "Yes" : "No")
            if WCSession.isSupported() {
                let session = WCSession.default
                debugRow("settings.admin.debug.watch_paired".localized, session.isPaired ? "Yes" : "No")
                debugRow("settings.admin.debug.watch_installed".localized, session.isWatchAppInstalled ? "Yes" : "No")
                debugRow("settings.admin.debug.watch_reachable".localized, session.isReachable ? "Yes" : "No")
                debugRow("settings.admin.debug.watch_activation".localized, "\(session.activationState.rawValue)")
            }
            debugRow("settings.admin.debug.notifications".localized, notificationStatus)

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
                safariURL = URL(string: "https://snowstudios.app/apps/sf-popos")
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
                showFeedbackForm = true
            } label: {
                Label("settings.admin.debug.feedback_form".localized, systemImage: "text.bubble")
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

    private var navigationSection: some View {
        Section {
            Button {
                NotificationCenter.default.post(name: NSNotification.Name("SwitchToHomeTab"), object: nil)
                statusMessage = "settings.admin.debug.sent_home".localized
            } label: {
                Label("settings.admin.debug.go_home".localized, systemImage: "house")
            }

            Button {
                NotificationCenter.default.post(name: NSNotification.Name("ScrollToTop"), object: nil)
                statusMessage = "settings.admin.debug.sent_scroll_top".localized
            } label: {
                Label("settings.admin.debug.scroll_home_top".localized, systemImage: "arrow.up.to.line")
            }

            Button {
                NotificationCenter.default.post(name: .shortcutMap, object: nil)
                statusMessage = "settings.admin.debug.sent_map".localized
            } label: {
                Label("settings.admin.debug.go_map".localized, systemImage: "map")
            }

            Button {
                NotificationCenter.default.post(name: .shortcutFavorites, object: nil)
                statusMessage = "settings.admin.debug.sent_favorites".localized
            } label: {
                Label("settings.admin.debug.go_favorites".localized, systemImage: "heart")
            }
        } header: {
            Text("settings.admin.debug.section.navigation".localized)
                .textCase(nil)
        } footer: {
            Text("settings.admin.debug.navigation_footer".localized)
        }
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

    @ViewBuilder
    private func debugRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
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
