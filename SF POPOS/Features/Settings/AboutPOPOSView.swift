//
//  AboutPOPOSView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import FirebaseAnalytics
import SwiftUI
import UIKit

// About POPOS View
struct AboutPOPOSView: View {
    @State private var appearAnimation = false
    @State private var heroImage: UIImage?
    @State private var atriumImage: UIImage?
    @State private var plazaImage: UIImage?
    @State private var terraceImage: UIImage?
    @State private var groveImage: UIImage?
    
    // Get locations for each category
    private var heroLocation: POPOSLocation {
        LocationDataManager.shared.allLocations.first { $0.name == "100 First" } ?? LocationDataManager.shared.allLocations[0]
    }
    
    private var atriumLocation: POPOSLocation {
        LocationDataManager.shared.allLocations.first { $0.name == "Millenium Tower Atrium" } ?? LocationDataManager.shared.allLocations.first { $0.amenities?.contains("Atrium") == true } ?? LocationDataManager.shared.allLocations[0]
    }
    
    private var plazaLocation: POPOSLocation {
        LocationDataManager.shared.allLocations.first { $0.name == "101 California" } ?? LocationDataManager.shared.allLocations.first { $0.amenities?.contains("Plaza") == true } ?? LocationDataManager.shared.allLocations[0]
    }
    
    private var terraceLocation: POPOSLocation {
        LocationDataManager.shared.allLocations.first { $0.name == "150 California" } ?? LocationDataManager.shared.allLocations.first { $0.amenities?.contains("Terrace") == true } ?? LocationDataManager.shared.allLocations[0]
    }
    
    private var groveLocation: POPOSLocation {
        LocationDataManager.shared.allLocations.first { $0.name == "Transamerica Redwood Park" } ?? LocationDataManager.shared.allLocations.first { $0.amenities?.contains("Garden") == true } ?? LocationDataManager.shared.allLocations[0]
    }
    
    @State private var selectedURL: URL?
    @Environment(\.dismiss) private var dismiss

