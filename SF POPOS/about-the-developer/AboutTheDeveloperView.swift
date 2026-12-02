//
//  AboutTheDeveloperView.swift
//  Copyable Snow Studios developer screen (iOS 17+)
//
//  Universal About the Developer Screen.
//  Designed for clean, modular reusability across all Snow Studios apps.
//  3.5: fully hard-coded (no network, no cache, bundled images) with StoreKit overlays.
//

import SwiftUI
import UIKit
import StoreKit
import SafariServices
import Combine

// MARK: - App Identification & Reusability Configuration

/// Host app configuration.
/// In each app project (SF POPOS, NY POPS, Shelf Track, etc.), set `currentAppCatalogID`
/// to the app's catalog ID
/// so the host app excludes itself from the "My Apps" list.
public enum DeveloperAppConfiguration {
    /// Catalog ID for SF POPOS in Snow Studios
    public static let currentAppCatalogID = "sf_popos"
    /// Catalog slug for SF POPOS in Snow Studios
    public static let currentAppSlug = "sf-popos"
    /// 3.5: "About the Developer" focuses on Shelf Track. When non-empty, "My Apps" lists only these catalog slugs.
    public static let featuredAppSlugs: Set<String> = ["shelf-track"]
}

// MARK: - Reusable Developer Profile Models

public struct DeveloperSocialLink: Identifiable, Hashable {
    public var id: String { platform }
    public let platform: String
    public let url: URL?
    public let icon: String

    public init(platform: String, url: URL?, icon: String = "") {
        self.platform = platform
        self.url = url
        self.icon = icon
    }
}

public struct DeveloperAppInfo: Identifiable, Hashable {
    public let id: String
    public let slug: String?
    public let name: String
    public let tagline: String?
    public let description: String
    public let imageName: String?
    public let iconURL: URL?
    public let appStoreID: String?
    public let appStoreURL: URL?
    public let playStoreURL: URL?
    public let webURL: URL?
    public let platforms: [String]
    public let featured: Bool
    public let visible: Bool
    public let displayOrder: Int

    public var supportsIOS: Bool {
        platforms.contains { $0.caseInsensitiveCompare("iOS") == .orderedSame }
    }

    public var supportsAndroid: Bool {
        platforms.contains { $0.caseInsensitiveCompare("Android") == .orderedSame }
    }

    public var supportsMacOS: Bool {
        platforms.contains { $0.caseInsensitiveCompare("macOS") == .orderedSame }
    }

    public var isOnlyMacOS: Bool {
        platforms.count == 1 && supportsMacOS
    }

    public var hasValidNumericStoreID: Bool {
        guard let id = appStoreID?.trimmingCharacters(in: .whitespacesAndNewlines), !id.isEmpty else { return false }
        return CharacterSet.decimalDigits.isSuperset(of: CharacterSet(charactersIn: id))
    }

    public var hasAnyValidLink: Bool {
        (supportsIOS && hasValidNumericStoreID) || appStoreURL != nil || webURL != nil || playStoreURL != nil
    }

    public init(
        id: String,
        slug: String? = nil,
        name: String,
        tagline: String? = nil,
        description: String,
        imageName: String? = nil,
        iconURL: URL? = nil,
        appStoreID: String? = nil,
        appStoreURL: URL? = nil,
        playStoreURL: URL? = nil,
        webURL: URL? = nil,
        platforms: [String] = ["iOS"],
        featured: Bool = false,
        visible: Bool = true,
        displayOrder: Int = 0
    ) {
        self.id = id
        self.slug = slug
        self.name = name
        self.tagline = tagline
        self.description = description
        self.imageName = imageName
        self.iconURL = iconURL
        self.appStoreID = appStoreID
        self.appStoreURL = appStoreURL ?? (appStoreID.flatMap { URL(string: "https://apps.apple.com/us/app/id\($0)") })
        self.playStoreURL = playStoreURL
        self.webURL = webURL
        self.platforms = platforms
        self.featured = featured
        self.visible = visible
        self.displayOrder = displayOrder
    }
}

public struct DeveloperBadge: Identifiable, Hashable {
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

public struct DeveloperProfile: Hashable {
    public let name: String
    public let greeting: String
    public let bio: String
    public let avatarImageName: String?
    public let avatarURL: URL?
    public let badges: [DeveloperBadge]
    public let apps: [DeveloperAppInfo]
    public let contactEmail: String
    public let websiteURL: URL?
    public let socialLinks: [DeveloperSocialLink]
    public let schemaVersion: Int
    public let version: Int
    public let updatedAt: String?

