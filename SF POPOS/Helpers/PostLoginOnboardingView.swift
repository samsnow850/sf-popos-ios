//
//  PostLoginOnboardingView.swift
//  SF POPOS
//
//  A short, account-scoped walkthrough shown after sign-in.
//

import SwiftUI
import UIKit

struct PostLoginOnboardingGate: View {
    @ObservedObject private var authManager = AuthManager.shared
    @State private var completionRevision = UUID()
    @State private var hasFinishedDebugPreview = false

    var body: some View {
        Group {
            if showsDebugPreview && !hasFinishedDebugPreview {
                PostLoginOnboardingView {
                    hasFinishedDebugPreview = true
                }
            } else if let userID = authManager.user?.uid,
               !PostLoginOnboardingStore.hasCompleted(for: userID) {
                PostLoginOnboardingView {
                    PostLoginOnboardingStore.markCompleted(for: userID)
                    completionRevision = UUID()
                }
                .id(completionRevision)
            } else {
                MainTabView()
            }
        }
        .animation(.easeInOut(duration: 0.35), value: authManager.user?.uid)
    }

    private var showsDebugPreview: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-preview-post-login-onboarding")
        #else
        false
        #endif
    }
}

private enum PostLoginOnboardingStore {
    private static let keyPrefix = "postLoginOnboarding.v1."

    static func hasCompleted(for userID: String) -> Bool {
        UserDefaults.standard.bool(forKey: keyPrefix + userID)
    }

    static func markCompleted(for userID: String) {
        UserDefaults.standard.set(true, forKey: keyPrefix + userID)
    }
}

struct PostLoginOnboardingView: View {
    private struct Page: Identifiable {
        enum Artwork {
            case discover
            case map
            case save
        }

        let id: Int
        let titleKey: String
        let messageKey: String
        let artwork: Artwork
    }

    private let pages = [
        Page(
            id: 0,
            titleKey: "post_login_onboarding.discover.title",
            messageKey: "post_login_onboarding.discover.message",
            artwork: .discover
        ),
        Page(
            id: 1,
            titleKey: "post_login_onboarding.map.title",
            messageKey: "post_login_onboarding.map.message",
            artwork: .map
        ),
        Page(
            id: 2,
            titleKey: "post_login_onboarding.save.title",
            messageKey: "post_login_onboarding.save.message",
            artwork: .save
        )
    ]

    let onComplete: () -> Void

    @State private var selectedPage = 0
    @State private var dragTranslation: CGFloat = 0
    @State private var isFinishing = false
    @StateObject private var permissions = OnboardingPermissionsCoordinator()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color(.systemBackground)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    header
                        .padding(.horizontal, 24)
                        .padding(.top, 10)

                    pager(availableHeight: proxy.size.height)

