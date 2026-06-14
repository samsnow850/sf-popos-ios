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
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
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

/// OAuth row: **light** system appearance → dark-style artwork; **dark** appearance → light/white artwork. Login uses Continue / Sign in assets; sign-up uses dedicated sign-up artwork when bundled.
struct AuthSocialBrandedButtons: View {
    let isSignUpWording: Bool
    var showGoogle: Bool = true
    var showApple: Bool = true
    var isDisabled: Bool = false
    let onGoogle: () -> Void
    let onApple: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var authManager = AuthManager.shared
    @State private var googleImage: UIImage?
    @State private var appleImage: UIImage?

    var body: some View {
        VStack(spacing: 12) {
            if showGoogle {
                HStack {
                    Spacer(minLength: 0)
                    Button(action: onGoogle) {
                        Group {
                            if let img = googleImage {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(height: 48)
                            } else {
                                Text(isSignUpWording ? "auth.sign_up_with_google".localized : "onboarding.continue_google".localized)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(.primary)
                                    .frame(width: 220, height: 48)
                                    .background(Color(.secondarySystemFill))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(authManager.isLoading || isDisabled)
                    .opacity((authManager.isLoading || isDisabled) ? 0.55 : 1)
                    Spacer(minLength: 0)
                }
            }
            if showApple {
                HStack {
                    Spacer(minLength: 0)
                    Button(action: onApple) {
                        Group {
                            if let img = appleImage {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(height: 48)
                            } else {
                                Text(isSignUpWording ? "auth.sign_up_with_apple".localized : "auth.login_with_apple".localized)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .frame(width: 180, height: 48)
                                    .background(Color(.secondarySystemFill))
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(authManager.isLoading || isDisabled)
                    .opacity((authManager.isLoading || isDisabled) ? 0.55 : 1)
                    Spacer(minLength: 0)
                }
            }
        }
        .onAppear {
            refreshGoogleArt()
            refreshAppleArt()
        }
        .onChange(of: colorScheme) { _, _ in
            refreshGoogleArt()
            refreshAppleArt()
        }
        .onChange(of: isSignUpWording) { _, _ in
            refreshGoogleArt()
            refreshAppleArt()
        }
    }

    private func refreshGoogleArt() {
        googleImage = SignInBrandImage.loadAuthSheetGoogle(
            isSignUp: isSignUpWording,
            colorSchemeIsDark: colorScheme == .dark
        )
    }

    private func refreshAppleArt() {
        appleImage = SignInBrandImage.loadAuthSheetApple(
            isSignUp: isSignUpWording,
            colorSchemeIsDark: colorScheme == .dark
        )
    }
}

// MARK: - Email auth (one screen: `selectedMode` switches Log in / Sign up — no stack pushes)

private struct EmailPasswordAuthForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var authManager = AuthManager.shared
    @FocusState private var focusedField: AuthFormField?

    private enum AuthFormField: Hashable {
        case name, email, password, confirm
    }

    @State private var selectedMode: AuthMode
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var showPassword = false
    @State private var showConfirmPassword = false
    @State private var showForgotPassword = false
    @State private var localError: String?

    init(entry: AuthFlowSheet.Entry) {
        _selectedMode = State(initialValue: entry == .signIn ? .login : .signup)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Color(.secondarySystemFill)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("button.back".localized)
                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)

                VStack(spacing: 6) {
                    Text("app.title".localized)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.center)
                    Text("auth.welcome_back".localized)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 12)
                .padding(.bottom, 20)

                VStack(alignment: .leading, spacing: 16) {
                    WelcomeAuthUnderlineTabs(selection: $selectedMode)

                    if let msg = localError ?? authManager.errorMessage {
                        Text(msg)
                            .font(.subheadline)
                            .foregroundStyle(WelcomeAuthPalette.error)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if selectedMode == .signup {
                        WelcomeAuthInputShell(
                            label: "auth.name".localized,
                            isError: false,
                            isFocused: focusedField == .name
                        ) {
                            Image(systemName: "person.fill")
                                .foregroundStyle(.secondary)
                                .font(.system(size: 16))
                            TextField("", text: $name, prompt: Text("auth.name".localized).foregroundStyle(WelcomeAuthPalette.fieldPlaceholderStyle(for: colorScheme)))
                                .textContentType(.name)
                                .focused($focusedField, equals: .name)
                                .submitLabel(.next)
                                .font(.body)
                                .onSubmit { focusedField = .email }
                        }
                    }

                    WelcomeAuthInputShell(
                        label: "auth.your_email".localized,
                        isError: false,
                        isFocused: focusedField == .email
                    ) {
                        Image(systemName: "envelope.fill")
                            .foregroundStyle(.secondary)
                            .font(.system(size: 16))
                        TextField("", text: $email, prompt: Text("auth.email".localized).foregroundStyle(WelcomeAuthPalette.fieldPlaceholderStyle(for: colorScheme)))
                            .textContentType(.emailAddress)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($focusedField, equals: .email)
                            .submitLabel(.next)
                            .font(.body)
                            .onSubmit { focusedField = .password }
                    }

                    WelcomeAuthInputShell(
                        label: "auth.password".localized,
                        isError: false,
                        isFocused: focusedField == .password
                    ) {
                        Image(systemName: "lock.fill")
                            .foregroundStyle(.secondary)
                            .font(.system(size: 16))
                        Group {
                            if showPassword {
                                TextField("", text: $password, prompt: Text("auth.password".localized).foregroundStyle(WelcomeAuthPalette.fieldPlaceholderStyle(for: colorScheme)))
                                    .textContentType(selectedMode == .signup ? .newPassword : .password)
                            } else {
                                SecureField("", text: $password, prompt: Text("auth.password".localized).foregroundStyle(WelcomeAuthPalette.fieldPlaceholderStyle(for: colorScheme)))
                                    .textContentType(selectedMode == .signup ? .newPassword : .password)
                            }
                        }
                        .focused($focusedField, equals: .password)
                        .submitLabel(selectedMode == .signup ? .next : .go)
                        .font(.body)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit {
                            if selectedMode == .signup {
                                focusedField = .confirm
                            } else {
                                submitSignIn()
                            }
                        }
                        Button {
                            showPassword.toggle()
                        } label: {
                            Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                                .foregroundStyle(.secondary)
                                .font(.system(size: 16))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(showPassword ? "Hide password" : "Show password")
                    }

                    if selectedMode == .login {
                        HStack(alignment: .top) {
                            Text(" ")
                                .font(.caption)
                                .foregroundStyle(WelcomeAuthPalette.subtleError)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button("auth.forgot_password".localized) {
                                showForgotPassword = true
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WelcomeAuthPalette.accent)
                        }
                        .padding(.top, -4)
                    }

                    if selectedMode == .signup {
                        WelcomeAuthInputShell(
                            label: "auth.confirm_password".localized,
                            isError: false,
                            isFocused: focusedField == .confirm
                        ) {
                            Image(systemName: "lock.fill")
                                .foregroundStyle(.secondary)
                                .font(.system(size: 16))
                            Group {
                                if showConfirmPassword {
                                    TextField("", text: $confirmPassword, prompt: Text("auth.confirm_password".localized).foregroundStyle(WelcomeAuthPalette.fieldPlaceholderStyle(for: colorScheme)))
                                        .textContentType(.newPassword)
                                } else {
                                    SecureField("", text: $confirmPassword, prompt: Text("auth.confirm_password".localized).foregroundStyle(WelcomeAuthPalette.fieldPlaceholderStyle(for: colorScheme)))
                                        .textContentType(.newPassword)
                                }
                            }
                            .focused($focusedField, equals: .confirm)
                            .submitLabel(.go)
                            .font(.body)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .onSubmit { submitSignUp() }
                            Button {
                                showConfirmPassword.toggle()
                            } label: {
                                Image(systemName: showConfirmPassword ? "eye.slash.fill" : "eye.fill")
                                    .foregroundStyle(.secondary)
                                    .font(.system(size: 16))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    WelcomeAuthContinueButton(
                        title: "auth.continue".localized,
                        isEnabled: continueEnabled,
                        isLoading: authManager.isLoading
                    ) {
                        if selectedMode == .login {
                            submitSignIn()
                        } else {
                            submitSignUp()
                        }
                    }
                    .padding(.top, 4)

                    WelcomeAuthOrRule()

                    AuthSocialBrandedButtons(isSignUpWording: selectedMode == .signup) {
                        runGoogleSignIn()
                    } onApple: {
                        runAppleSignIn()
                    }
                }
                .padding(22)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color(.systemBackground))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(
                                    colorScheme == .dark ? Color.white.opacity(0.14) : Color.clear,
                                    lineWidth: 1
                                )
                        )
                        .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 6)
                )

                HStack(spacing: 0) {
                    Text(selectedMode == .login ? "auth.prompt.no_account".localized : "auth.prompt.has_account".localized)
                        .font(.body)
                        .foregroundStyle(.secondary)
                    Button(selectedMode == .login ? "auth.sign_up".localized : "auth.log_in".localized) {
                        selectedMode = selectedMode == .login ? .signup : .login
                    }
                    .font(.body.weight(.bold))
                    .foregroundStyle(WelcomeAuthPalette.accent)
                    .buttonStyle(.plain)
                }
                .padding(.top, 22)
                .padding(.bottom, 28)

                Spacer(minLength: 8)
            }
            .padding(.horizontal, 20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationBarHidden(true)
        .fullScreenCover(isPresented: $showForgotPassword) {
            ForgotPasswordSheet(initialEmail: email)
        }
        .onChange(of: selectedMode) { _, _ in
            localError = nil
            authManager.errorMessage = nil
            focusedField = nil
        }
        .onAppear {
            localError = nil
        }
    }

    private var continueEnabled: Bool {
        switch selectedMode {
        case .login:
            return !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !password.isEmpty
        case .signup:
            let e = email.trimmingCharacters(in: .whitespacesAndNewlines)
            let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
            return !n.isEmpty && !e.isEmpty && password.count >= 6 && password == confirmPassword
        }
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
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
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
            authManager.errorMessage = "auth.error.root_view_controller".localized
            return
        }
        authManager.signInWithGoogle(presentingViewController: vc) { _ in }
    }

    private func runAppleSignIn() {
        authManager.errorMessage = nil
        localError = nil
        guard let vc = AuthPresentationBridge.topViewController() else {
            authManager.errorMessage = "auth.error.root_view_controller".localized
            return
        }
        authManager.signInWithApple(presentingViewController: vc) { _ in }
    }
}

// MARK: - Forgot password

private struct ForgotPasswordSheet: View {
    var initialEmail: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var authManager = AuthManager.shared
    @FocusState private var isEmailFocused: Bool
    @State private var email: String
    @State private var didSend = false
    @State private var localError: String?

    init(initialEmail: String) {
        self.initialEmail = initialEmail
        _email = State(initialValue: initialEmail)
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .topLeading) {
                Color(.systemBackground)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(.primary)
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(Color(.secondarySystemFill)))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 8)

                        Text("auth.forgot_password.title".localized)
                            .font(.title.bold())
                            .foregroundStyle(.primary)
                            .padding(.top, 28)

                        Text("auth.forgot_password.footer".localized)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .padding(.top, 10)

                        WelcomeAuthInputShell(
                            label: "auth.your_email".localized,
                            isError: localError != nil,
                            isFocused: isEmailFocused
                        ) {
                            Image(systemName: "envelope.fill")
                                .foregroundStyle(.secondary)
                                .font(.system(size: 16))
                            TextField("", text: $email, prompt: Text("auth.forgot_password.enter_email".localized).foregroundStyle(WelcomeAuthPalette.fieldPlaceholderStyle(for: colorScheme)))
                                .textContentType(.emailAddress)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .focused($isEmailFocused)
                                .submitLabel(.send)
                                .font(.body)
                                .onSubmit {
                                    if !email.isEmpty { sendReset() }
                                }
                        }
                        .padding(.top, 32)
                        .onChange(of: email) { _, _ in
                            localError = nil
                        }

                        if let msg = localError {
                            Text(msg)
                                .font(.caption)
                                .foregroundStyle(WelcomeAuthPalette.error)
                                .padding(.top, 8)
                        }

                        if didSend {
                            Text("auth.forgot_password.success_message".localized)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding(.top, 8)
                        }

                        WelcomeAuthContinueButton(
                            title: "auth.forgot_password.send_link".localized,
                            isEnabled: !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                            isLoading: authManager.isLoading
                        ) {
                            sendReset()
                        }
                        .padding(.top, 28)
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 40)
                }
            }
            .navigationBarHidden(true)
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