    public init(
        name: String,
        greeting: String,
        bio: String,
        avatarImageName: String? = nil,
        avatarURL: URL? = nil,
        badges: [DeveloperBadge],
        apps: [DeveloperAppInfo],
        contactEmail: String,
        websiteURL: URL?,
        socialLinks: [DeveloperSocialLink] = [],
        schemaVersion: Int = 1,
        version: Int = 2,
        updatedAt: String? = nil
    ) {
        self.name = name
        self.greeting = greeting
        self.bio = bio
        self.avatarImageName = avatarImageName
        self.avatarURL = avatarURL
        self.badges = badges
        self.apps = apps
        self.contactEmail = contactEmail
        self.websiteURL = websiteURL
        self.socialLinks = socialLinks
        self.schemaVersion = schemaVersion
        self.version = version
        self.updatedAt = updatedAt
    }

    /// The developer profile is hard-coded: no network request, no cache, no backend, and every image is bundled,
    /// so the screen works fully offline. To change what it shows, edit this value and ship a new build.
    /// "My Apps" lists only Shelf Track.
    public static let `default` = DeveloperProfile(
        name: "Sam",
        greeting: "Hi I'm Sam",
        bio: "Hi, I’m Sam! I’m 18 and currently studying Computer Science & Engineering at the University of Nevada, Reno. I was born in Petropavl, Kazakhstan and grew up in San Francisco. I’ve always enjoyed technology, design, and figuring out how things work.\n\nI started building apps in school — first websites with Framer, then mobile apps. My projects come from things I find interesting or problems I run into myself, from discovering hidden public spaces to making everyday tasks a little easier, or just for fun.\n\nI’m always working on something new, learning as I go, and trying to make things people actually enjoy using.",
        avatarImageName: "SnowDeveloper-samuel_snow",
        badges: [
            DeveloperBadge(label: "University of Nevada, Reno", prefix: "🎓"),
            DeveloperBadge(label: "Computer Science & Engineering", prefix: "</>", isMonospace: true),
            DeveloperBadge(label: "Mobile Apps", prefix: "📱")
        ],
        apps: [
            DeveloperAppInfo(
                id: "shelf_track",
                slug: "shelf-track",
                name: "Shelf Track",
                tagline: "A simpler way to manage inventory.",
                description: "A fast home inventory app — shelves, quantities, photos, ordering lists, and sync across devices.",
                imageName: "SnowDeveloper-shelftrack-logo",
                appStoreID: "6761561265",
                appStoreURL: URL(string: "https://apps.apple.com/us/app/shelf-track-inventory-tracking/id6761561265"),
                playStoreURL: URL(string: "https://play.google.com/store/apps/details?id=com.samuelsnow.shelftrack.android"),
                webURL: URL(string: "https://snowstudios.app/apps/shelf-track"),
                platforms: ["iOS", "Android"],
                featured: true,
                displayOrder: 1
            )
        ],
        contactEmail: "support@snowstudios.app",
        websiteURL: URL(string: "https://snowstudios.app/"),
        socialLinks: [
            DeveloperSocialLink(platform: "App Store", url: URL(string: "https://apps.apple.com/us/developer/samuel-snow/id1829824175"), icon: "apple"),
            DeveloperSocialLink(platform: "Google Play", url: URL(string: "https://play.google.com/store/apps/dev?id=7438315602211912725&hl=en_US"), icon: "play"),
            DeveloperSocialLink(platform: "Instagram", url: URL(string: "https://www.instagram.com/samsnow850"), icon: "instagram"),
            DeveloperSocialLink(platform: "GitHub", url: URL(string: "https://github.com/samsnow850/"), icon: "github"),
            DeveloperSocialLink(platform: "LinkedIn", url: URL(string: "https://www.linkedin.com/in/samsnow850/"), icon: "linkedin")
        ],
        schemaVersion: 1,
        version: 3
    )
}

// MARK: - Main Screen

struct AboutTheDeveloperView: View {
    var profile: DeveloperProfile? = nil
    var excludedAppID: String? = DeveloperAppConfiguration.currentAppCatalogID

    @State private var selectedURL: DeveloperWebDestination?
    @State private var appearAnimation = false
    @State private var showStoreOverlay = false
    @State private var activeAppStoreID = "6749281919"

    private var activeProfile: DeveloperProfile {
        profile ?? DeveloperProfile.default
    }

