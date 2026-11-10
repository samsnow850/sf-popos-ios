//
//  AboutTheDeveloperView.swift
//  Copyable Snow Studios developer screen (iOS 17+)
//
//  Universal About the Developer Screen.
//  Designed for clean, modular reusability across all Snow Studios apps.
//

import SwiftUI
import UIKit
import StoreKit
import SafariServices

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
        avatarImageName: "SnowDeveloper-samuel_snow",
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
                imageName: "SnowDeveloper-sf-popos-icon",
                appStoreID: "6749281919",
                appStoreURL: URL(string: "https://apps.apple.com/us/app/sf-popos/id6749281919"),
                webURL: URL(string: "https://apps.apple.com/us/app/sf-popos/id6749281919")
            ),
            DeveloperAppInfo(
                id: "ny_pops",
                name: "NY POPS",
                description: "Explore public open spaces in New York.",
                imageName: "SnowDeveloper-nypops-logo",
                appStoreID: "6760239983",
                appStoreURL: URL(string: "https://apps.apple.com/us/app/ny-pops/id6760239983"),
                webURL: URL(string: "https://apps.apple.com/us/app/ny-pops/id6760239983")
            ),
            DeveloperAppInfo(
                id: "shelf_track",
                name: "Shelf Track",
                description: "Simple inventory and item tracking.",
                imageName: "SnowDeveloper-shelftrack-logo",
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

struct AboutTheDeveloperView: View {
    var profile: DeveloperProfile = .default
    @State private var selectedURL: DeveloperWebDestination?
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
                            selectedURL = DeveloperWebDestination(url: url)
                        }
                    }
                )

                // Website Footer Link
                Button {
                    if let url = profile.websiteURL {
                        selectedURL = DeveloperWebDestination(url: url)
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
        .navigationTitle(developerText("settings.about_the_developer"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .sheet(item: $selectedURL) { destination in
            DeveloperSafariSheet(url: destination.url)
                .ignoresSafeArea()
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
                .developerPageSizing()
        }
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
            selectedURL = DeveloperWebDestination(url: webURL)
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
                    .fill(Color(white: 0.85))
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
                        .foregroundStyle(Color.primary)
                }
            }
            .overlay(
                Circle()
                    .stroke(colorScheme == .dark ? Color(uiColor: .tertiarySystemFill) : Color.white, lineWidth: 4)
            )
            .shadow(color: Color.primary.opacity(0.18), radius: 12, x: 0, y: 6)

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
                    .foregroundStyle(badge.isMonospace ? (colorScheme == .dark ? Color.primary : Color.secondary) : Color.primary)
            }
            Text(badge.label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(colorScheme == .dark ? Color(uiColor: .secondarySystemGroupedBackground) : Color(white: 0.96))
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
                Text(developerText("about_developer.apps.title"))
                    .font(.system(size: 22, weight: .bold))
                    .tracking(-0.3)
                    .foregroundStyle(.primary)

                Text(developerText("about_developer.apps.subtitle"))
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
                    Text(developerText("about_developer.action.get"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(colorScheme == .dark ? Color.primary.opacity(0.2) : Color(white: 0.95))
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
                    Text(developerText("about_developer.connect.title"))
                        .font(.system(size: 19, weight: .bold))
                        .tracking(-0.3)
                        .foregroundStyle(.primary)

                    Text(developerText("about_developer.connect.desc"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        Button(action: onContactClick) {
                            HStack(spacing: 6) {
                                Image(systemName: "envelope.fill")
                                    .font(.system(size: 11))
                                Text(developerText("about_developer.connect.action"))
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            .foregroundStyle(Color(uiColor: .systemBackground))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Color.primary))
                            .shadow(color: Color.primary.opacity(0.3), radius: 6, x: 0, y: 3)
                        }
                        .buttonStyle(.plain)

                        Button(action: onWebsiteClick) {
                            HStack(spacing: 6) {
                                Image(systemName: "globe")
                                    .font(.system(size: 11))
                                Text(developerText("about_developer.website.action"))
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(colorScheme == .dark ? Color.primary.opacity(0.18) : Color.white)
                            )
                            .overlay(
                                Capsule()
                                    .stroke(Color.primary.opacity(0.35), lineWidth: 1)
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
                    Color(white: 0.10),
                    Color(white: 0.14),
                    Color(white: 0.18)
                ] : [
                    Color(white: 0.93),
                    Color(white: 0.95),
                    Color(white: 0.95)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(
                    colorScheme == .dark ? Color.primary.opacity(0.3) : Color(white: 0.85).opacity(0.8),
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
                with: .color((isDark ? Color.primary : Color(white: 0.85)).opacity(isDark ? 0.35 : 0.6))
            )

            // Peak 2: polygon points="110,120 165,25 220,120"
            var p2 = Path()
            p2.move(to: CGPoint(x: w * (110.0 / 200.0), y: h))
            p2.addLine(to: CGPoint(x: w * (165.0 / 200.0), y: h * (25.0 / 120.0)))
            p2.addLine(to: CGPoint(x: w * (220.0 / 200.0), y: h))
            p2.closeSubpath()
            context.fill(
                p2,
                with: .color((isDark ? Color.primary.opacity(0.8) : Color(white: 0.70)).opacity(isDark ? 0.25 : 0.45))
            )

            // Peak 3: polygon points="30,120 90,65 150,120"
            var p3 = Path()
            p3.move(to: CGPoint(x: w * (30.0 / 200.0), y: h))
            p3.addLine(to: CGPoint(x: w * (90.0 / 200.0), y: h * (65.0 / 120.0)))
            p3.addLine(to: CGPoint(x: w * (150.0 / 200.0), y: h))
            p3.closeSubpath()
            context.fill(
                p3,
                with: .color((isDark ? Color.primary.opacity(0.6) : Color(white: 0.50)).opacity(isDark ? 0.15 : 0.25))
            )
        }
    }
}

// MARK: - Asset Loader Helper

public enum DeveloperAssetLoader {
    public static func image(named name: String) -> UIImage? {
        UIImage(named: name)
    }
}

// MARK: - Self-contained browser and localization

private func developerText(_ key: String) -> String {
    NSLocalizedString(key, tableName: "DeveloperProfile", bundle: .main, comment: "")
}

private struct DeveloperWebDestination: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

private struct DeveloperSafariSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let configuration = SFSafariViewController.Configuration()
        configuration.barCollapsingEnabled = true
        let controller = SFSafariViewController(url: url, configuration: configuration)
        controller.dismissButtonStyle = .close
        return controller
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

private extension View {
    @ViewBuilder
    func developerPageSizing() -> some View {
        if #available(iOS 18.0, *) {
            presentationSizing(.page)
        } else {
            self
        }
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
