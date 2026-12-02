//
//  AuthFlowViews.swift
//  SF POPOS
//
//  Email/password sign-in & sign-up, forgot password, and OAuth — with Password AutoFill–friendly fields.
//

import SwiftUI
import UIKit

// MARK: - Auth flow (full-screen from onboarding / settings — not a partial sheet)

struct AuthFlowSheet: View {
    enum Entry {
        case signIn
        case signUp
    }

    let entry: Entry

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var authManager = AuthManager.shared

    var body: some View {
        NavigationStack {
            EmailPasswordAuthForm(entry: entry)
        }
        .onChange(of: authManager.isAuthenticated) { _, signedIn in
            if signedIn { dismiss() }
        }
    }
}

// MARK: - Shared UI

enum AuthPresentationBridge {
    static func topViewController() -> UIViewController? {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = windowScene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
            return nil
        }
        var top = root
        while let presented = top.presentedViewController {
            top = presented
        }
        return top
    }
}

/// Native provider buttons shared by the login and sign-up forms.
struct AuthSocialBrandedButtons: View {
    let isSignUpWording: Bool
    var showGoogle: Bool = true
    var showApple: Bool = true
    var isDisabled: Bool = false
    let onGoogle: () -> Void
    let onApple: () -> Void

    @ObservedObject private var authManager = AuthManager.shared

    private var isBusy: Bool {
        authManager.isLoading || isDisabled
    }

    var body: some View {
        VStack(spacing: 16) {
            if showGoogle {
                providerButton(
                    title: isSignUpWording ? "auth.sign_up_with_google".localized : "auth.sign_in_with_google".localized,
                    provider: .google,
                    action: onGoogle
                )
                .accessibilityIdentifier("continue-with-google")
            }

            if showApple {
                providerButton(
                    title: isSignUpWording ? "auth.sign_up_with_apple".localized : "auth.login_with_apple".localized,
                    provider: .apple,
                    action: onApple
                )
                .accessibilityIdentifier("continue-with-apple")
            }
        }
    }

    private enum Provider {
        case google
        case apple
    }

    private func providerButton(
        title: String,
        provider: Provider,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                if authManager.isLoading {
                    ProgressView()
                        .tint(.accentColor)
                        .frame(width: 24, height: 24)
                } else {
                    providerIcon(provider)
                }

                Text(title)
                    .font(.body.weight(.semibold))
            }
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 64)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color(.tertiarySystemGroupedBackground))
            )
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color(.separator), lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .opacity(isBusy ? 0.55 : 1)
    }

    @ViewBuilder
    private func providerIcon(_ provider: Provider) -> some View {
        switch provider {
        case .google:
            Image("GoogleG")
                .resizable()
                .scaledToFit()
                .frame(width: 24, height: 24)
        case .apple:
            Image(systemName: "apple.logo")
                .font(.system(size: 22, weight: .medium))
                .frame(width: 24, height: 24)
        }
    }
}

// MARK: - Email auth: photo backdrop + rounded bottom sheet (matches the Expo app's sign-in look)

