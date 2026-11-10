//
//  OnboardingSteps.swift
//  SF POPOS
//
//  The individual screens of the onboarding flow after the welcome page.
//

import SwiftUI
import UIKit

// MARK: - Shared layout

/// Title + subtitle + scrolling content with a footer pinned to the bottom.
private struct OnboardingStepLayout<Content: View, Footer: View>: View {
    let title: String
    var subtitle: String?
    /// Vertically centers title + content in the space above the footer (used when there is little content).
    var centersContent = false
    @ViewBuilder let content: () -> Content
    @ViewBuilder let footer: () -> Footer

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 28) {
                        VStack(spacing: 10) {
                            Text(title)
                                .font(.system(size: 30, weight: .bold, design: .rounded))
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)

                            if let subtitle {
                                Text(subtitle)
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.horizontal, 4)

                        content()
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                    .frame(maxWidth: 560)
                    .frame(
                        maxWidth: .infinity,
                        minHeight: centersContent ? proxy.size.height : nil,
                        alignment: centersContent ? .center : .top
                    )
                }
                .scrollBounceBehavior(.basedOnSize)
            }

            VStack(spacing: 4) {
                footer()
            }
            .frame(maxWidth: 420)
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - Interests

struct OnboardingInterestsStep: View {
    @Binding var selection: Set<OnboardingInterest>
    let onContinue: () -> Void

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        OnboardingStepLayout(
            title: "onboarding.interests.title".localized,
            subtitle: "onboarding.interests.subtitle".localized
        ) {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(OnboardingInterest.allCases) { interest in
                    tile(for: interest)
                }
            }
        } footer: {
            OnboardingCTAButton(
                title: selection.isEmpty ? "onboarding.interests.skip".localized : "button.continue".localized,
                accessibilityID: "onboardingContinue",
                action: onContinue
            )
        }
    }

    private func tile(for interest: OnboardingInterest) -> some View {
        let isSelected = selection.contains(interest)
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)

        return Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(.snappy(duration: 0.25)) {
                if isSelected {
                    selection.remove(interest)
                } else {
                    selection.insert(interest)
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Image(systemName: interest.systemImage)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(isSelected ? Color(uiColor: .systemBackground) : Color.accentColor)
                        .frame(height: 28)
                    Spacer()
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? Color(uiColor: .systemBackground) : Color.secondary.opacity(0.5))
                }

                Text(interest.titleKey.localized)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isSelected ? Color(uiColor: .systemBackground) : Color.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .onboardingGlassSurface(in: shape, tint: isSelected ? .accentColor : nil, interactive: true)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Permission (location / notifications)

struct OnboardingPermissionStep: View {
    let systemImage: String
    let title: String
    let message: String
    let privacyNote: String
    let allowTitle: String
    let allowID: String
    let onAllow: () -> Void
    let onSkip: () -> Void

    var body: some View {
        OnboardingStepLayout(title: title, subtitle: message) {
            VStack(spacing: 28) {
                Image(systemName: systemImage)
                    .font(.system(size: 56, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .symbolRenderingMode(.hierarchical)
                    .frame(width: 148, height: 148)
                    .onboardingGlassSurface(in: Circle())
                    .padding(.top, 12)
                    .accessibilityHidden(true)

                Label {
                    Text(privacyNote)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "lock.fill")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .labelStyle(.titleAndIcon)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 8)
            }
        } footer: {
            OnboardingCTAButton(title: allowTitle, accessibilityID: allowID, action: onAllow)
            OnboardingTextButton(
                title: "onboarding.not_now".localized,
                accessibilityID: "onboardingNotNow",
                action: onSkip
            )
        }
    }
}

// MARK: - Building the plan

struct OnboardingBuildingStep: View {
    let usesLocation: Bool
    let spaceCount: Int
    /// Runs while the last row spins (waits for a location fix, then ranks the places).
    let prepare: () async -> Void
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var completedRows = 0

    private var rows: [String] {
        [
            (usesLocation ? "onboarding.building.step.locate" : "onboarding.building.step.city").localized,
            "onboarding.building.step.scan".localized(with: spaceCount),
            "onboarding.building.step.match".localized,
            "onboarding.building.step.rank".localized
        ]
    }

