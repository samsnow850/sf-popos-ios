//
//  WelcomeAuthDesign.swift
//  SF POPOS
//
//  Shared welcome / auth styling (tabs, palette, continue button, input shells, or divider).
//

import SwiftUI

// MARK: - Mode

enum AuthMode: String, CaseIterable, Hashable {
    case login
    case signup

    var tabTitle: String {
        switch self {
        case .login: return "auth.log_in".localized
        case .signup: return "auth.sign_up".localized
        }
    }
}

// MARK: - Palette

enum WelcomeAuthPalette {
    static let accent = Color.accentColor
    static let error = Color(red: 229 / 255, green: 115 / 255, blue: 115 / 255)
    static let subtleError = Color(red: 185 / 255, green: 113 / 255, blue: 113 / 255)

    /// Placeholder text inside bordered fields: strong contrast on the auth card in dark mode.
    static func fieldPlaceholderStyle(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color.white.opacity(0.7) : Color.primary.opacity(0.42)
    }
}

// MARK: - Underline tabs (`selection` drives one screen — no separate navigation for mode)

struct WelcomeAuthUnderlineTabs: View {
    @Binding var selection: AuthMode

    var body: some View {
        HStack(spacing: 0) {
            tabButton(.login)
            tabButton(.signup)
        }
    }

    private func tabButton(_ mode: AuthMode) -> some View {
        Button {
            selection = mode
        } label: {
            VStack(spacing: 8) {
                Text(mode.tabTitle)
                    .font(.title3.weight(selection == mode ? .semibold : .regular))
                    .foregroundStyle(selection == mode ? WelcomeAuthPalette.accent : Color.secondary)
                RoundedRectangle(cornerRadius: 2)
                    .fill(selection == mode ? WelcomeAuthPalette.accent : Color.clear)
                    .frame(height: 3)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Continue button

struct WelcomeAuthContinueButton: View {
    let title: String
    let isEnabled: Bool
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if isLoading {
                    ProgressView()
                        .tint(Color(uiColor: .systemBackground))
                } else {
                    Text(title)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(Color(uiColor: .systemBackground))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isEnabled ? WelcomeAuthPalette.accent : WelcomeAuthPalette.accent.opacity(0.35))
            )
        }
        .disabled(!isEnabled || isLoading)
        .buttonStyle(.plain)
    }
}

// MARK: - Outlined input shell

struct WelcomeAuthInputShell<Content: View>: View {
    let label: String
    var isError: Bool = false
    var isFocused: Bool
    @ViewBuilder let content: () -> Content

    private var borderColor: Color {
        if isError { return WelcomeAuthPalette.error }
        return isFocused ? WelcomeAuthPalette.accent : Color(.separator)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
            HStack(spacing: 10) {
                content()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(borderColor, lineWidth: 1)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(.tertiarySystemGroupedBackground)))
            )
        }
    }
}

// MARK: - “Or” rule (no long dash run — avoids ambiguous shapes)

struct WelcomeAuthOrRule: View {
    var body: some View {
        HStack(spacing: 12) {
            ruleLine
            Text("auth.or".localized)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
            ruleLine
        }
        .padding(.vertical, 6)
    }

    private var ruleLine: some View {
        Rectangle()
            .fill(Color(.separator))
            .frame(height: 1)
    }
}