private struct EmailPasswordAuthForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var authManager = AuthManager.shared
    @FocusState private var focusedField: AuthFormField?

    private enum AuthFormField: Hashable {
        case first, last, email, password, confirm
    }

    @State private var selectedMode: AuthMode
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var showPassword = false
    @State private var selectedLegalURL: URL?
    @State private var showForgotPassword = false
    @State private var localError: String?

    init(entry: AuthFlowSheet.Entry) {
        _selectedMode = State(initialValue: entry == .signIn ? .login : .signup)
    }

    private var isSignUp: Bool { selectedMode == .signup }
    private var isDark: Bool { colorScheme == .dark }
    private var name: String { "\(firstName) \(lastName)".trimmingCharacters(in: .whitespacesAndNewlines) }

    // Palette (mirrors the Expo auth colors)
    private var sheetColor: Color { isDark ? Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255) : .white }
    private var accent: Color { isDark ? .white : .black }
    private var onAccent: Color { isDark ? .black : .white }
    private var fieldFill: Color { Color(red: 120 / 255, green: 120 / 255, blue: 128 / 255).opacity(isDark ? 0.36 : 0.16) }
    private var secondaryText: Color { isDark ? Color(red: 152 / 255, green: 152 / 255, blue: 157 / 255) : Color(red: 107 / 255, green: 114 / 255, blue: 128 / 255) }
    private var separator: Color { isDark ? Color(red: 56 / 255, green: 56 / 255, blue: 58 / 255) : Color(red: 198 / 255, green: 198 / 255, blue: 200 / 255) }

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width >= 700 || proxy.size.width > proxy.size.height
            let totalHeight = proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom
            ZStack(alignment: .bottom) {
                Color(red: 17 / 255, green: 24 / 255, blue: 39 / 255)

                Image(wide ? "LoginHeroLandscape" : "LoginHeroPortrait")
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: totalHeight)
                    .clipped()

                LinearGradient(
                    colors: [.black.opacity(0.55), .black.opacity(0.15), .black.opacity(0.6)],
                    startPoint: .top,
                    endPoint: .bottom
                )

                sheet(maxHeight: totalHeight * 0.78)
            }
            .frame(width: proxy.size.width, height: totalHeight)
            .offset(y: -proxy.safeAreaInsets.top)
        }
        .ignoresSafeArea(.container)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                }
                .accessibilityLabel("button.back".localized)
            }
        }
        .inAppSafariSheet(url: $selectedLegalURL)
        .fullScreenCover(isPresented: $showForgotPassword) {
            ForgotPasswordSheet(initialEmail: email)
        }
        .onChange(of: selectedMode) { _, _ in
            localError = nil
            authManager.errorMessage = nil
            focusedField = nil
        }
        .onAppear { localError = nil }
    }

    // MARK: Sheet

    private func sheet(maxHeight: CGFloat) -> some View {
        let keyboardUp = focusedField != nil
        return ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 6) {
                    Text(isSignUp ? "auth.sign_up".localized : "auth.log_in".localized)
                        .font(.system(size: 24, weight: .heavy))
                        .foregroundStyle(isDark ? .white : .black)
                    HStack(spacing: 4) {
                        Text((isSignUp ? "auth.prompt.has_account" : "auth.prompt.no_account").localized.trimmingCharacters(in: .whitespaces))
                            .foregroundStyle(secondaryText)
                        Button(isSignUp ? "auth.log_in".localized : "auth.sign_up".localized) {
                            selectedMode = isSignUp ? .login : .signup
                        }
                        .fontWeight(.bold)
                        .foregroundStyle(isDark ? .white : .black)
                        .buttonStyle(.plain)
                    }
                    .font(.system(size: 13, weight: .medium))
                }

                if let message = localError ?? authManager.errorMessage {
                    Text(message)
                        .font(.system(size: 14))
                        .foregroundStyle(WelcomeAuthPalette.error)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 12) {
                    if isSignUp {
                        HStack(spacing: 12) {
                            field(.first, icon: nil) {
                                TextField("", text: $firstName, prompt: placeholder("auth.v35.first_name".localized))
                                    .textContentType(.givenName)
                                    .textInputAutocapitalization(.words)
                                    .submitLabel(.next)
                                    .onSubmit { focusedField = .last }
                            }
                            field(.last, icon: nil) {
                                TextField("", text: $lastName, prompt: placeholder("auth.v35.last_name".localized))
                                    .textContentType(.familyName)
                                    .textInputAutocapitalization(.words)
                                    .submitLabel(.next)
                                    .onSubmit { focusedField = .email }
                            }
                        }
                    }

                    field(.email, icon: "envelope") {
                        TextField("", text: $email, prompt: placeholder("auth.forgot_password.enter_email".localized))
                            .textContentType(.emailAddress)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.next)
                            .onSubmit { focusedField = .password }
                    }

                    field(.password, icon: "lock", trailing: AnyView(eyeButton)) {
                        passwordInput($password, title: "auth.password".localized, contentType: isSignUp ? .newPassword : .password)
                            .submitLabel(isSignUp ? .next : .go)
                            .onSubmit { if isSignUp { focusedField = .confirm } else { submit() } }
                    }

                    if isSignUp {
                        field(.confirm, icon: "lock", trailing: AnyView(eyeButton)) {
                            passwordInput($confirmPassword, title: "auth.confirm_password".localized, contentType: .newPassword)
                                .submitLabel(.go)
                                .onSubmit { submit() }
                        }
                    }
                }

                if !isSignUp {
                    HStack {
                        Spacer()
                        Button("auth.forgot_password".localized) { showForgotPassword = true }
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(isDark ? .white : .black)
                    }
                    .padding(.top, -4)
                }

                Button(action: submit) {
                    Group {
                        if authManager.isLoading {
                            ProgressView().tint(onAccent)
                        } else {
                            Text(isSignUp ? "auth.sign_up".localized : "auth.log_in".localized)
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(onAccent)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(accent, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(authManager.isLoading)

                HStack(spacing: 12) {
                    Rectangle().fill(separator).frame(height: 0.5)
                    Text("auth.v35.or_continue".localized)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(secondaryText)
                        .fixedSize()
                    Rectangle().fill(separator).frame(height: 0.5)
                }

                HStack(spacing: 12) {
                    providerButton(title: "Apple", id: "continue-with-apple", action: runAppleSignIn) {
                        Image(systemName: "apple.logo").font(.system(size: 19, weight: .medium))
                    }
                    providerButton(title: "Google", id: "continue-with-google", action: runGoogleSignIn) {
                        Image("GoogleG").resizable().scaledToFit().frame(width: 18, height: 18)
                    }
                }

                legalLine
            }
            .frame(maxWidth: 520)
            .padding(.horizontal, 24)
            .padding(.top, 26)
            .padding(.bottom, keyboardUp ? 20 : 28)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxHeight: maxHeight)
        .fixedSize(horizontal: false, vertical: true)
        .background {
            UnevenRoundedRectangle(
                topLeadingRadius: 34,
                bottomLeadingRadius: keyboardUp ? 34 : 0,
                bottomTrailingRadius: keyboardUp ? 34 : 0,
                topTrailingRadius: 34,
                style: .continuous
            )
            .fill(sheetColor)
            .shadow(color: .black.opacity(0.18), radius: 20, x: 0, y: -8)
            .ignoresSafeArea(.container, edges: .bottom)
        }
        .padding(.bottom, keyboardUp ? 8 : 0)
        .animation(.easeInOut(duration: 0.2), value: keyboardUp)
    }

    // MARK: Pieces

    private func placeholder(_ text: String) -> Text {
        Text(text).foregroundStyle(isDark ? Color.white.opacity(0.7) : Color.black.opacity(0.42))
    }

    private var eyeButton: some View {
        Button {
            showPassword.toggle()
        } label: {
            Image(systemName: showPassword ? "eye.slash" : "eye")
                .font(.system(size: 17))
                .foregroundStyle(secondaryText)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(showPassword ? "Hide password" : "Show password")
    }

    @ViewBuilder
    private func passwordInput(_ text: Binding<String>, title: String, contentType: UITextContentType) -> some View {
        Group {
            if showPassword {
                TextField("", text: text, prompt: placeholder(title))
            } else {
                SecureField("", text: text, prompt: placeholder(title))
            }
        }
        .textContentType(contentType)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
    }

    /// Rounded filled field; goes white/dark with an accent border while focused.
    private func field<Content: View>(
        _ id: AuthFormField,
        icon: String?,
        trailing: AnyView? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let focused = focusedField == id
        return HStack(spacing: 12) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 17))
                    .foregroundStyle(secondaryText)
            }
            content()
                .font(.system(size: 16))
                .focused($focusedField, equals: id)
                .foregroundStyle(isDark ? .white : .black)
            if let trailing { trailing }
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(focused ? sheetColor : fieldFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(focused ? accent : Color.clear, lineWidth: 1.5)
        }
    }

    private func providerButton<Icon: View>(title: String, id: String, action: @escaping () -> Void, @ViewBuilder icon: () -> Icon) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                icon()
                Text(title).font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(isDark ? .white : .black)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(fieldFill, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(authManager.isLoading)
        .opacity(authManager.isLoading ? 0.5 : 1)
        .accessibilityIdentifier(id)
    }

    /// "By continuing, you agree to our Terms of Use and Privacy Policy." with both names tappable.
    private var legalLine: some View {
        var text = AttributedString()
        let parts = "auth.v35.legal".localized.components(separatedBy: "%@")
        func plain(_ value: String) -> AttributedString {
            var piece = AttributedString(value)
            piece.foregroundColor = secondaryText
            return piece
        }
        func link(_ value: String, _ url: URL) -> AttributedString {
            var piece = AttributedString(value)
            piece.link = url
            piece.foregroundColor = isDark ? .white : .black
            piece.underlineStyle = .single
            return piece
        }
        if parts.count == 3 {
            text += plain(parts[0])
            text += link("button.terms_conditions".localized, LegalWebURLs.terms)
            text += plain(parts[1])
            text += link("button.privacy_policy".localized, LegalWebURLs.privacy)
            text += plain(parts[2])
        } else {
            text = plain("auth.legal_note".localized)
        }
        return Text(text)
            .font(.system(size: 12, weight: .semibold))
            .multilineTextAlignment(.center)
            .environment(\.openURL, OpenURLAction { url in
                selectedLegalURL = url
                return .handled
            })
            .padding(.top, 2)
    }

    // MARK: Actions

    private func submit() {
        if isSignUp { submitSignUp() } else { submitSignIn() }
    }

    private func submitSignIn() {
        localError = nil
        authManager.errorMessage = nil
        let e = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !e.isEmpty, !password.isEmpty else {
            localError = "auth.error.fill_fields".localized
            return
        }
        authManager.signInWithEmailPassword(email: e, password: password) { result in
            if case .failure = result { }
        }
    }

    private func submitSignUp() {
        localError = nil
        authManager.errorMessage = nil
        let n = name
        let e = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else {
            localError = "auth.error.name_required".localized
            return
        }
        guard !e.isEmpty else {
            localError = "auth.error.invalid_email".localized
            return
        }
        guard password.count >= 6 else {
            localError = "auth.error.password_length".localized
            return
        }
        guard password == confirmPassword else {
            localError = "auth.error.passwords_not_match".localized
            return
        }

        authManager.registerWithEmail(displayName: n, email: e, password: password) { result in
            if case .failure = result { }
        }
    }

    private func runGoogleSignIn() {
        authManager.errorMessage = nil
        localError = nil
        guard let vc = AuthPresentationBridge.topViewController() else {
            authManager.errorMessage = "auth.error.unavailable".localized
            return
        }
        authManager.signInWithGoogle(presentingViewController: vc) { _ in }
    }

    private func runAppleSignIn() {
        authManager.errorMessage = nil
        localError = nil
        guard let vc = AuthPresentationBridge.topViewController() else {
            authManager.errorMessage = "auth.error.unavailable".localized
            return
        }
        authManager.signInWithApple(presentingViewController: vc) { _ in }
    }
}