                    footer
                        .padding(.horizontal, 28)
                        .padding(.bottom, max(proxy.safeAreaInsets.bottom, 18))
                }
            }
        }
        .preferredColorScheme(nil)
        .interactiveDismissDisabled()
    }

    private var header: some View {
        HStack {
            Text("app.title".localized)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)

            Spacer()

            Button("button.skip".localized) {
                finish()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .disabled(isFinishing)
            .accessibilityHint("post_login_onboarding.skip_hint".localized)
        }
        .frame(height: 44)
    }

    /// Hand-rolled pager so page changes can overshoot and bounce back instead of gliding to a stop.
    private func pager(availableHeight: CGFloat) -> some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width, 1)

            HStack(spacing: 0) {
                ForEach(pages) { page in
                    pageView(page, availableHeight: availableHeight)
                        .frame(width: width)
                        .scaleEffect(scale(for: page, width: width))
                }
            }
            .frame(width: width, alignment: .leading)
            .offset(x: dragTranslation - CGFloat(selectedPage) * width)
            .contentShape(Rectangle())
            .gesture(pageDrag(width: width))
        }
        .clipped()
        .accessibilityScrollAction { edge in
            switch edge {
            case .leading:
                transition(to: max(selectedPage - 1, 0))
            case .trailing:
                transition(to: min(selectedPage + 1, pages.count - 1))
            default:
                break
            }
        }
    }

    /// Pages shrink slightly as they move off-centre, which also makes the bounce read as a small pop.
    private func scale(for page: Page, width: CGFloat) -> CGFloat {
        let position = CGFloat(selectedPage) - dragTranslation / width
        let distance = min(abs(position - CGFloat(page.id)), 1)
        return 1 - distance * 0.07
    }

    private func pageDrag(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                guard !isFinishing else { return }
                var translation = value.translation.width
                let atStart = selectedPage == 0 && translation > 0
                let atEnd = selectedPage == pages.count - 1 && translation < 0
                if atStart || atEnd {
                    translation *= 0.3
                }
                dragTranslation = translation
            }
            .onEnded { value in
                guard !isFinishing else { return }
                let projected = value.predictedEndTranslation.width
                var target = selectedPage
                if projected < -width * 0.25 {
                    target += 1
                } else if projected > width * 0.25 {
                    target -= 1
                }
                transition(to: min(max(target, 0), pages.count - 1))
            }
    }

    private func pageView(_ page: Page, availableHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            artwork(for: page.artwork)
                .frame(height: min(max(availableHeight * 0.43, 270), 390))
                .padding(.horizontal, artworkHorizontalPadding(for: page.artwork))
                .padding(.top, 12)

            Spacer(minLength: 12)

            VStack(spacing: 12) {
                Text(page.titleKey.localized)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text(page.messageKey.localized)
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 340)
            }
            .padding(.horizontal, 26)

            Spacer(minLength: 14)
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func artwork(for artwork: Page.Artwork) -> some View {
        switch artwork {
        case .discover:
            DiscoverSpacesArtwork()
        case .map:
            FindNearbyArtwork()
        case .save:
            SavePlacesArtwork()
        }
    }

    /// The saved-places rows are deliberately staggered, so their backdrop needs extra room.
    private func artworkHorizontalPadding(for artwork: Page.Artwork) -> CGFloat {
        switch artwork {
        case .save:
            return 10
        case .discover, .map:
            return 18
        }
    }

    private var footer: some View {
        VStack(spacing: 22) {
            HStack(spacing: 7) {
                ForEach(pages) { page in
                    Capsule()
                        .fill(page.id == selectedPage ? Color.accentColor : Color.secondary.opacity(0.2))
                        .frame(width: page.id == selectedPage ? 22 : 7, height: 7)
                        .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8), value: selectedPage)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(
                "post_login_onboarding.page_progress".localized(
                    with: selectedPage + 1,
                    pages.count
                )
            )

            Button {
                advance()
            } label: {
                HStack(spacing: 10) {
                    if isLastPage {
                        Text("post_login_onboarding.start".localized)
                    } else {
                        Text("button.continue".localized)

                        Image(systemName: "arrow.right")
                            .font(.system(size: 15, weight: .bold))
                    }
                }
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(
                    LinearGradient(
                        colors: [Color.accentColor, Color.accentColor.opacity(0.78)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: Capsule()
                )
                .shadow(color: Color.accentColor.opacity(0.28), radius: 14, y: 8)
                .opacity(isFinishing ? 0.7 : 1)
            }
            .buttonStyle(.plain)
            .disabled(isFinishing)
            .accessibilityIdentifier(
                isLastPage
                    ? "postLoginOnboardingGetStarted"
                    : "postLoginOnboardingContinue"
            )
        }
    }

    private var isLastPage: Bool {
        selectedPage == pages.count - 1
    }

    private func advance() {
        guard !isFinishing else { return }
        guard !isLastPage else {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            finish()
            return
        }

        transition(to: selectedPage + 1)
    }

    private func transition(to page: Int) {
        if page != selectedPage {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }

        if reduceMotion {
            selectedPage = page
            dragTranslation = 0
        } else {
            // Under-damped on purpose: the slide overshoots, bounces once and settles.
            withAnimation(.spring(response: 0.46, dampingFraction: 0.58)) {
                selectedPage = page
                dragTranslation = 0
            }
        }
    }

    private func finish() {
        guard !isFinishing else { return }
        isFinishing = true

        permissions.requestOnboardingPermissions {
            onComplete()
        }
    }
}

private struct DiscoverSpacesArtwork: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let iconNames = ["leaf.fill", "sun.max.fill", "cup.and.saucer.fill"]

    private static let cards = [
        (title: "343 Sansome", subtitle: "Rooftop garden"),
        (title: "Crocker Galleria", subtitle: "Sun terrace")
    ]

    var body: some View {
        ZStack {
            // The floating icons become physics bodies below, so only draw them statically when motion is reduced.
            OnboardingAmbientBackground(
                iconNames: Self.iconNames,
                showsFloatingIcons: reduceMotion
            )

            if reduceMotion {
                staticCards
            } else {
                OnboardingPhysicsField(seeds: seeds) { id in
                    switch id {
                    case 0, 1:
                        OnboardingPhotoCard(
                            title: Self.cards[id].title,
                            subtitle: Self.cards[id].subtitle
                        )
                    default:
                        OnboardingIconChip(
                            systemName: Self.iconNames[min(id - Self.cards.count, Self.iconNames.count - 1)]
                        )
                    }
                }
                .padding(16)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("post_login_onboarding.discover.artwork".localized)
    }

    private var staticCards: some View {
        ZStack {
            OnboardingPhotoCard(
                title: Self.cards[0].title,
                subtitle: Self.cards[0].subtitle
            )
            .frame(width: 150, height: 195)
            .rotationEffect(.degrees(-4))
            .offset(x: -74, y: 40)

            OnboardingPhotoCard(
                title: Self.cards[1].title,
                subtitle: Self.cards[1].subtitle
            )
            .frame(width: 150, height: 195)
            .rotationEffect(.degrees(4))
            .offset(x: 74, y: 40)
        }
    }

    private func seeds(_ size: CGSize) -> [OnboardingPhysicsSeed] {
        let cardWidth = min(146, (size.width - 44) / 2)
        let cardHeight = min(cardWidth * 1.3, size.height * 0.66)
        let cardSize = CGSize(width: cardWidth, height: cardHeight)
        let chipSize = CGSize(width: 44, height: 44)

        return [
            OnboardingPhysicsSeed(
                size: cardSize,
                dropPoint: CGPoint(x: 0.27, y: 0.3),
                rotation: -9,
                restRotation: -3
            ),
            OnboardingPhysicsSeed(
                size: cardSize,
                dropPoint: CGPoint(x: 0.73, y: 0.1),
                rotation: 8,
                restRotation: 3
            ),
            OnboardingPhysicsSeed(size: chipSize, shape: .circle, dropPoint: CGPoint(x: 0.14, y: 0.06)),
            OnboardingPhysicsSeed(size: chipSize, shape: .circle, dropPoint: CGPoint(x: 0.5, y: 0.02)),
            OnboardingPhysicsSeed(size: chipSize, shape: .circle, dropPoint: CGPoint(x: 0.87, y: 0.08))
        ]
    }
}

private struct OnboardingIconChip: View {
    let systemName: String

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(Color.accentColor.opacity(0.6))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.regularMaterial, in: Circle())
            .overlay(Circle().stroke(Color.primary.opacity(0.05), lineWidth: 1))
            .shadow(color: .black.opacity(0.08), radius: 7, y: 4)
    }
}