    var body: some View {
        VStack(spacing: 36) {
            Spacer(minLength: 0)

            radar

            VStack(spacing: 22) {
                Text("onboarding.building.title".localized)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: 16) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, text in
                        row(text, index: index)
                    }
                }
                .padding(22)
                .frame(maxWidth: 360, alignment: .leading)
                .onboardingGlassSurface(in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            }

            Spacer(minLength: 0)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
        .task { await run() }
    }

    private var radar: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<3, id: \.self) { ring in
                    let phase = reduceMotion ? 0.5 : ((t / 2.4) + Double(ring) / 3).truncatingRemainder(dividingBy: 1)
                    Circle()
                        .stroke(Color.accentColor.opacity(0.35 * (1 - phase)), lineWidth: 2)
                        .frame(width: 96 + 120 * phase, height: 96 + 120 * phase)
                }

                Image(systemName: usesLocation ? "location.fill" : "mappin.and.ellipse")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 96, height: 96)
                    .onboardingGlassSurface(in: Circle())
            }
            .frame(width: 216, height: 216)
        }
        .accessibilityHidden(true)
    }

    private func row(_ text: String, index: Int) -> some View {
        let isDone = index < completedRows
        let isActive = index == completedRows

        return HStack(spacing: 14) {
            ZStack {
                if isDone {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Color.accentColor)
                        .transition(.scale.combined(with: .opacity))
                } else if isActive {
                    ProgressView()
                } else {
                    Image(systemName: "circle")
                        .font(.title3)
                        .foregroundStyle(Color.secondary.opacity(0.35))
                }
            }
            .frame(width: 26, height: 26)

            Text(text)
                .font(.body.weight(isActive ? .semibold : .regular))
                .foregroundStyle(isDone || isActive ? Color.primary : Color.secondary)
        }
        .animation(.snappy(duration: 0.3), value: completedRows)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isDone ? "✓" : "")
    }

    private func run() async {
        let pause: Duration = .milliseconds(reduceMotion ? 250 : 800)
        for index in rows.indices {
            if index == rows.count - 1 {
                async let minimum: Void = { try? await Task.sleep(for: pause) }()
                await prepare()
                await minimum
            } else {
                try? await Task.sleep(for: pause)
            }
            if Task.isCancelled { return }
            completedRows = index + 1
        }
        try? await Task.sleep(for: .milliseconds(500))
        if Task.isCancelled { return }
        onFinished()
    }
}

// MARK: - The plan

struct OnboardingPlanStep: View {
    let plan: OnboardingPlan
    let onContinue: () -> Void

    var body: some View {
        OnboardingStepLayout(
            title: "onboarding.plan.title".localized,
            subtitle: (plan.isNearby ? "onboarding.plan.subtitle.near" : "onboarding.plan.subtitle.city").localized
        ) {
            VStack(spacing: 12) {
                ForEach(Array(plan.items.enumerated()), id: \.element.id) { index, item in
                    OnboardingPlanCard(item: item, index: index)
                }
            }
        } footer: {
            OnboardingCTAButton(
                title: "button.continue".localized,
                accessibilityID: "onboardingContinue",
                action: onContinue
            )
        }
    }
}

private struct OnboardingPlanCard: View {
    let item: OnboardingPlanItem
    let index: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    private var imageRequest: POPOSImageRequest {
        POPOSImageRequest.card(for: item.location)
    }

