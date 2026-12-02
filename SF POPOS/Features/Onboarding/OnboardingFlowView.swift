//
//  OnboardingFlowView.swift
//  SF POPOS
//
//  First-launch onboarding: welcome → interests → location → "building your plan" →
//  the plan → notifications → account (last). Replaces the old welcome + post-login walkthrough.
//

import CoreLocation
import FirebaseAnalytics
import SwiftUI
import UIKit
import UserNotifications

struct OnboardingFlowView: View {
    enum Step: Int {
        case welcome
        case interests
        case location
        case notifications
        case building
        case plan
        case account
    }

    @ObservedObject private var onboardingManager = OnboardingManager.shared
    @ObservedObject private var authManager = AuthManager.shared
    @StateObject private var locationManager = LocationManager()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step: Step = .welcome
    @State private var isGoingForward = true
    @State private var interests: Set<OnboardingInterest> = []
    @State private var plan = OnboardingPlan(items: [], isNearby: false)
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var selectedURL: URL?
    @State private var authEntry: AuthFlowSheet.Entry = .signUp
    @State private var showAuthSheet = false
    @State private var isLocationRequestPending = false
    @State private var showAddFavoritesAlert = false
    @State private var pendingFavoritesAlert = false

    /// Steps that show the progress bar (everything after the welcome page).
    private var activeProgressSteps: [Step] {
        if interests.isEmpty {
            return [.interests, .location, .notifications, .account]
        } else {
            return [.interests, .location, .notifications, .building, .plan, .account]
        }
    }

    var body: some View {
        ZStack {
            background

            VStack(spacing: 0) {
                if step != .welcome {
                    header
                        .transition(.opacity)
                }

                stepContent
                    .analyticsScreen(name: "onboarding_\(step)", class: "OnboardingFlowView")
                    .id(step)
                    .transition(stepTransition)
            }
        }
        .inAppSafariSheet(url: $selectedURL)
        .fullScreenCover(isPresented: $showAuthSheet) {
            AuthFlowSheet(entry: authEntry)
        }
        .alert("onboarding.plan.favorites_alert.title".localized, isPresented: $showAddFavoritesAlert) {
            Button("onboarding.plan.favorites_alert.add".localized) {
                for item in plan.items {
                    FavoritesManager.shared.addFavorite(item.location)
                }
                finish()
            }
            Button("onboarding.plan.favorites_alert.skip".localized, role: .cancel) {
                finish()
            }
        } message: {
            Text("onboarding.plan.favorites_alert.message".localized)
        }
        .task {
            notificationStatus = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        }
        .onAppear {
            // Already signed in (e.g. returning user) but the flag is still false — don't trap them here.
            if authManager.isAuthenticated { finish() }
        }
        .onChange(of: authManager.isAuthenticated) { _, isSignedIn in
            guard isSignedIn else { return }
            if showAuthSheet {
                pendingFavoritesAlert = !plan.items.isEmpty && !interests.isEmpty
                showAuthSheet = false
                if !pendingFavoritesAlert {
                    finish()
                }
            } else {
                handleAccountCompletion()
            }
        }
        .onChange(of: showAuthSheet) { _, isPresented in
            if !isPresented && pendingFavoritesAlert {
                pendingFavoritesAlert = false
                showAddFavoritesAlert = true
            }
        }
        .onChange(of: locationManager.authorizationStatus) { _, status in
            // Only a response to this page’s explicit request should advance it.
            guard isLocationRequestPending, status != .notDetermined else { return }
            isLocationRequestPending = false
            if step == .location { advance() }
        }
    }

    // MARK: Chrome

