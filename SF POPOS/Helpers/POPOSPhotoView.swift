//
//  POPOSPhotoView.swift
//  SF POPOS
//
//  The single reusable POPOS photo view. Home cards, the map carousel, and the details page
//  all use it, so caching, cancellation, fallbacks, and error states behave identically
//  everywhere.
//
//  A load starts when the view appears and is cancelled when it disappears or its request
//  changes, so scrolling quickly past a card does not keep paying for its photo.
//

import SwiftUI
import POPOSShared

extension Array where Element == POPOSLocation {
    /// Keep the current order within each group while moving photo placeholders last.
    @MainActor
    func withPhotosFirst() -> [POPOSLocation] {
        var withPhotos: [POPOSLocation] = []
        var withoutPhotos: [POPOSLocation] = []
        for location in self {
            if POPOSImageCatalogStore.showsImages(for: location) {
                withPhotos.append(location)
            } else {
                withoutPhotos.append(location)
            }
        }
        return withPhotos + withoutPhotos
    }
}

// MARK: - Request builders

extension POPOSImageRequest {
    /// Small photo for Home, Favorites, and Search cards.
    @MainActor
    static func card(for location: POPOSLocation) -> POPOSImageRequest {
        let set = POPOSImageCatalogStore.imageSet(for: location)
        return POPOSImageRequest(
            storagePath: thumbnailStoragePath(for: location),
            bundledImageName: bundledImageName(for: location),
            role: .card,
            imageVersion: set?.imageVersion ?? 0
        )
    }

    /// Small photo for the map carousel.
    @MainActor
    static func mapThumbnail(for location: POPOSLocation) -> POPOSImageRequest {
        let set = POPOSImageCatalogStore.imageSet(for: location)
        return POPOSImageRequest(
            storagePath: thumbnailStoragePath(for: location),
            bundledImageName: bundledImageName(for: location),
            role: .mapThumbnail,
            imageVersion: set?.imageVersion ?? 0
        )
    }

    /// Every photo for the details carousel, hero first.
    ///
    /// Cloud photos win when metadata exists; the matching bundled photo is carried along as
    /// a per-slide fallback until the bundled images are removed from the app.
    @MainActor
    static func detailCarousel(for location: POPOSLocation) -> [POPOSImageRequest] {
        guard POPOSImageCatalogStore.showsImages(for: location) else { return [] }

        let bundledNames = location.hasBundledImage ? location.getAllImagePaths() : []
        guard let set = POPOSImageCatalogStore.imageSet(for: location), set.hasImages else {
            return bundledNames.map {
                POPOSImageRequest(storagePath: nil, bundledImageName: $0, role: .detail, imageVersion: 0)
            }
        }

        return set.displayStoragePaths.enumerated().map { index, storagePath in
            POPOSImageRequest(
                storagePath: storagePath,
                bundledImageName: index < bundledNames.count ? bundledNames[index] : nil,
                role: .detail,
                imageVersion: set.imageVersion
            )
        }
    }

    @MainActor
    private static func thumbnailStoragePath(for location: POPOSLocation) -> String? {
        guard POPOSImageCatalogStore.showsImages(for: location),
              let set = POPOSImageCatalogStore.imageSet(for: location) else {
            return nil
        }
        return set.thumbnailStoragePath ?? set.mainImageStoragePath
    }

    @MainActor
    private static func bundledImageName(for location: POPOSLocation) -> String? {
        guard POPOSImageCatalogStore.showsImages(for: location), location.hasBundledImage else {
            return nil
        }
        return location.imageName
    }
}

// MARK: - Photo view

struct POPOSPhotoView: View {
    let request: POPOSImageRequest
    var contentMode: ContentMode = .fill
    /// Icon size for the "photo coming soon" / error card.
    var placeholderIconSize: CGFloat = 38
    var showsPlaceholderSubtitle: Bool = true
    /// VoiceOver description of the photo. `nil` marks the image decorative.
    var accessibilityDescription: String?

    @State private var image: UIImage?
    @State private var loadedCacheKey: String?
    @State private var didFail = false
    @State private var retryToken = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        request: POPOSImageRequest,
        contentMode: ContentMode = .fill,
        placeholderIconSize: CGFloat = 38,
        showsPlaceholderSubtitle: Bool = true,
        accessibilityDescription: String? = nil
    ) {
        self.request = request
        self.contentMode = contentMode
        self.placeholderIconSize = placeholderIconSize
        self.showsPlaceholderSubtitle = showsPlaceholderSubtitle
        self.accessibilityDescription = accessibilityDescription
        // Seeded from the memory cache so a card scrolled back into view does not flash.
        let cached = POPOSImageMemoryCache.shared.image(forKey: request.cacheKey)
        _image = State(initialValue: cached)
        _loadedCacheKey = State(initialValue: cached == nil ? nil : request.cacheKey)
    }

    var body: some View {
        content
            .task(id: taskIdentity) {
                await load()
            }
    }

    @ViewBuilder
    private var content: some View {
        if let image, loadedCacheKey == request.cacheKey {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: contentMode)
                .accessibilityLabel(accessibilityLabelText)
                .accessibilityHidden(accessibilityDescription == nil)
        } else if didFail {
            LocationImagePlaceholderView(
                iconSize: placeholderIconSize,
                showSubtitle: showsPlaceholderSubtitle
            )
            .overlay(alignment: .bottomTrailing) {
                Button {
                    retryToken += 1
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.footnote.weight(.semibold))
                        .padding(8)
                        .background(.thinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .padding(8)
                .accessibilityLabel(Text("popos.image.retry".localized))
            }
        } else {
            POPOSPhotoShimmer(isAnimated: !reduceMotion)
                .accessibilityLabel(Text("popos.image.loading".localized))
        }
    }

    /// Changing this restarts `.task`, which also cancels the previous load.
    private var taskIdentity: String {
        "\(request.cacheKey)#\(retryToken)"
    }

    private var accessibilityLabelText: Text {
        Text(accessibilityDescription ?? "")
    }

    private func load() async {
        if let cached = POPOSImageLoader.shared.cachedImage(for: request) {
            image = cached
            loadedCacheKey = request.cacheKey
            didFail = false
            return
        }
        guard !request.isEmpty else {
            didFail = true
            return
        }

        image = nil
        loadedCacheKey = nil
        didFail = false
        do {
            let loaded = try await POPOSImageLoader.shared.image(for: request)
            guard !Task.isCancelled else { return }
            image = loaded
            loadedCacheKey = request.cacheKey
        } catch is CancellationError {
            // The view went away or the request changed; leave the placeholder in place.
        } catch {
            guard !Task.isCancelled else { return }
            didFail = true
            POPOSImageLog.loading.debug(
                """
                Photo unavailable for \(request.storagePath ?? "bundled", privacy: .public): \
                \(error.localizedDescription, privacy: .public)
                """
            )
        }
    }
}

/// Loading state for a photo: a soft sweep across a neutral card, matching the app's
/// existing 12pt rounded photo treatment.
struct POPOSPhotoShimmer: View {
    var isAnimated: Bool = true

    @State private var phase: CGFloat = -1

    var body: some View {
        Rectangle()
            .fill(Color(.systemGray5))
            .overlay {
                if isAnimated {
                    GeometryReader { geometry in
                        LinearGradient(
                            colors: [
                                .clear,
                                Color(.systemGray4).opacity(0.85),
                                .clear
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: geometry.size.width * 0.6)
                        .offset(x: phase * geometry.size.width * 1.6)
                    }
                }
            }
            .clipped()
            .onAppear {
                guard isAnimated else { return }
                withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) {
                    phase = 1
                }
            }
    }
}
