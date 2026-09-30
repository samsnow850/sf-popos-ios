//
//  OnboardingWelcomeStep.swift
//  SF POPOS
//
//  First screen: Golden Gate photo, title, one Liquid Glass "Continue", legal links at the bottom.
//

import SwiftUI
import UIKit

struct OnboardingWelcomeStep: View {
    let onContinue: () -> Void
    let onOpenLegal: (URL) -> Void

    @State private var backgroundImage: UIImage?

    var body: some View {
        ZStack {
            background

            VStack(spacing: 0) {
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

                VStack(spacing: 0) {
                    OnboardingCTAButton(
                        title: "button.continue".localized,
                        accessibilityID: "onboardingContinue",
                        action: onContinue
                    )
                    .frame(maxWidth: 340)
                    .padding(.horizontal, 32)

                    legalLinks
                        .padding(.top, 28)

                    Text("welcome.not_affiliated".localized)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(.white.opacity(0.65))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 10)
                        .padding(.horizontal, 24)
                }
                .padding(.bottom, 24)
            }
        }
        .onAppear(perform: loadBackgroundImage)
    }

    private var background: some View {
        ZStack {
            Color.black

            if let backgroundImage {
                Image(uiImage: backgroundImage)
                    .resizable()
                    .scaledToFill()
            }

            // Darkens the top (title) and bottom (buttons, legal text) so white text stays readable.
            LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(0.35), location: 0),
                    .init(color: Color.black.opacity(0.05), location: 0.35),
                    .init(color: Color.black.opacity(0.1), location: 0.6),
                    .init(color: Color.black.opacity(0.55), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
    }

    private var legalLinks: some View {
        HStack(spacing: 8) {
            Button {
                onOpenLegal(LegalWebURLs.privacy)
            } label: {
                Text("button.privacy_policy".localized)
                    .underline()
            }

            Text("•")

            Button {
                onOpenLegal(LegalWebURLs.terms)
            } label: {
                Text("button.terms_conditions".localized)
                    .underline()
            }
        }
        .font(.system(size: 12, weight: .regular))
        .foregroundColor(.white.opacity(0.85))
    }

    private func loadBackgroundImage() {
        guard backgroundImage == nil else { return }
        let base = "golden-gate-bridge"
        for ext in ["avif", "jpeg"] {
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
}
