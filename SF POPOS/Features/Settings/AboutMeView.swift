//
//  AboutMeView.swift
//  SF POPOS
//
//  Universal About the Developer Screen.
//  Designed for clean, modular reusability across all Snow Studios apps.
//

import SwiftUI
import UIKit
import StoreKit

// MARK: - Reusable Developer Profile Models

public struct DeveloperAppInfo: Identifiable {
    public let id: String
    public let name: String
    public let description: String
    public let imageName: String
    public let appStoreID: String
    public let appStoreURL: URL?
    public let webURL: URL?

    public init(
        id: String,
        name: String,
        description: String,
        imageName: String,
        appStoreID: String,
        appStoreURL: URL? = nil,
        webURL: URL? = nil
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.imageName = imageName
        self.appStoreID = appStoreID
        self.appStoreURL = appStoreURL ?? URL(string: "https://apps.apple.com/us/app/id\(appStoreID)")
        self.webURL = webURL
    }
}

public struct DeveloperBadge: Identifiable {
    public var id: String { label }
    public let label: String
    public let prefix: String
    public let isMonospace: Bool

    public init(label: String, prefix: String = "", isMonospace: Bool = false) {
        self.label = label
        self.prefix = prefix
        self.isMonospace = isMonospace
    }
}

public struct DeveloperProfile {
    public let name: String
    public let greeting: String
    public let bio: String
    public let avatarImageName: String
    public let badges: [DeveloperBadge]
    public let apps: [DeveloperAppInfo]
    public let contactEmail: String
    public let websiteURL: URL?

    public static let `default` = DeveloperProfile(
        name: "Sam",
        greeting: "Hi, I'm Sam",
        bio: "I’m 18 and currently studying Computer Science & Engineering at the University of Nevada, Reno. I was born in Petropavl, Kazakhstan, grew up in San Francisco, and build apps through Snow Studios. I love creating useful, simple products that people actually enjoy using.",
        avatarImageName: "samuel_snow.jpg",
        badges: [
            DeveloperBadge(label: "University of Nevada, Reno", prefix: "🎓"),
            DeveloperBadge(label: "Computer Science & Engineering", prefix: "</>", isMonospace: true),
            DeveloperBadge(label: "Mobile Apps", prefix: "📱")
        ],
        apps: [
            DeveloperAppInfo(
                id: "sf_popos",
                name: "SF POPOS",
                description: "Discover San Francisco’s public open spaces.",
                imageName: "sf-popos-icon.png",
                appStoreID: "6749281919",
                appStoreURL: URL(string: "https://apps.apple.com/us/app/sf-popos/id6749281919"),
                webURL: URL(string: "https://apps.apple.com/us/app/sf-popos/id6749281919")
            ),
            DeveloperAppInfo(
                id: "ny_pops",
                name: "NY POPS",
                description: "Explore public open spaces in New York.",
                imageName: "nypops-logo.png",
                appStoreID: "6760239983",
                appStoreURL: URL(string: "https://apps.apple.com/us/app/ny-pops/id6760239983"),
                webURL: URL(string: "https://apps.apple.com/us/app/ny-pops/id6760239983")
            ),
            DeveloperAppInfo(
                id: "shelf_track",
                name: "Shelf Track",
                description: "Simple inventory and item tracking.",
                imageName: "shelftrack-logo.png",
                appStoreID: "6761561265",
                appStoreURL: URL(string: "https://apps.apple.com/us/app/shelf-track-inventory-tracking/id6761561265"),
                webURL: URL(string: "https://apps.apple.com/us/app/shelf-track-inventory-tracking/id6761561265")
            )
        ],
        contactEmail: "support@snowstudios.app",
        websiteURL: URL(string: "https://snowstudios.app/")
    )
}

// MARK: - Main Screen