private struct FindNearbyArtwork: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.accentColor.opacity(0.055)
                    .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))

                Path { path in
                    path.move(to: CGPoint(x: proxy.size.width * 0.08, y: proxy.size.height * 0.74))
                    path.addCurve(
                        to: CGPoint(x: proxy.size.width * 0.92, y: proxy.size.height * 0.25),
                        control1: CGPoint(x: proxy.size.width * 0.28, y: proxy.size.height * 0.20),
                        control2: CGPoint(x: proxy.size.width * 0.64, y: proxy.size.height * 0.90)
                    )
                }
                .stroke(
                    Color.accentColor.opacity(0.28),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [5, 9])
                )

                OnboardingMapPin(label: "100 Pine")
                .offset(x: -92, y: 70)

                OnboardingMapPin(label: "201 Spear")
                .offset(x: 86, y: -66)

                VStack(spacing: 8) {
                    Image(systemName: "location.fill")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 54, height: 54)
                        .background(Color.accentColor, in: Circle())
                        .overlay(Circle().stroke(.white, lineWidth: 4))
                        .shadow(color: Color.accentColor.opacity(0.3), radius: 12, y: 7)

                    Text("post_login_onboarding.map.you".localized)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(.regularMaterial, in: Capsule())
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("post_login_onboarding.map.artwork".localized)
    }
}