    /// Exclude host app from the displayed catalog so user sees other apps
    private var displayedApps: [DeveloperAppInfo] {
        activeProfile.apps.filter { app in
            let featured = DeveloperAppConfiguration.featuredAppSlugs
            if !featured.isEmpty, !featured.contains(app.slug ?? "") {
                return false
            }
            if let excluded = excludedAppID, !excluded.isEmpty {
                return app.id != excluded && app.slug != DeveloperAppConfiguration.currentAppSlug
            }
            return true
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                // Hero / Profile Section
                HeroBioSection(profile: activeProfile, appear: appearAnimation)

                // My Apps Section (Self-excluded, ordered by displayOrder)
                MyAppsSection(
                    apps: displayedApps,
                    appear: appearAnimation,
                    onGetApp: { app in
                        handleAppAction(app)
                    }
                )

                // Social Links Section with Lucide-to-SF-Symbols mappings
                if !activeProfile.socialLinks.isEmpty {
                    SocialLinksBar(
                        links: activeProfile.socialLinks,
                        appear: appearAnimation,
                        onOpenURL: { openSafeWebURL($0) }
                    )
                }

                // Let's Connect Banner Section
                LetsConnectSection(
                    profile: activeProfile,
                    appear: appearAnimation,
                    onContactClick: {
                        sendEmail(to: activeProfile.contactEmail)
                    },
                    onWebsiteClick: {
                        if let url = activeProfile.websiteURL {
                            openSafeWebURL(url)
                        }
                    }
                )

                // Website Footer Link
                Button {
                    if let url = activeProfile.websiteURL {
                        openSafeWebURL(url)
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
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(developerText("settings.about_the_developer", fallback: "About the Developer"))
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

    private func handleAppAction(_ app: DeveloperAppInfo) {
        // iOS App Store Overlay: ONLY for apps supporting iOS with a valid numeric appStoreID
        // Never offer an iOS install overlay for macOS-only apps
        if app.supportsIOS && app.hasValidNumericStoreID, let storeID = app.appStoreID {
            presentAppStoreOverlay(appStoreID: storeID)
        } else if let storeURL = app.appStoreURL, app.supportsIOS {
            openSafeWebURL(storeURL)
        } else if let webURL = app.webURL {
            openSafeWebURL(webURL)
        } else if let playStoreURL = app.playStoreURL {
            openSafeWebURL(playStoreURL)
        }
    }

    private func openSafeWebURL(_ url: URL) {
        // Enforce safe HTTPS scheme
        guard url.scheme?.lowercased() == "https" else { return }
        selectedURL = DeveloperWebDestination(url: url)
    }

    private func presentAppStoreOverlay(appStoreID: String) {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        generator.impactOccurred()

        if showStoreOverlay && activeAppStoreID != appStoreID {
            showStoreOverlay = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                activeAppStoreID = appStoreID
                showStoreOverlay = true
            }
        } else {
            activeAppStoreID = appStoreID
            showStoreOverlay = true
        }
    }

    private func sendEmail(to email: String) {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let mailURL = URL(string: "mailto:\(encoded)?subject=Hello%20Sam") else {
            return
        }
        if UIApplication.shared.canOpenURL(mailURL) {
            UIApplication.shared.open(mailURL)
        } else if let webURL = activeProfile.websiteURL {
            openSafeWebURL(webURL)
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
            // Circular Avatar Container with fixed dimensions & placeholder
            ZStack {
                Circle()
                    .fill(Color(white: 0.88))
                    .frame(width: 132, height: 132)

                fallbackAvatar
            }
            .overlay(
                Circle()
                    .stroke(colorScheme == .dark ? Color(uiColor: .tertiarySystemFill) : Color.white, lineWidth: 4)
            )
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.10), radius: 10, x: 0, y: 5)

            VStack(spacing: 10) {
                // Greeting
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

    @ViewBuilder
    private var fallbackAvatar: some View {
        if let avatarImageName = profile.avatarImageName,
           let image = DeveloperAssetLoader.image(named: avatarImageName) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 132, height: 132)
                .clipShape(Circle())
        } else {
            Image(systemName: "person.crop.circle.fill")
                .font(.system(size: 72))
                .foregroundStyle(Color.secondary)
        }
    }
}

private struct TagPillGrid: View {
    let badges: [DeveloperBadge]

    var body: some View {
        VStack(spacing: 8) {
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
                .lineLimit(1)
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
                Text(developerText("about_developer.apps.title", fallback: "My Apps"))
                    .font(.system(size: 22, weight: .bold))
                    .tracking(-0.3)
                    .foregroundStyle(.primary)

                Text(developerText("about_developer.apps.subtitle", fallback: "Simple, useful apps for everyday life."))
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

    private var actionLabel: String {
        if app.supportsIOS && app.hasValidNumericStoreID {
            return developerText("about_developer.action.get", fallback: "GET")
        } else {
            return "VIEW"
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            // App Icon with fixed 68x68 dimensions & rounded container
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(uiColor: .tertiarySystemFill))
                    .frame(width: 68, height: 68)

                fallbackIcon
            }
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.primary.opacity(0.06), lineWidth: 1)
            )

            // Content
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 6) {
                    Text(app.name)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)

                    // Platform badges
                    ForEach(app.platforms, id: \.self) { platform in
                        Text(platform)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(Color(uiColor: .tertiarySystemFill))
                            )
                    }
                }