    @ViewBuilder
    private var background: some View {
        if step == .welcome {
            Color.black.ignoresSafeArea()
        } else {
            ZStack(alignment: .top) {
                Color(.systemGroupedBackground)
                LinearGradient(
                    colors: [Color.accentColor.opacity(0.22), Color.accentColor.opacity(0)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 360)
            }
            .ignoresSafeArea()
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            Button {
                goBack()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .onboardingGlassSurface(in: Circle(), interactive: true)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .opacity(canGoBack ? 1 : 0)
            .disabled(!canGoBack)
            .accessibilityLabel("button.back".localized)

            HStack(spacing: 6) {
                let currentIdx = activeProgressSteps.firstIndex(of: step) ?? 0
                ForEach(Array(activeProgressSteps.enumerated()), id: \.offset) { index, _ in
                    Capsule()
                        .fill(index <= currentIdx ? Color.accentColor : Color.secondary.opacity(0.25))
                        .frame(height: 5)
                }
            }
            .animation(reduceMotion ? nil : .smooth(duration: 0.35), value: step)
            .accessibilityElement()
            .accessibilityLabel(
                "onboarding.progress".localized(
                    with: (activeProgressSteps.firstIndex(of: step) ?? 0) + 1,
                    activeProgressSteps.count
                )
            )

            // Mirrors the back button so the progress bar stays centered.
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .welcome:
            OnboardingWelcomeStep(
                onContinue: advance,
                onOpenLegal: { selectedURL = $0 }
            )

        case .interests:
            OnboardingInterestsStep(selection: $interests, onContinue: advance)

        case .location:
            OnboardingPermissionStep(
                systemImage: "location.fill",
                title: "onboarding.location.title".localized,
                message: locationMessage,
                privacyNote: "onboarding.location_privacy".localized,
                allowTitle: locationActionTitle,
                allowID: "onboardingAllowLocation",
                onAllow: requestLocation,
                onSkip: advance
            )

        case .notifications:
            OnboardingPermissionStep(
                systemImage: "bell.badge.fill",
                title: "onboarding.notifications.title".localized,
                message: "onboarding.notifications.message".localized,
                privacyNote: "onboarding.notifications_privacy".localized,
                allowTitle: "onboarding.notifications.allow".localized,
                allowID: "onboardingAllowNotifications",
                onAllow: requestNotifications,
                onSkip: advance
            )

        case .building:
            OnboardingBuildingStep(
                usesLocation: isLocationAuthorized,
                spaceCount: OnboardingPlanBuilder.totalSpaceCount,
                prepare: buildPlan,
                onFinished: advance
            )

        case .plan:
            OnboardingPlanStep(plan: plan, onContinue: advance)

        case .account:
            OnboardingAccountStep(
                title: interests.isEmpty ? "onboarding.account.title.general".localized : "onboarding.account.title".localized,
                onApple: runAppleSignIn,
                onGoogle: runGoogleSignIn,
                onEmail: { presentAuth(.signUp) },
                onLogIn: { presentAuth(.signIn) },
                onSkip: handleAccountCompletion,
                onOpenLegal: { selectedURL = $0 }
            )
        }
    }

    private var stepTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return .asymmetric(
            insertion: .move(edge: isGoingForward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: isGoingForward ? .leading : .trailing).combined(with: .opacity)
        )
    }

    // MARK: Navigation

    private var canGoBack: Bool {
        step != .building && step != .welcome
    }

    private func go(to newStep: Step) {
        if newStep != .location { isLocationRequestPending = false }
        isGoingForward = newStep.rawValue > step.rawValue
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.42)) {
            step = newStep
        }
    }

    private func advance() {
        switch step {
        case .welcome:
            go(to: .interests)
        case .interests:
            go(to: .location)
        case .location:
            go(to: notificationStatus == .notDetermined ? .notifications : (interests.isEmpty ? .account : .building))
        case .notifications:
            go(to: interests.isEmpty ? .account : .building)
        case .building:
            go(to: .plan)
        case .plan:
            go(to: .account)
        case .account:
            handleAccountCompletion()
        }
    }

    private func goBack() {
        switch step {
        case .welcome, .building:
            break
        case .interests:
            go(to: .welcome)
        case .location:
            go(to: .interests)
        case .notifications:
            go(to: .location)
        case .plan:
            go(to: notificationStatus == .notDetermined ? .notifications : .location)
        case .account:
            if interests.isEmpty {
                go(to: notificationStatus == .notDetermined ? .notifications : .location)
            } else {
                go(to: .plan)
            }
        }
    }

    private func handleAccountCompletion() {
        if !plan.items.isEmpty && !interests.isEmpty {
            showAddFavoritesAlert = true
        } else {
            finish()
        }
    }

    private func finish() {
        withAnimation(.easeOut(duration: 0.5)) {
            onboardingManager.completeOnboarding()
        }
    }

    // MARK: Location + plan

    private var locationMessage: String {
        switch locationManager.authorizationStatus {
        case .denied:
            return "onboarding.location.denied".localized
        case .restricted:
            return "onboarding.location.restricted".localized
        default:
            return "onboarding.location.message".localized
        }
    }

    private var locationActionTitle: String {
        switch locationManager.authorizationStatus {
        case .notDetermined:
            return "onboarding.location.allow".localized
        case .denied:
            return "onboarding.location.settings".localized
        default:
            return "button.continue".localized
        }
    }

    private var isLocationAuthorized: Bool {
        locationManager.authorizationStatus == .authorizedWhenInUse
            || locationManager.authorizationStatus == .authorizedAlways
    }

    private func requestLocation() {
        switch locationManager.authorizationStatus {
        case .notDetermined:
            guard !isLocationRequestPending else { return }
            isLocationRequestPending = true
            locationManager.requestLocationPermission()
        case .authorizedWhenInUse, .authorizedAlways, .restricted:
            advance()
        case .denied:
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
        @unknown default:
            advance()
        }
    }

    /// Waits briefly for a location fix (when allowed), then ranks the places.
    private func buildPlan() async {
        if isLocationAuthorized {
            if locationManager.location == nil {
                locationManager.requestLocation()
            }
            var waited = 0
            while locationManager.location == nil, waited < 16, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                waited += 1
            }
        }
        plan = OnboardingPlanBuilder.build(userLocation: locationManager.location, interests: interests)
    }

    // MARK: Notifications

    private func requestNotifications() {
        guard notificationStatus == .notDetermined else {
            advance()
            return
        }
        Task {
            let granted = (try? await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .badge, .sound])) ?? false
            if granted {
                UIApplication.shared.registerForRemoteNotifications()
            }
            notificationStatus = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            advance()
        }
    }

    // MARK: Account

    private func presentAuth(_ entry: AuthFlowSheet.Entry) {
        authManager.errorMessage = nil
        authEntry = entry
        showAuthSheet = true
    }

    private func runGoogleSignIn() {
        authManager.errorMessage = nil
        guard let vc = AuthPresentationBridge.topViewController() else {
            authManager.errorMessage = "auth.error.root_view_controller".localized
            return
        }
        authManager.signInWithGoogle(presentingViewController: vc) { _ in }
    }

    private func runAppleSignIn() {
        authManager.errorMessage = nil
        guard let vc = AuthPresentationBridge.topViewController() else {
            authManager.errorMessage = "auth.error.root_view_controller".localized
            return
        }
        authManager.signInWithApple(presentingViewController: vc) { _ in }
    }
}

#Preview("Onboarding flow") {
    OnboardingFlowView()
}