private struct SavePlacesArtwork: View {
    var body: some View {
        ZStack {
            OnboardingAmbientBackground(
                iconNames: ["heart.fill", "checkmark.circle.fill", "bookmark.fill"]
            )

            VStack(spacing: 12) {
                SavedPlaceRow(
                    title: "135 Main",
                    detail: "Garden · Embarcadero",
                    systemImage: "heart.fill",
                    tint: .pink
                )
                .offset(x: -8)

                SavedPlaceRow(
                    title: "50 Beale",
                    detail: "Plaza · Financial District",
                    systemImage: "checkmark.circle.fill",
                    tint: .green
                )
                .offset(x: 8)

                SavedPlaceRow(
                    title: "555 California",
                    detail: "Terrace · Chinatown",
                    systemImage: "heart.fill",
                    tint: .pink
                )
                .offset(x: -3)
            }
            .padding(.horizontal, 22)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("post_login_onboarding.save.artwork".localized)
    }
}

private struct OnboardingAmbientBackground: View {
    let iconNames: [String]
    var showsFloatingIcons = true

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 40, style: .continuous)
                .fill(Color.accentColor.opacity(0.055))

            Circle()
                .fill(Color.accentColor.opacity(0.11))
                .frame(width: 180)
                .blur(radius: 2)

            if showsFloatingIcons {
                ForEach(Array(iconNames.enumerated()), id: \.offset) { index, name in
                    Image(systemName: name)
                        .font(.system(size: index == 1 ? 17 : 14, weight: .semibold))
                        .foregroundStyle(Color.accentColor.opacity(0.55))
                        .padding(10)
                        .background(.regularMaterial, in: Circle())
                        .offset(
                            x: index == 0 ? -130 : (index == 1 ? 125 : 112),
                            y: index == 0 ? -96 : (index == 1 ? -112 : 112)
                        )
                }
            }
        }
    }
}

private struct OnboardingPhotoCard: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            OnboardingPOPOSThumbnail(locationName: title)
                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))

            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.primary)
                .lineLimit(1)

            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(10)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.12), radius: 18, y: 10)
    }
}

private struct OnboardingMapPin: View {
    let label: String

    var body: some View {
        VStack(spacing: 5) {
            OnboardingPOPOSThumbnail(locationName: label)
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(.white, lineWidth: 4)
                )
                .shadow(color: .black.opacity(0.14), radius: 10, y: 6)

            Text(label)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.primary)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(.regularMaterial, in: Capsule())
        }
    }
}

private struct SavedPlaceRow: View {
    let title: String
    let detail: String
    let systemImage: String
    let tint: Color

    var body: some View {
        HStack(spacing: 13) {
            OnboardingPOPOSThumbnail(locationName: title)
                .frame(width: 76, height: 70)
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)

                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .background(tint.opacity(0.1), in: Circle())
        }
        .padding(10)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.primary.opacity(0.055), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.09), radius: 14, y: 7)
    }
}

/// Artwork photo pulled through the same offline pack → cache → Storage chain as the rest of
/// the app. Deliberately quieter than `POPOSPhotoView`: this is decoration, so a failure fades
/// to a leaf tile rather than offering a retry button on a 72pt map pin.
private struct OnboardingPOPOSThumbnail: View {
    let locationName: String

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .transition(.opacity)
            } else {
                LinearGradient(
                    colors: [Color.accentColor.opacity(0.2), Color.accentColor.opacity(0.08)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                Image(systemName: "leaf.fill")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
            }
        }
        .clipped()
        .task(id: locationName) {
            guard image == nil else { return }
            guard let loaded = try? await POPOSImageLoader.shared.image(for: Self.request(for: locationName)) else {
                return
            }
            withAnimation(.easeOut(duration: 0.25)) {
                image = loaded
            }
        }
    }

    /// Falls back to the derived Storage path so the artwork does not sit empty while the
    /// Firestore metadata fetch that fills the catalog is still in flight.
    @MainActor
    private static func request(for locationName: String) -> POPOSImageRequest {
        let popoID = POPOSImageIdentity.popoID(forLocationName: locationName)
        let set = POPOSImageCatalogStore.current.imageSet(forPOPOID: popoID)
        let storagePath = set?.thumbnailStoragePath
            ?? POPOSImageIdentity.storagePath(popoID: popoID, variant: .thumbnail)
        return POPOSImageRequest(
            storagePath: storagePath,
            bundledImageName: nil,
            role: .card,
            imageVersion: set?.imageVersion ?? 0
        )
    }
}

#Preview("Post-login onboarding") {
    PostLoginOnboardingView(onComplete: {})
}
