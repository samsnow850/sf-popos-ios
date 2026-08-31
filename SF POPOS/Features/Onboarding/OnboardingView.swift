//
//  OnboardingView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import UIKit

// Progress Bar
struct OnboardingProgressBar: View {
    let progress: Double // 0.0 to 1.0
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Only show background if there's progress
                if progress > 0 {
                    Rectangle()
                        .fill(Color(.systemGray5).opacity(0.3))
                        .frame(height: 4)
                        .cornerRadius(2)
                    
                    Rectangle()
                        .fill(Color.accentColor)
                        .frame(width: geometry.size.width * progress, height: 4)
                        .cornerRadius(2)
                        .animation(.easeInOut(duration: 0.3), value: progress)
                }
            }
        }
        .frame(width: 120, height: 4)
    }
}

// Onboarding View
struct OnboardingView: View {
    /// Use `ObservedObject` for shared singletons so SwiftUI reliably refreshes when auth completes from the full-screen auth flow.
    @ObservedObject private var onboardingManager = OnboardingManager.shared
    @ObservedObject private var authManager = AuthManager.shared

    @State private var backgroundImage: UIImage?
    @State private var selectedURL: URL?
    @State private var showAuthSheet = false
    @State private var authSheetEntry: AuthFlowSheet.Entry = .signUp
    /// Fixed width for welcome “Create an account” / “Skip” (not full screen width).
    private let welcomeActionButtonWidth: CGFloat = 260

    var body: some View {
        ZStack {
            if let backgroundImage = backgroundImage {
                Image(uiImage: backgroundImage)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .overlay(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color.black.opacity(0.3),
                                Color.black.opacity(0.1)
                            ]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            } else {
                Color.black
                    .ignoresSafeArea()
            }

            VStack(spacing: 0) {
                // Title + subtitle (match Android: system sans 40pt bold / 17pt body)
                VStack(spacing: 16) {
                    Text("app.title".localized)
                        .font(.system(size: 40, weight: .bold))
                        .foregroundColor(.white)
                        .shadow(color: Color.black.opacity(0.5), radius: 10, x: 0, y: 5)

                    Text("onboarding.subtitle".localized)
                        .font(.system(size: 17, weight: .regular))
                        .foregroundColor(.white.opacity(0.95))
                        .multilineTextAlignment(.center)
                        .shadow(color: Color.black.opacity(0.3), radius: 5, x: 0, y: 2)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 32)
                .padding(.top, 24)

                Spacer()

                // Bottom section with login text and buttons
                VStack(spacing: 16) {
                    Text("onboarding.login_prompt".localized)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundColor(.white.opacity(0.9))
                        .multilineTextAlignment(.center)
                        .shadow(color: Color.black.opacity(0.3), radius: 5, x: 0, y: 2)

                    // Create account + Skip (fixed width, centered — not full-bleed)
                    HStack {
                        Spacer(minLength: 0)
                        VStack(spacing: 12) {
                            Button {
                                authSheetEntry = .signUp
                                showAuthSheet = true
                            } label: {
                                Text("auth.create_account".localized)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(width: welcomeActionButtonWidth, height: 48)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(Color.accentColor.opacity(0.95))
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(authManager.isLoading)
                            .opacity(authManager.isLoading ? 0.6 : 1.0)

                            Button(action: {
                                completeOnboarding()
                            }) {
                                Text("button.skip".localized)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.white.opacity(0.9))
                                    .frame(width: welcomeActionButtonWidth, height: 44)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(Color.black.opacity(0.4))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 8)
                                                    .stroke(Color.white.opacity(0.2), lineWidth: 1)
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(authManager.isLoading)
                            .opacity(authManager.isLoading ? 0.6 : 1.0)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)

                    HStack(spacing: 8) {
                        Button {
                            openURL(LegalWebURLs.privacy, selectedURL: $selectedURL)
                        } label: {
                            Text("button.privacy_policy".localized)
                                .font(.system(size: 12, weight: .regular))
                                .foregroundColor(.white.opacity(0.8))
                                .underline()
                        }

                        Text("•")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.8))

                        Button {
                            openURL(LegalWebURLs.terms, selectedURL: $selectedURL)
                        } label: {
                            Text("button.terms_conditions".localized)
                                .font(.system(size: 12, weight: .regular))
                                .foregroundColor(.white.opacity(0.8))
                                .underline()
                        }
                    }
                    .padding(.top, 8)

                    // Disclaimer: independent app, not a government / City of San Francisco product.
                    Text("welcome.not_affiliated".localized)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(.white.opacity(0.65))
                        .multilineTextAlignment(.center)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 6)
                        .padding(.horizontal, 24)
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 50)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .inAppSafariSheet(url: $selectedURL)
        .fullScreenCover(isPresented: $showAuthSheet) {
            AuthFlowSheet(entry: authSheetEntry)
        }
        .onAppear {
            loadBackgroundImage()

            // Already signed in (e.g. returning user) but onboarding flag still false — don’t trap them on welcome.
            if authManager.isAuthenticated {
                completeOnboarding()
            }
        }
        .onChange(of: authManager.isAuthenticated) { _, newValue in
            if newValue {
                showAuthSheet = false
                completeOnboarding()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("AuthStateChanged"))) { _ in
            if authManager.isAuthenticated {
                showAuthSheet = false
                completeOnboarding()
            }
        }
    }
    
    private func loadBackgroundImage() {
        let base = "golden-gate-bridge"
        let extensions = ["avif", "jpeg"]
        for ext in extensions {
            if let path = Bundle.main.path(forResource: base, ofType: ext, inDirectory: "assets"),
               let img = UIImage(contentsOfFile: path) {
                backgroundImage = img
                return
            }
            if let path = Bundle.main.path(forResource: base, ofType: ext),
               let img = UIImage(contentsOfFile: path) {
                backgroundImage = img
                return
            }
            if let url = Bundle.main.url(forResource: base, withExtension: ext, subdirectory: "assets"),
               let data = try? Data(contentsOf: url),
               let img = UIImage(data: data) {
                backgroundImage = img
                return
            }
            if let url = Bundle.main.url(forResource: base, withExtension: ext),
               let data = try? Data(contentsOf: url),
               let img = UIImage(data: data) {
                backgroundImage = img
                return
            }
        }
    }
    
    
    private func completeOnboarding() {
        withAnimation(.easeOut(duration: 0.5)) {
            onboardingManager.completeOnboarding()
        }
    }
}