struct AboutMeView: View {
    var profile: DeveloperProfile = .default
    @State private var selectedURL: URL?
    @State private var appearAnimation = false
    @State private var showStoreOverlay = false
    @State private var activeAppStoreID = "6749281919"

    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                // Hero / Profile Section
                HeroBioSection(profile: profile, appear: appearAnimation)

                // My Apps Section
                MyAppsSection(
                    apps: profile.apps,
                    appear: appearAnimation,
                    onGetApp: { app in
                        presentAppStoreOverlay(for: app)
                    }
                )

                // Let's Connect Banner Section
                LetsConnectSection(
                    profile: profile,
                    appear: appearAnimation,
                    onContactClick: {
                        sendEmail(to: profile.contactEmail)
                    },
                    onWebsiteClick: {
                        if let url = profile.websiteURL {
                            openURL(url, selectedURL: $selectedURL)
                        }
                    }
                )

                // Website Footer Link
                Button {
                    if let url = profile.websiteURL {
                        openURL(url, selectedURL: $selectedURL)
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "globe")
                            .font(.system(size: 11))
                        Text("snowstudios.app")
                            .font(.system(size: 13, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 10)
                }
                .buttonStyle(.plain)

                Spacer(minLength: 8)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 40)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("settings.about_the_developer".localized)
        .navigationBarTitleDisplayMode(.inline)
        .hideTabBarWhenVisible()
        .inAppSafariSheet(url: $selectedURL)
        .appStoreOverlay(isPresented: $showStoreOverlay) {
            SKOverlay.AppConfiguration(appIdentifier: activeAppStoreID, position: .bottom)
        }
        .onAppear {
            appearAnimation = true
        }
    }

    private func presentAppStoreOverlay(for app: DeveloperAppInfo) {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        generator.impactOccurred()

        if showStoreOverlay && activeAppStoreID != app.appStoreID {
            showStoreOverlay = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                activeAppStoreID = app.appStoreID
                showStoreOverlay = true
            }
        } else {
            activeAppStoreID = app.appStoreID
            showStoreOverlay = true
        }
    }

    private func sendEmail(to email: String) {
        if let mailURL = URL(string: "mailto:\(email)?subject=Hello%20Sam"), UIApplication.shared.canOpenURL(mailURL) {
            UIApplication.shared.open(mailURL)
        } else if let webURL = profile.websiteURL {
            openURL(webURL, selectedURL: $selectedURL)
        }
    }
}

// MARK: - Hero & Bio

private struct HeroBioSection: View {
    let profile: DeveloperProfile
    let appear: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 16) {
            // Circular Avatar Container with soft shadow and white/surface ring
            ZStack {
                Circle()
                    .fill(Color(red: 0.75, green: 0.86, blue: 1.0))
                    .frame(width: 136, height: 136)

                if let avatarImage = DeveloperAssetLoader.image(named: profile.avatarImageName) {
                    Image(uiImage: avatarImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 136, height: 136)
                        .clipShape(Circle())
                } else {
                    Image(systemName: "person.fill")
                        .font(.system(size: 60))
                        .foregroundStyle(Color.blue)
                }
            }
            .overlay(
                Circle()
                    .stroke(colorScheme == .dark ? Color(uiColor: .tertiarySystemFill) : Color.white, lineWidth: 4)
            )
            .shadow(color: Color.blue.opacity(0.18), radius: 12, x: 0, y: 6)

            VStack(spacing: 10) {
                // Heading
                Text(profile.greeting)
                    .font(.system(size: 28, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(.primary)

                // Bio
                Text(profile.bio)
                    .font(.system(size: 15))
                    .lineSpacing(4)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 4)
            }

            // Tag Pills / Badges
            TagPillGrid(badges: profile.badges)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .aboutMeReveal(appear, delay: 0.05)
    }
}

private struct TagPillGrid: View {
    let badges: [DeveloperBadge]

    var body: some View {
        VStack(spacing: 8) {
            // Flow the tags cleanly
            ForEach(badges) { badge in
                TagPillView(badge: badge)
            }
        }
    }
}