                Text(app.description)
                    .font(.system(size: 12.5))
                    .lineSpacing(2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                // Working action link button
                if app.hasAnyValidLink {
                    Button(action: onGetClick) {
                        Text(actionLabel)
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
            if app.hasAnyValidLink {
                onGetClick()
            }
        }
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0 : 0.03), radius: 6, x: 0, y: 2)
    }

    @ViewBuilder
    private var fallbackIcon: some View {
        if let imageName = app.imageName,
           let appIcon = DeveloperAssetLoader.image(named: imageName) {
            Image(uiImage: appIcon)
                .resizable()
                .scaledToFill()
                .frame(width: 68, height: 68)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        } else {
            Image(systemName: "app.fill")
                .font(.system(size: 32))
                .foregroundStyle(Color.secondary)
        }
    }
}

// MARK: - Social Links Bar with Lucide Mapping

private struct SocialLinksBar: View {
    let links: [DeveloperSocialLink]
    let appear: Bool
    let onOpenURL: (URL) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Find me on")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(links) { link in
                        if let url = link.url {
                            Button {
                                onOpenURL(url)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: sfSymbolForLucideIcon(link.icon, platform: link.platform))
                                        .font(.system(size: 13))
                                    Text(link.platform)
                                        .font(.system(size: 13, weight: .medium))
                                }
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule()
                                        .fill(colorScheme == .dark ? Color(uiColor: .secondarySystemGroupedBackground) : Color(white: 0.95))
                                )
                                .overlay(
                                    Capsule()
                                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .aboutMeReveal(appear, delay: 0.20)
    }

    /// Maps Lucide icon names and social platforms gracefully to SF Symbols with a stable fallback
    private func sfSymbolForLucideIcon(_ icon: String, platform: String) -> String {
        let key = icon.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let plat = platform.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        if key == "apple" || plat.contains("apple") || plat.contains("app store") {
            return "apple.logo"
        }
        if key == "play" || plat.contains("play") || plat.contains("google") {
            return "play.fill"
        }
        if key == "github" || plat.contains("github") {
            return "chevron.left.forwardslash.chevron.right"
        }
        if key == "instagram" || plat.contains("instagram") {
            return "camera.fill"
        }
        if key == "linkedin" || plat.contains("linkedin") {
            return "person.crop.rectangle.fill"
        }
        if key == "twitter" || key == "x" || plat.contains("twitter") || plat == "x" {
            return "bubble.right.fill"
        }
        if key == "youtube" || plat.contains("youtube") {
            return "play.rectangle.fill"
        }
        if key == "mail" || key == "email" || plat.contains("email") || plat.contains("mail") {
            return "envelope.fill"
        }
        if key == "globe" || plat.contains("web") || plat.contains("website") {
            return "globe"
        }
        if key == "message-circle" || key == "message-square" {
            return "bubble.left.and.bubble.right.fill"
        }
        if key == "external-link" {
            return "arrow.up.right.square"
        }
        return "link"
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
                    Text(developerText("about_developer.connect.title", fallback: "Let’s Connect"))
                        .font(.system(size: 19, weight: .bold))
                        .tracking(-0.3)
                        .foregroundStyle(.primary)

                    Text(developerText("about_developer.connect.desc", fallback: "Interested in my work or want to collaborate?"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        Button(action: onContactClick) {
                            HStack(spacing: 5) {
                                Image(systemName: "envelope.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                Text(developerText("about_developer.action.email", fallback: "Email"))
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                Capsule()
                                    .fill(colorScheme == .dark ? Color.white : Color.black)
                            )
                        }
                        .buttonStyle(.plain)

                        Button(action: onWebsiteClick) {
                            HStack(spacing: 5) {
                                Image(systemName: "safari")
                                    .font(.system(size: 11, weight: .semibold))
                                Text(developerText("about_developer.action.website", fallback: "Website"))
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                Capsule()
                                    .fill(colorScheme == .dark ? Color.primary.opacity(0.18) : Color.black.opacity(0.06))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 6)
                }

                Spacer()
            }
            .padding(18)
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

private func developerText(_ key: String, fallback: String? = nil) -> String {
    let localized = NSLocalizedString(key, tableName: "DeveloperProfile", bundle: .main, comment: "")
    if localized.isEmpty || localized == key {
        return fallback ?? key
    }
    return localized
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

#Preview {
    NavigationStack {
        AboutTheDeveloperView()
    }
}
