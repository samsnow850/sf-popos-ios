//
//  AboutMeView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import UIKit

struct AboutMeView: View {
    @State private var selectedURL: URL?
    @State private var profileImage: UIImage?
    @State private var appearAnimation = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 36) {
                HeroProfileSection(image: profileImage, appear: appearAnimation)

                AboutMeSection(appear: appearAnimation)

                StorySection(appear: appearAnimation)

                ConnectSection(appear: appearAnimation, selectedURL: $selectedURL)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 40)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("nav.about_me".localized)
        .navigationBarTitleDisplayMode(.inline)
        .hideTabBarWhenVisible()
        .inAppSafariSheet(url: $selectedURL)
        .onAppear {
            appearAnimation = true
            loadProfileImage()
        }
    }

    private func loadProfileImage() {
        if let image = UIImage(named: "Samuel-Snow") {
            profileImage = image
        }
    }
}

// MARK: - Shared pieces

/// Small monospaced, letter-spaced section label with a short accent rule.
private struct AboutMeLabel: View {
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Capsule()
                .fill(Color.accentColor)
                .frame(width: 22, height: 3)
            Text(text.uppercased())
                .font(.system(.caption, design: .monospaced, weight: .semibold))
                .foregroundStyle(.secondary)
                .tracking(1.5)
        }
    }
}

private extension View {
    /// Fade + rise entrance used by each block.
    func aboutMeReveal(_ appear: Bool, delay: Double) -> some View {
        self
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 16)
            .animation(.smooth(duration: 0.6).delay(delay), value: appear)
    }
}

// MARK: - Hero

struct HeroProfileSection: View {
    let image: UIImage?
    let appear: Bool
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var heroHeight: CGFloat {
        horizontalSizeClass == .compact ? 440 : 560
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            photo

            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.35),
                    .init(color: .black.opacity(0.75), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 10) {
                Text("about_me.role".localized.uppercased())
                    .font(.system(.caption, design: .monospaced, weight: .semibold))
                    .tracking(1.5)
                    .foregroundStyle(.white.opacity(0.85))

                Text("about_me.name".localized)
                    .font(.system(size: 46, weight: .bold, design: .serif))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)

                Label("about_me.location".localized, systemImage: "mappin.and.ellipse")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .onboardingGlassSurface(in: Capsule())
            }
            .padding(22)
            .aboutMeReveal(appear, delay: 0.1)
        }
        .frame(height: heroHeight)
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 22, x: 0, y: 12)
    }

    @ViewBuilder
    private var photo: some View {
        if let image {
            GeometryReader { proxy in
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
                    .clipped()
            }
        } else {
            LinearGradient(
                colors: [Color.accentColor.opacity(0.35), Color.accentColor.opacity(0.7)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

// MARK: - About

struct AboutMeSection: View {
    let appear: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AboutMeLabel(text: "about_me.about_samuel".localized)
                .aboutMeReveal(appear, delay: 0.2)

            // Large editorial statement rather than body copy.
            Text("about_me.about_description".localized)
                .font(.system(size: 22, weight: .medium, design: .serif))
                .foregroundStyle(.primary)
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
                .aboutMeReveal(appear, delay: 0.3)
        }
    }
}

// MARK: - Story

struct StorySection: View {
    let appear: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AboutMeLabel(text: "about_me.why_created".localized)
                .aboutMeReveal(appear, delay: 0.4)

            Text("about_me.story_title".localized)
                .font(.system(size: 34, weight: .heavy, design: .serif))
                .foregroundStyle(.primary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .aboutMeReveal(appear, delay: 0.5)

            // First paragraph reads as the lede; the second steps back to regular body text.
            Text("about_me.story_part1".localized)
                .font(.system(size: 18, weight: .regular, design: .rounded))
                .foregroundStyle(.primary)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .aboutMeReveal(appear, delay: 0.6)

            Text("about_me.story_part2".localized)
                .font(.system(size: 16, weight: .regular, design: .rounded))
                .foregroundStyle(.secondary)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .aboutMeReveal(appear, delay: 0.7)
        }
    }
}

// MARK: - Connect

struct ConnectSection: View {
    let appear: Bool
    @Binding var selectedURL: URL?

    private let shape = RoundedRectangle(cornerRadius: 32, style: .continuous)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "globe")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(Color.accentColor)
                .frame(width: 56, height: 56)
                .onboardingGlassSurface(in: Circle())

            Text("about_me.lets_connect".localized)
                .font(.system(size: 30, weight: .heavy, design: .serif))
                .foregroundStyle(.primary)

            Button {
                if let url = URL(string: "https://snowstudios.app/") {
                    openURL(url, selectedURL: $selectedURL)
                }
            } label: {
                HStack(spacing: 8) {
                    Text("about_me.visit_website".localized)
                        .font(.headline)
                    Image(systemName: "arrow.up.right")
                        .font(.subheadline.weight(.bold))
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 6)
            }
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .onboardingPrimaryButtonStyle()
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .background {
            ZStack(alignment: .bottomTrailing) {
                Color.accentColor.opacity(0.1)
                Image(systemName: "globe")
                    .font(.system(size: 150, weight: .thin))
                    .foregroundStyle(Color.accentColor.opacity(0.12))
                    .offset(x: 36, y: 36)
            }
        }
        .clipShape(shape)
        .overlay(shape.stroke(Color.accentColor.opacity(0.15), lineWidth: 1))
        .aboutMeReveal(appear, delay: 0.8)
    }
}
