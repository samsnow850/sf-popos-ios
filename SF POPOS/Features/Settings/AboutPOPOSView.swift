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
    
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Hero Image Section
                HeroImageSection(
                    image: heroImage,
                    location: heroLocation,
                    appear: appearAnimation
                )
                .padding(.horizontal, 16)
                .padding(.top, 8)
                
                // Mission Section
                MissionSection(appear: appearAnimation)
                    .padding(.horizontal, 16)
                    .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                
                // Visual Diversity Grid
                VisualDiversityGrid(
                    atriumImage: atriumImage,
                    plazaImage: plazaImage,
                    terraceImage: terraceImage,
                    groveImage: groveImage,
                    appear: appearAnimation
                )
                .padding(.horizontal, 16)
                .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                
                // App Features Section
                AppFeaturesSection(appear: appearAnimation)
                    .padding(.horizontal, 16)
                    .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                
                // Footer
                AboutFooter()
                    .padding(.horizontal, 16)
                    .padding(.top, horizontalSizeClass == .compact ? 24 : 40)
                    .padding(.bottom, horizontalSizeClass == .compact ? 24 : 40)
            }
        }
        .navigationTitle("about_popos.title".localized)
        .navigationBarTitleDisplayMode(.inline)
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

// MARK: - About POPOS Components

// Hero Image Section
struct HeroImageSection: View {
    let image: UIImage?
    let location: POPOSLocation
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var heroHeight: CGFloat {
        horizontalSizeClass == .compact ? 280 : 400
    }
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 32 : 42
    }
    
    private var volumeFontSize: CGFloat {
        horizontalSizeClass == .compact ? 10 : 12
    }
    
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Background Image
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(height: heroHeight)
                    .clipped()
                    .overlay {
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.8)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.3))
                    .frame(height: heroHeight)
            }
            
            // Overlay Content
            VStack(alignment: .leading, spacing: 6) {
                Text("about_popos.hero.volume".localized)
                    .font(.system(size: volumeFontSize, weight: .black))
                    .foregroundColor(Color(red: 0.075, green: 0.925, blue: 0.427)) // Primary green
                    .tracking(2)
                
                Text("about_popos.hero.title".localized)
                    .font(.system(size: titleFontSize, weight: .black))
                    .foregroundColor(.white)
                    .lineSpacing(horizontalSizeClass == .compact ? -6 : -8)
                    .tracking(-0.5)
                
                Rectangle()
                    .fill(Color(red: 0.075, green: 0.925, blue: 0.427))
                    .frame(width: horizontalSizeClass == .compact ? 40 : 48, height: 4)
                    .cornerRadius(2)
            }
            .padding(horizontalSizeClass == .compact ? 16 : 24)
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 20)
            .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.1), value: appear)
        }
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
    }
}

// Mission Section
struct MissionSection: View {
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 28 : 36
    }
    
    private var quoteFontSize: CGFloat {
        horizontalSizeClass == .compact ? 16 : 18
    }
    
    private var descriptionFontSize: CGFloat {
        horizontalSizeClass == .compact ? 14 : 16
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 12 : 16) {
            // Our Philosophy Label
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(red: 0.075, green: 0.925, blue: 0.427))
                    .frame(width: 8, height: 8)
                Text("about_popos.mission.philosophy".localized)
                    .font(.system(size: horizontalSizeClass == .compact ? 10 : 12, weight: .bold))
                    .foregroundColor(.secondary)
                    .tracking(2)
            }
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 10)
            .animation(.easeOut(duration: 0.5).delay(0.2), value: appear)
            
            // The POPOS Mission Title
            Text("about_popos.mission.title".localized)
                .font(.system(size: titleFontSize, weight: .black))
                        .foregroundColor(.primary)
                .tracking(-1)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.3), value: appear)
            
            // Quote
            Text("about_popos.mission.quote".localized)
                .font(.system(size: quoteFontSize, weight: .medium))
                .foregroundColor(.primary.opacity(0.8))
                .italic()
                .padding(.leading, 16)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(Color(red: 0.075, green: 0.925, blue: 0.427).opacity(0.3))
                        .frame(width: 4)
                }
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.4), value: appear)
            
            // Description
            Text("about_popos.mission.description".localized)
                .font(.system(size: descriptionFontSize))
                        .foregroundColor(.secondary)
                        .lineSpacing(4)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.5), value: appear)
        }
    }
}