    private var spaceCount: Int { LocationOverrides.publicCatalog().count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 40) {
                AboutPOPOSHero(image: heroImage, appear: appearAnimation)

                AboutPOPOSWhatIs(spaceCount: spaceCount, appear: appearAnimation)
                    .padding(.horizontal, 20)

                AboutPOPOSUseCases()
                    .padding(.horizontal, 20)

                AboutPOPOSCapabilities()
                    .padding(.horizontal, 20)

                AboutPOPOSHowItWorks()
                    .padding(.horizontal, 20)

                VStack(alignment: .leading, spacing: 20) {
                    Text("about_popos.v35.kinds.title".localized)
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 20)

                    AboutPOPOSCategoryCarousel(
                        atriumImage: atriumImage,
                        plazaImage: plazaImage,
                        terraceImage: terraceImage,
                        groveImage: groveImage
                    )

                    Button {
                        NotificationCenter.default.post(name: NSNotification.Name("SwitchToHomeTab"), object: nil)
                        dismiss()
                    } label: {
                        HStack(spacing: 8) {
                            Text("about_popos.v35.browse_all".localized(with: spaceCount))
                                .font(.headline)
                            Image(systemName: "arrow.right")
                                .font(.subheadline.weight(.bold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                    .buttonBorderShape(.capsule)
                    .controlSize(.extraLarge)
                    .onboardingPrimaryButtonStyle()
                    .padding(.horizontal, 20)
                }

                AboutPOPOSFooter(selectedURL: $selectedURL)
                    .padding(.horizontal, 20)
            }
            .padding(.bottom, 40)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .hideTabBarWhenVisible()
        .analyticsScreen(name: "about_popos", class: "AboutPOPOSView")
        .navigationTitle("about_popos.title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .inAppSafariSheet(url: $selectedURL)
        .onAppear {
            appearAnimation = true
        }
        .task {
            await loadImages()
        }
    }

    /// Loads the five showcase photos through the shared loader, so they come from the offline
    /// pack, the cache, or Firebase Storage like every other photo in the app.
    private func loadImages() async {
        heroImage = await image(for: heroLocation, role: .detail)
        atriumImage = await image(for: atriumLocation, role: .card)
        plazaImage = await image(for: plazaLocation, role: .card)
        terraceImage = await image(for: terraceLocation, role: .card)
        groveImage = await image(for: groveLocation, role: .card)
    }

    private func image(for location: POPOSLocation, role: POPOSImageRole) async -> UIImage? {
        let set = POPOSImageCatalogStore.imageSet(for: location)
        let storagePath = role == .detail
            ? (set?.mainImageStoragePath ?? set?.thumbnailStoragePath)
            : (set?.thumbnailStoragePath ?? set?.mainImageStoragePath)
        let request = POPOSImageRequest(
            storagePath: storagePath,
            bundledImageName: location.hasBundledImage ? location.imageName : nil,
            role: role,
            imageVersion: set?.imageVersion ?? 0
        )
        guard !request.isEmpty else { return nil }
        return try? await POPOSImageLoader.shared.image(for: request)
    }
}

// MARK: - Components

private extension View {
    /// Fade + rise entrance.
    func aboutPOPOSReveal(_ appear: Bool, delay: Double) -> some View {
        self
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 16)
            .animation(.smooth(duration: 0.6).delay(delay), value: appear)
    }
}

/// Edge-to-edge photo header with square corners.
private struct AboutPOPOSHero: View {
    let image: UIImage?
    let appear: Bool
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var height: CGFloat { horizontalSizeClass == .compact ? 420 : 520 }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let image {
                GeometryReader { proxy in
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                }
            } else {
                LinearGradient(
                    colors: [Color.accentColor.opacity(0.3), Color.accentColor.opacity(0.6)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }

            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.4),
                    .init(color: .black.opacity(0.7), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 14) {
                Text("about_popos.v35.hero.eyebrow".localized)
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .tracking(1.5)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .onboardingGlassSurface(in: Capsule())

                Text("about_popos.v35.hero.title".localized)
                    .font(.system(size: 38, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)

                Text("about_popos.v35.hero.subtitle".localized)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(24)
            .aboutPOPOSReveal(appear, delay: 0.1)
        }
        .frame(height: height)
        .clipped()
    }
}

private struct AboutPOPOSSectionTitle: View {
    let eyebrow: String?
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let eyebrow {
                Text(eyebrow)
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .tracking(1.5)
                    .foregroundStyle(Color.accentColor)
            }
            Text(title)
                .font(.system(size: 28, weight: .heavy, design: .rounded))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Plain-language answer to "what is a POPOS?".
private struct AboutPOPOSWhatIs: View {
    let spaceCount: Int
    let appear: Bool

    private let badges: [(icon: String, key: String)] = [
        ("ticket", "about_popos.v35.what.badge.free"),
        ("person.3", "about_popos.v35.what.badge.everyone"),
        ("cart.badge.minus", "about_popos.v35.what.badge.no_purchase")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AboutPOPOSSectionTitle(
                eyebrow: "about_popos.v35.what.eyebrow".localized,
                title: "about_popos.v35.what.title".localized
            )
            .aboutPOPOSReveal(appear, delay: 0.2)

            Text("about_popos.v35.what.body".localized)
                .font(.body)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .aboutPOPOSReveal(appear, delay: 0.3)

            Text("about_popos.v35.what.examples".localized)
                .font(.body)
                .foregroundStyle(.secondary)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .aboutPOPOSReveal(appear, delay: 0.4)

            FlowBadges(badges: badges)
                .aboutPOPOSReveal(appear, delay: 0.5)

            HStack(spacing: 14) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                Text("about_popos.v35.what.count".localized(with: spaceCount))
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .aboutPOPOSReveal(appear, delay: 0.6)
        }
    }
}

private struct FlowBadges: View {
    let badges: [(icon: String, key: String)]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { content }
            VStack(alignment: .leading, spacing: 8) { content }
        }
    }

    @ViewBuilder
    private var content: some View {
        ForEach(badges, id: \.key) { badge in
            Label(badge.key.localized, systemImage: badge.icon)
                .font(.system(.footnote, design: .rounded, weight: .semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(.secondarySystemGroupedBackground), in: Capsule())
                .fixedSize()
        }
    }
}

/// Who the app is for: four everyday reasons to visit.
private struct AboutPOPOSUseCases: View {
    private let cases: [(icon: String, title: String, text: String, tint: Color)] = [
        ("fork.knife", "about_popos.v35.use.lunch.title", "about_popos.v35.use.lunch.text", .orange),
        ("laptopcomputer", "about_popos.v35.use.work.title", "about_popos.v35.use.work.text", .blue),
        ("leaf.fill", "about_popos.v35.use.breather.title", "about_popos.v35.use.breather.text", .green),
        ("person.2.fill", "about_popos.v35.use.meet.title", "about_popos.v35.use.meet.text", .pink)
    ]

    private let columns = [GridItem(.flexible(), spacing: 12, alignment: .top), GridItem(.flexible(), spacing: 12, alignment: .top)]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AboutPOPOSSectionTitle(
                eyebrow: "about_popos.v35.use.eyebrow".localized,
                title: "about_popos.v35.use.title".localized
            )

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(cases, id: \.title) { item in
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: item.icon)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(item.tint)
                            .frame(width: 40, height: 40)
                            .background(item.tint.opacity(0.15), in: Circle())
                        Text(item.title.localized)
                            .font(.system(.headline, design: .rounded))
                        Text(item.text.localized)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                }
            }
        }
    }
}