    var body: some View {
        HStack(spacing: 14) {
            thumbnail
                .frame(width: 84, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            VStack(alignment: .leading, spacing: 6) {
                Text(item.location.localizedName)
                    .font(.headline)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    if let meters = item.distanceMeters {
                        Text("onboarding.plan.away".localized(with: formatDistance(meters)))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                    if item.isOpenNow {
                        Text("onboarding.plan.open_now".localized)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.green)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.green.opacity(0.15), in: Capsule())
                    }
                }

                if !item.matchedInterests.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(item.matchedInterests.prefix(2)) { interest in
                            Label(interest.titleKey.localized, systemImage: interest.systemImage)
                                .labelStyle(.titleAndIcon)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared || reduceMotion ? 0 : 18)
        .onAppear {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.5).delay(0.1 + Double(index) * 0.12)) {
                appeared = true
            }
        }
    }

    @ViewBuilder
    private var thumbnail: some View {
        if imageRequest.isEmpty {
            ZStack {
                LinearGradient(
                    colors: [Color.accentColor.opacity(0.22), Color.accentColor.opacity(0.08)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Image(systemName: "leaf.fill")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
            }
        } else {
            POPOSPhotoView(
                request: imageRequest,
                placeholderIconSize: 24,
                showsPlaceholderSubtitle: false
            )
        }
    }
}

// MARK: - Account (last)

struct OnboardingAccountStep: View {
    var title: String = "onboarding.account.title".localized
    let onApple: () -> Void
    let onGoogle: () -> Void
    let onEmail: () -> Void
    let onLogIn: () -> Void
    let onSkip: () -> Void
    let onOpenLegal: (URL) -> Void

    @ObservedObject private var authManager = AuthManager.shared
    @State private var showSkipAlert = false

    var body: some View {
        // Title and artwork sit in the middle; every action is grouped at the bottom, in thumb reach.
        OnboardingStepLayout(
            title: title,
            subtitle: "onboarding.account.message".localized,
            centersContent: true
        ) {
            Image(systemName: "person.crop.circle.badge.checkmark")
                .font(.system(size: 56, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .symbolRenderingMode(.hierarchical)
                .frame(width: 148, height: 148)
                .onboardingGlassSurface(in: Circle())
                .padding(.top, 4)
                .accessibilityHidden(true)
        } footer: {
            if let error = authManager.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(WelcomeAuthPalette.error)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 6)
            }

            VStack(spacing: 12) {
                OnboardingCTAButton(
                    title: "onboarding.continue_apple".localized,
                    systemImage: "apple.logo",
                    style: .secondary,
                    isLoading: authManager.isLoading,
                    accessibilityID: "continue-with-apple",
                    action: onApple
                )

                googleButton

                OnboardingCTAButton(
                    title: "onboarding.account.email".localized,
                    systemImage: "envelope.fill",
                    style: .secondary,
                    accessibilityID: "onboardingEmail",
                    action: onEmail
                )
                .disabled(authManager.isLoading)
            }

            HStack(spacing: 4) {
                Text("auth.prompt.has_account".localized.trimmingCharacters(in: .whitespaces))
                    .foregroundStyle(.secondary)
                Button("auth.log_in".localized, action: onLogIn)
                    .fontWeight(.semibold)
                    .disabled(authManager.isLoading)
            }
            .font(.subheadline)
            .padding(.top, 10)

            OnboardingTextButton(
                title: "onboarding.account.skip".localized,
                accessibilityID: "onboardingSkipAccount"
            ) {
                showSkipAlert = true
            }

            HStack(spacing: 8) {
                Button("button.privacy_policy".localized) { onOpenLegal(LegalWebURLs.privacy) }
                Text("•")
                Button("button.terms_conditions".localized) { onOpenLegal(LegalWebURLs.terms) }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .neutralAlerts { host in
            host
                .alert("onboarding.account.skip_alert.title".localized, isPresented: $showSkipAlert) {
                    Button("button.back".localized, role: .cancel) {}
                    Button("button.continue".localized, action: onSkip)
                } message: {
                    Text("onboarding.account.skip_alert.message".localized)
                }
        }
    }

    private var googleButton: some View {
        Button(action: onGoogle) {
            HStack(spacing: 10) {
                Image("GoogleG")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 20, height: 20)
                Text("onboarding.continue_google".localized)
                    .font(.headline)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonBorderShape(.capsule)
        .controlSize(.extraLarge)
        .onboardingSecondaryButtonStyle()
        .foregroundStyle(.primary)
        .tint(.primary)
        .disabled(authManager.isLoading)
        .accessibilityIdentifier("continue-with-google")
    }
}