private struct TagPillView: View {
    let badge: DeveloperBadge
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 6) {
            if !badge.prefix.isEmpty {
                Text(badge.prefix)
                    .font(badge.isMonospace ? .system(size: 11, weight: .bold, design: .monospaced) : .system(size: 12))
                    .foregroundStyle(badge.isMonospace ? (colorScheme == .dark ? Color.blue : Color.secondary) : Color.primary)
            }
            Text(badge.label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(colorScheme == .dark ? Color(uiColor: .secondarySystemGroupedBackground) : Color(red: 0.95, green: 0.96, blue: 0.97))
        )
        .overlay(
            Capsule()
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}

// MARK: - My Apps

private struct MyAppsSection: View {
    let apps: [DeveloperAppInfo]
    let appear: Bool
    let onGetApp: (DeveloperAppInfo) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("about_developer.apps.title".localized)
                    .font(.system(size: 22, weight: .bold))
                    .tracking(-0.3)
                    .foregroundStyle(.primary)

                Text("about_developer.apps.subtitle".localized)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
            .padding(.leading, 2)

            ForEach(apps) { app in
                AppShowcaseCard(app: app, onGetClick: { onGetApp(app) })
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .aboutMeReveal(appear, delay: 0.15)
    }
}

private struct AppShowcaseCard: View {
    let app: DeveloperAppInfo
    let onGetClick: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 14) {
            // App Icon
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(uiColor: .tertiarySystemFill))
                    .frame(width: 70, height: 70)

                if let appIcon = DeveloperAssetLoader.image(named: app.imageName) {
                    Image(uiImage: appIcon)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 70, height: 70)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                } else {
                    Image(systemName: "app.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(Color.secondary)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.primary.opacity(0.06), lineWidth: 1)
            )

            // Content
            VStack(alignment: .leading, spacing: 4) {
                Text(app.name)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.primary)

                Text(app.description)
                    .font(.system(size: 12.5))
                    .lineSpacing(2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                Button(action: onGetClick) {
                    Text("about_developer.action.get".localized)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.blue)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(colorScheme == .dark ? Color.blue.opacity(0.2) : Color(red: 0.93, green: 0.96, blue: 1.0))
                        )
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onTapGesture {
            onGetClick()
        }
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0 : 0.03), radius: 6, x: 0, y: 2)
    }
}

// MARK: - Let's Connect

private struct LetsConnectSection: View {
    let profile: DeveloperProfile
    let appear: Bool
    let onContactClick: () -> Void
    let onWebsiteClick: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack(alignment: .trailing) {
            // Mountain Peaks Backdrop
            MountainPeaksShape()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.leading, 80)
                .allowsHitTesting(false)

            // Content
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("about_developer.connect.title".localized)
                        .font(.system(size: 19, weight: .bold))
                        .tracking(-0.3)
                        .foregroundStyle(.primary)