/// What the app actually does, one row each.
private struct AboutPOPOSCapabilities: View {
    private let rows: [(icon: String, title: String, text: String)] = [
        ("clock", "about_popos.v35.cap.open.title", "about_popos.v35.cap.open.text"),
        ("map", "about_popos.v35.cap.near.title", "about_popos.v35.cap.near.text"),
        ("info.circle", "about_popos.v35.cap.info.title", "about_popos.v35.cap.info.text"),
        ("location.fill", "about_popos.v35.cap.directions.title", "about_popos.v35.cap.directions.text"),
        ("heart", "about_popos.v35.cap.favorites.title", "about_popos.v35.cap.favorites.text"),
        ("arrow.down.circle", "about_popos.v35.cap.offline.title", "about_popos.v35.cap.offline.text")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AboutPOPOSSectionTitle(
                eyebrow: "about_popos.v35.cap.eyebrow".localized,
                title: "about_popos.v35.cap.title".localized
            )

            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    HStack(alignment: .top, spacing: 16) {
                        Image(systemName: row.icon)
                            .font(.system(size: 19, weight: .medium))
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 44, height: 44)
                            .onboardingGlassSurface(in: Circle())

                        VStack(alignment: .leading, spacing: 4) {
                            Text(row.title.localized)
                                .font(.system(.headline, design: .rounded))
                            Text(row.text.localized)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)

                    if index < rows.count - 1 {
                        Divider().padding(.leading, 76)
                    }
                }
            }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
    }
}

/// Three steps from opening the app to walking in.
private struct AboutPOPOSHowItWorks: View {
    private let steps: [(title: String, text: String)] = [
        ("about_popos.v35.how.1.title", "about_popos.v35.how.1.text"),
        ("about_popos.v35.how.2.title", "about_popos.v35.how.2.text"),
        ("about_popos.v35.how.3.title", "about_popos.v35.how.3.text")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AboutPOPOSSectionTitle(
                eyebrow: "about_popos.v35.how.eyebrow".localized,
                title: "about_popos.v35.how.title".localized
            )

            VStack(alignment: .leading, spacing: 18) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: 16) {
                        Text("\(index + 1)")
                            .font(.system(.headline, design: .rounded, weight: .heavy))
                            .foregroundStyle(Color(.systemBackground))
                            .frame(width: 34, height: 34)
                            .background(Color.primary, in: Circle())

                        VStack(alignment: .leading, spacing: 3) {
                            Text(step.title.localized)
                                .font(.system(.headline, design: .rounded))
                            Text(step.text.localized)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }
}

/// Swipeable row of tall photo cards, staggered in height.
private struct AboutPOPOSCategoryCarousel: View {
    let atriumImage: UIImage?
    let plazaImage: UIImage?
    let terraceImage: UIImage?
    let groveImage: UIImage?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                card(atriumImage, "about_popos.visual_diversity.atriums", height: 340)
                card(plazaImage, "about_popos.visual_diversity.plazas", height: 300)
                card(terraceImage, "about_popos.visual_diversity.terraces", height: 340)
                card(groveImage, "about_popos.visual_diversity.urban_groves", height: 300)
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 20, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
    }

    private func card(_ image: UIImage?, _ titleKey: String, height: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 236, height: height)
                    .clipped()
            } else {
                LinearGradient(
                    colors: [Color.accentColor.opacity(0.2), Color.accentColor.opacity(0.4)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .frame(width: 236, height: height)
            }

            Text(titleKey.localized)
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .onboardingGlassSurface(in: Capsule())
                .padding(14)
        }
        .frame(width: 236, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

private struct AboutPOPOSFooter: View {
    @Binding var selectedURL: URL?

    private var versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        return "about_popos.v35.footer.version".localized(with: version)
    }

    var body: some View {
        VStack(spacing: 14) {
            Text("about_popos.v35.footer.data".localized)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            Text("about_popos.v35.footer.credit".localized)
                .font(.footnote.weight(.semibold))
                .multilineTextAlignment(.center)

            Button {
                if let url = URL(string: "https://snowstudios.app/sf-popos") {
                    openURL(url, selectedURL: $selectedURL)
                }
            } label: {
                Label("about_developer.website.action".localized, systemImage: "globe")
                    .fontWeight(.semibold)
            }
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .onboardingSecondaryButtonStyle()

            Text(versionText)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }
}