// MARK: - Forgot password (native Form, navigation bar and back button)

private struct ForgotPasswordSheet: View {
    var initialEmail: String

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var authManager = AuthManager.shared
    @FocusState private var isEmailFocused: Bool
    @State private var email: String
    @State private var didSend = false
    @State private var localError: String?

    init(initialEmail: String) {
        self.initialEmail = initialEmail
        _email = State(initialValue: initialEmail)
    }

    private var canSend: Bool {
        !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !authManager.isLoading
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: "envelope.fill")
                            .foregroundStyle(.secondary)
                        TextField("auth.forgot_password.enter_email".localized, text: $email)
                            .textContentType(.emailAddress)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($isEmailFocused)
                            .submitLabel(.send)
                            .onSubmit { if canSend { sendReset() } }
                    }
                } header: {
                    Text("auth.your_email".localized)
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("auth.forgot_password.footer".localized)
                        if let localError {
                            Text(localError).foregroundStyle(WelcomeAuthPalette.error)
                        }
                        if didSend {
                            Text("auth.forgot_password.success_message".localized)
                        }
                    }
                }

                Section {
                    Button {
                        sendReset()
                    } label: {
                        HStack {
                            Spacer()
                            if authManager.isLoading {
                                ProgressView()
                            } else {
                                Text("auth.forgot_password.send_link".localized)
                                    .fontWeight(.semibold)
                            }
                            Spacer()
                        }
                    }
                    .disabled(!canSend)
                }
            }
            .navigationTitle("auth.forgot_password.title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .fontWeight(.semibold)
                    }
                    .accessibilityLabel("button.back".localized)
                }
            }
            .onChange(of: email) { _, _ in localError = nil }
            .onAppear { isEmailFocused = true }
        }
    }

    private func sendReset() {
        localError = nil
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            localError = "auth.error.invalid_email".localized
            return
        }
        authManager.sendPasswordReset(email: trimmed) { result in
            switch result {
            case .success:
                didSend = true
            case .failure:
                break
            }
        }
    }
}