// Visual Diversity Grid
struct VisualDiversityGrid: View {
    let atriumImage: UIImage?
    let plazaImage: UIImage?
    let terraceImage: UIImage?
    let groveImage: UIImage?
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var atriumHeight: CGFloat {
        horizontalSizeClass == .compact ? 200 : 280
    }
    
    private var plazaHeight: CGFloat {
        horizontalSizeClass == .compact ? 110 : 160
    }
    
    private var terraceHeight: CGFloat {
        horizontalSizeClass == .compact ? 140 : 192
    }
    
    private var groveHeight: CGFloat {
        horizontalSizeClass == .compact ? 160 : 224
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 16 : 24) {
            Text("about_popos.visual_diversity.title".localized)
                .font(.system(size: horizontalSizeClass == .compact ? 10 : 12, weight: .black))
                .foregroundColor(.primary)
                .tracking(2)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.6), value: appear)
            
            // Masonry Grid
            VStack(spacing: horizontalSizeClass == .compact ? 8 : 12) {
                HStack(spacing: horizontalSizeClass == .compact ? 8 : 12) {
                    // Atriums - Tall
                    ImageCard(
                        image: atriumImage,
                        title: "about_popos.visual_diversity.atriums".localized,
                        height: atriumHeight,
                        delay: 0.7,
                        appear: appear
                    )
                    
                    VStack(spacing: horizontalSizeClass == .compact ? 8 : 12) {
                        // Plazas
                        ImageCard(
                            image: plazaImage,
                            title: "about_popos.visual_diversity.plazas".localized,
                            height: plazaHeight,
                            delay: 0.75,
                            appear: appear
                        )
                        
                        // Terraces
                        ImageCard(
                            image: terraceImage,
                            title: "about_popos.visual_diversity.terraces".localized,
                            height: terraceHeight,
                            delay: 0.8,
                            appear: appear
                        )
                    }
                }
                
                // Urban Groves - Wide
                WideImageCard(
                    image: groveImage,
                    title: "about_popos.visual_diversity.urban_groves".localized,
                    subtitle: "about_popos.visual_diversity.urban_groves_subtitle".localized,
                    height: groveHeight,
                    delay: 0.85,
                    appear: appear
                )
            }
        }
    }
}

// Image Card Component
struct ImageCard: View {
    let image: UIImage?
    let title: String
    let height: CGFloat
    let delay: Double
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 12 : 14
    }
    
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(height: height)
                    .clipped()
                    .overlay {
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.6)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.3))
                    .frame(height: height)
            }
            
            Text(title)
                .font(.system(size: titleFontSize, weight: .bold))
                .foregroundColor(.white)
                .padding(horizontalSizeClass == .compact ? 12 : 16)
        }
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
        .opacity(appear ? 1 : 0)
        .scaleEffect(appear ? 1 : 0.9)
        .animation(.spring(response: 0.5, dampingFraction: 0.75).delay(delay), value: appear)
    }
}

// Wide Image Card Component
struct WideImageCard: View {
    let image: UIImage?
    let title: String
    let subtitle: String
    let height: CGFloat
    let delay: Double
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    @Environment(\.dismiss) var dismiss
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 18 : 20
    }
    
    private var subtitleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 10 : 12
    }
    
    var body: some View {
        Button(action: {
            // Navigate to home tab
            NotificationCenter.default.post(name: NSNotification.Name("SwitchToHomeTab"), object: nil)
            dismiss()
        }) {
            ZStack(alignment: .bottomLeading) {
                if let image = image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(height: height)
                        .clipped()
                        .overlay {
                            LinearGradient(
                                colors: [.clear, .black.opacity(0.6)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        }
                } else {
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(height: height)
                }
                
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.system(size: titleFontSize, weight: .black))
                            .foregroundColor(.white)
                        Text(subtitle)
                            .font(.system(size: subtitleFontSize))
                            .foregroundColor(.white.opacity(0.7))
                    }
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.system(size: horizontalSizeClass == .compact ? 20 : 24, weight: .bold))
                        .foregroundColor(Color(red: 0.075, green: 0.925, blue: 0.427))
                }
                .padding(horizontalSizeClass == .compact ? 16 : 24)
            }
        }
        .buttonStyle(.plain)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
        .opacity(appear ? 1 : 0)
        .scaleEffect(appear ? 1 : 0.9)
        .animation(.spring(response: 0.5, dampingFraction: 0.75).delay(delay), value: appear)
    }
}

