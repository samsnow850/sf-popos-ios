//
//  OnboardingGlass.swift
//  SF POPOS
//
//  Native Liquid Glass styling for the onboarding flow, with material fallbacks before iOS 26.
//

import SwiftUI

extension View {
    /// Tinted Liquid Glass call-to-action (iOS 26+); bordered-prominent before that.
    @ViewBuilder
    func onboardingPrimaryButtonStyle() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glassProminent)
                .foregroundStyle(Color(uiColor: .systemBackground))
        } else {
            self.buttonStyle(.borderedProminent)
                .foregroundStyle(Color(uiColor: .systemBackground))
        }
    }

    /// Clear Liquid Glass secondary button (iOS 26+); bordered before that.
    @ViewBuilder
    func onboardingSecondaryButtonStyle() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(.bordered)
        }
    }

    /// Liquid Glass surface for non-button chrome (tiles, chips, panels).
    @ViewBuilder
    func onboardingGlassSurface<S: Shape>(
        in shape: S,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(
                interactive ? Glass.regular.tint(tint).interactive() : Glass.regular.tint(tint),
                in: shape
            )
        } else {
            self.background(.regularMaterial, in: shape)
                .background(tint?.opacity(0.18) ?? .clear, in: shape)
        }
    }
}

/// Full-width capsule button used for every primary and secondary action in onboarding.
struct OnboardingCTAButton: View {
    enum Style {
        case primary
        case secondary
    }

    let title: String
    var systemImage: String?
    var style: Style = .primary
    var isLoading = false
    var accessibilityID: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if isLoading {
                    ProgressView()
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .font(.body.weight(.semibold))
                }
                Text(title)
                    .font(.headline)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonBorderShape(.capsule)
        .controlSize(.extraLarge)
        .modifier(OnboardingCTAStyle(style: style))
        .disabled(isLoading)
        .accessibilityIdentifier(accessibilityID ?? "")
    }
}

private struct OnboardingCTAStyle: ViewModifier {
    let style: OnboardingCTAButton.Style

    func body(content: Content) -> some View {
        switch style {
        case .primary:
            content.onboardingPrimaryButtonStyle()
        case .secondary:
            content.onboardingSecondaryButtonStyle()
                .foregroundStyle(.primary)
                .tint(.primary)
        }
    }
}

/// Small underlined text button for tertiary actions ("Not Now", legal links).
struct OnboardingTextButton: View {
    let title: String
    var accessibilityID: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityID ?? "")
    }
}