                    Text("about_developer.connect.desc".localized)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        Button(action: onContactClick) {
                            HStack(spacing: 6) {
                                Image(systemName: "envelope.fill")
                                    .font(.system(size: 11))
                                Text("about_developer.connect.action".localized)
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Color.blue))
                            .shadow(color: Color.blue.opacity(0.3), radius: 6, x: 0, y: 3)
                        }
                        .buttonStyle(.plain)

                        Button(action: onWebsiteClick) {
                            HStack(spacing: 6) {
                                Image(systemName: "globe")
                                    .font(.system(size: 11))
                                Text("about_developer.website.action".localized)
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            .foregroundStyle(Color.blue)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(colorScheme == .dark ? Color.blue.opacity(0.18) : Color.white)
                            )
                            .overlay(
                                Capsule()
                                    .stroke(Color.blue.opacity(0.35), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 8)
                }
                .frame(maxWidth: 260, alignment: .leading)

                Spacer(minLength: 0)
            }
            .padding(20)
        }
        .frame(maxWidth: .infinity, minHeight: 130)
        .background(
            LinearGradient(
                colors: colorScheme == .dark ? [
                    Color(red: 0.09, green: 0.14, blue: 0.23),
                    Color(red: 0.11, green: 0.18, blue: 0.31),
                    Color(red: 0.12, green: 0.22, blue: 0.38)
                ] : [
                    Color(red: 0.91, green: 0.94, blue: 0.99),
                    Color(red: 0.92, green: 0.95, blue: 1.0),
                    Color(red: 0.93, green: 0.96, blue: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(
                    colorScheme == .dark ? Color.blue.opacity(0.3) : Color(red: 0.75, green: 0.86, blue: 1.0).opacity(0.8),
                    lineWidth: 1
                )
        )
        .aboutMeReveal(appear, delay: 0.25)
    }
}

// MARK: - Mountain Peaks Canvas

private struct MountainPeaksShape: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let isDark = colorScheme == .dark

            // Peak 1: polygon points="60,120 130,40 200,120"
            var p1 = Path()
            p1.move(to: CGPoint(x: w * (60.0 / 200.0), y: h))
            p1.addLine(to: CGPoint(x: w * (130.0 / 200.0), y: h * (40.0 / 120.0)))
            p1.addLine(to: CGPoint(x: w * (200.0 / 200.0), y: h))
            p1.closeSubpath()
            context.fill(
                p1,
                with: .color((isDark ? Color.blue : Color(red: 0.75, green: 0.86, blue: 1.0)).opacity(isDark ? 0.35 : 0.6))
            )

            // Peak 2: polygon points="110,120 165,25 220,120"
            var p2 = Path()
            p2.move(to: CGPoint(x: w * (110.0 / 200.0), y: h))
            p2.addLine(to: CGPoint(x: w * (165.0 / 200.0), y: h * (25.0 / 120.0)))
            p2.addLine(to: CGPoint(x: w * (220.0 / 200.0), y: h))
            p2.closeSubpath()
            context.fill(
                p2,
                with: .color((isDark ? Color.blue.opacity(0.8) : Color(red: 0.58, green: 0.77, blue: 0.99)).opacity(isDark ? 0.25 : 0.45))
            )

            // Peak 3: polygon points="30,120 90,65 150,120"
            var p3 = Path()
            p3.move(to: CGPoint(x: w * (30.0 / 200.0), y: h))
            p3.addLine(to: CGPoint(x: w * (90.0 / 200.0), y: h * (65.0 / 120.0)))
            p3.addLine(to: CGPoint(x: w * (150.0 / 200.0), y: h))
            p3.closeSubpath()
            context.fill(
                p3,
                with: .color((isDark ? Color.blue.opacity(0.6) : Color(red: 0.38, green: 0.65, blue: 0.98)).opacity(isDark ? 0.15 : 0.25))
            )
        }
    }
}

// MARK: - Asset Loader Helper

public enum DeveloperAssetLoader {
    public static func image(named name: String) -> UIImage? {
        // 1. Direct asset catalog / bundle lookup
        if let image = UIImage(named: name) {
            return image
        }

        let nameWithoutExt = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension

        if let image = UIImage(named: nameWithoutExt) {
            return image
        }

        // 2. Lookup in about-the-developer folder inside main bundle
        if let url = Bundle.main.url(forResource: nameWithoutExt, withExtension: ext.isEmpty ? "png" : ext, subdirectory: "about-the-developer") ??
                     Bundle.main.url(forResource: nameWithoutExt, withExtension: ext.isEmpty ? "png" : ext) ??
                     Bundle.main.url(forResource: name, withExtension: nil) {
            if let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
                return image
            }
        }

        return nil
    }
}

// MARK: - Animation Helper

private extension View {
    func aboutMeReveal(_ appear: Bool, delay: Double) -> some View {
        self
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 14)
            .animation(.smooth(duration: 0.5).delay(delay), value: appear)
    }
}