// App Features Section
struct AppFeaturesSection: View {
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    var body: some View {
        VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 12 : 16) {
            Text("about_popos.features.title".localized)
                .font(.system(size: horizontalSizeClass == .compact ? 16 : 18, weight: .black))
                .foregroundColor(.primary)
                .tracking(-0.5)
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 10)
                .animation(.easeOut(duration: 0.5).delay(0.9), value: appear)
            
            VStack(spacing: horizontalSizeClass == .compact ? 12 : 16) {
                // Smart Discovery Card
                FeatureCard(
                    icon: "location.fill",
                    title: "about_popos.features.smart_discovery.title".localized,
                    description: "about_popos.features.smart_discovery.description".localized,
                    isPrimary: true,
                    delay: 1.0,
                    appear: appear
                )
                
                // Favorites Card
                FeatureCard(
                    icon: "heart.fill",
                    title: "about_popos.features.favorites.title".localized,
                    description: "about_popos.features.favorites.description".localized,
                    isPrimary: false,
                    delay: 1.1,
                    appear: appear
                )
                
                // Detailed Information Card
                FeatureCard(
                    icon: "info.circle.fill",
                    title: "about_popos.features.detailed_info.title".localized,
                    description: "about_popos.features.detailed_info.description".localized,
                    isPrimary: false,
                    delay: 1.2,
                    appear: appear
                )
            }
        }
    }
}

// Feature Card Component
struct FeatureCard: View {
    let icon: String
    let title: String
    let description: String
    let isPrimary: Bool
    var badge: String? = nil
    let delay: Double
    let appear: Bool
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    private var iconSize: CGFloat {
        horizontalSizeClass == .compact ? 28 : 32
    }
    
    private var titleFontSize: CGFloat {
        horizontalSizeClass == .compact ? 20 : 24
    }
    
    private var descriptionFontSize: CGFloat {
        horizontalSizeClass == .compact ? 13 : 14
    }
    
    private var backgroundIconSize: CGFloat {
        horizontalSizeClass == .compact ? 100 : 120
    }
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: horizontalSizeClass == .compact ? 10 : 12) {
                HStack {
                    Image(systemName: icon)
                        .font(.system(size: iconSize))
                        .foregroundColor(isPrimary ? .white : Color(red: 0.075, green: 0.925, blue: 0.427))
                    
                    if let badge = badge {
                        Spacer()
                        Text(badge)
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(Color(red: 0.075, green: 0.925, blue: 0.427))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color(red: 0.075, green: 0.925, blue: 0.427).opacity(0.2))
                            .cornerRadius(4)
                    }
                }
                
                Text(title)
                    .font(.system(size: titleFontSize, weight: .black))
                    .foregroundColor(isPrimary ? .white : .primary)
                
                Text(description)
                    .font(.system(size: descriptionFontSize))
                    .foregroundColor(isPrimary ? .white.opacity(0.9) : .secondary)
                    .lineSpacing(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(horizontalSizeClass == .compact ? 18 : 24)
            .background {
                if isPrimary {
                    ZStack {
                        Color(red: 0.075, green: 0.925, blue: 0.427)
                        Image(systemName: "location.fill")
                            .font(.system(size: backgroundIconSize))
                            .foregroundColor(.white.opacity(0.1))
                            .offset(x: 30, y: 30)
                    }
                } else {
                    Color(.systemBackground)
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                        }
                }
            }
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
        }
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 20)
        .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(delay), value: appear)
    }
}

// About Footer
struct AboutFooter: View {
    @State private var selectedURL: URL?
    
    var body: some View {
        VStack(spacing: 16) {
            Text("about_popos.footer.app_name".localized)
                .font(.system(size: 12, weight: .black))
                .foregroundColor(.primary)
                .tracking(3)
            
            Text("about_popos.footer.description".localized)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .padding(.horizontal, 20)
            
            HStack(spacing: 24) {
                Button(action: {
                    if let url = URL(string: "https://snowstudios.app/apps/sf-popos") {
                        openURL(url, selectedURL: $selectedURL)
                    }
                }) {
                    Image(systemName: "globe")
                        .font(.system(size: 16))
                        .foregroundColor(.secondary.opacity(0.4))
                }
                
                Image(systemName: "heart.fill")
                    .font(.system(size: 16))
                    .foregroundColor(.secondary.opacity(0.4))
                
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 16))
                    .foregroundColor(.secondary.opacity(0.4))
            }
        }
        .padding(.vertical, 32)
        .inAppSafariSheet(url: $selectedURL)
    }
}
