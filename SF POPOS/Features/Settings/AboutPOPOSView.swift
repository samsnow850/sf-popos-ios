//
//  AboutPOPOSView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 44) {
                AboutPOPOSHero(image: heroImage, appear: appearAnimation)

                AboutPOPOSMission(appear: appearAnimation)
                    .padding(.horizontal, 20)

                VStack(alignment: .leading, spacing: 20) {
                    Text("about_popos.visual_diversity.title".localized.localizedCapitalized)
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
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
                            Text("about_popos.visual_diversity.urban_groves_subtitle".localized)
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

                AboutPOPOSFeatures()
                    .padding(.horizontal, 20)

                AboutPOPOSFooter(selectedURL: $selectedURL)
                    .padding(.horizontal, 20)
            }
            .padding(.bottom, 40)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .hideTabBarWhenVisible()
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

    private var height: CGFloat { horizontalSizeClass == .compact ? 380 : 500 }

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
                Text("about_popos.hero.volume".localized)
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .tracking(1.5)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .onboardingGlassSurface(in: Capsule())

                Text("about_popos.hero.title".localized)
                    .font(.system(size: 46, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .lineSpacing(-4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(24)
            .aboutPOPOSReveal(appear, delay: 0.1)
        }
        .frame(height: height)
        .clipped()
    }
}

private struct AboutPOPOSMission: View {
    let appear: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("about_popos.mission.philosophy".localized)
                .font(.system(.caption, design: .rounded, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(Color.accentColor)
                .aboutPOPOSReveal(appear, delay: 0.2)

            Text("about_popos.mission.title".localized)
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .fixedSize(horizontal: false, vertical: true)
                .aboutPOPOSReveal(appear, delay: 0.3)

            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: "quote.opening")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Color.accentColor)

                Text("about_popos.mission.quote".localized)
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .aboutPOPOSReveal(appear, delay: 0.4)

            Text("about_popos.mission.description".localized)
                .font(.body)
                .foregroundStyle(.secondary)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .aboutPOPOSReveal(appear, delay: 0.5)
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

/// One grouped card with a row per feature (replaces the stacked green/white cards).
private struct AboutPOPOSFeatures: View {
    private let rows: [(icon: String, title: String, description: String)] = [
        ("location", "about_popos.features.smart_discovery.title", "about_popos.features.smart_discovery.description"),
        ("heart", "about_popos.features.favorites.title", "about_popos.features.favorites.description"),
        ("info.circle", "about_popos.features.detailed_info.title", "about_popos.features.detailed_info.description")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("about_popos.features.title".localized)
                .font(.system(size: 30, weight: .heavy, design: .rounded))

            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    HStack(alignment: .top, spacing: 16) {
                        Image(systemName: row.icon)
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 48, height: 48)
                            .onboardingGlassSurface(in: Circle())

                        VStack(alignment: .leading, spacing: 4) {
                            Text(row.title.localized)
                                .font(.system(.headline, design: .rounded))
                            Text(row.description.localized)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)

                    if index < rows.count - 1 {
                        Divider().padding(.leading, 82)
                    }
                }
            }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
    }
}

private struct AboutPOPOSFooter: View {
    @Binding var selectedURL: URL?

    var body: some View {
        VStack(spacing: 14) {
            Text("about_popos.footer.app_name".localized)
                .font(.system(.caption, design: .monospaced, weight: .semibold))
                .tracking(2)

            Text("about_popos.footer.description".localized)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .padding(.horizontal, 12)

            Button {
                if let url = URL(string: "https://snowstudios.app/apps/sf-popos") {
                    openURL(url, selectedURL: $selectedURL)
                }
            } label: {
                Image(systemName: "globe")
                    .font(.system(size: 18, weight: .medium))
                    .frame(width: 24, height: 24)
            }
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .onboardingSecondaryButtonStyle()
            .accessibilityLabel("about_popos.footer.app_name".localized)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }
}
