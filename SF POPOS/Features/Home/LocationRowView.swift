//
//  LocationRowView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import POPOSShared

struct LocationRowView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let location: POPOSLocation
    @ObservedObject var locationManager: LocationManager
    @ObservedObject private var favoritesManager = FavoritesManager.shared
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    /// Observed so cards fill in as soon as cloud image metadata arrives.
    @ObservedObject private var imageMetadata = POPOSImageMetadataService.shared
    @State private var showReviewDetails = false
    @State private var statusDate = Date()
    @Environment(\.scenePhase) private var scenePhase

    // Check if this location is permanently closed
    private var isPermanentlyClosed: Bool {
        _ = overrideManager.lastUpdated
        return LocationOverrides.isPermanentlyClosed(location)
    }

    private var displayHours: String {
        _ = overrideManager.lastUpdated
        return localizeHours(LocationOverrides.effectiveHours(for: location))
    }

    /// Photo shown on the card. Empty when this POPOS has no photos or an admin hid them.
    private var imageRequest: POPOSImageRequest {
        POPOSImageRequest.card(for: location)
    }

    private var highlightedAmenities: [AmenityListFilterOption] {
        let priority: [AmenityListFilterOption] = [
            .indoor, .outdoorWifi, .restrooms, .food, .outdoor, .seating
        ]
        return Array(priority.filter {
            matchesAmenityListFilter(location, $0)
        }.prefix(2))
    }

    private var identityLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
    }

    private var amenitiesLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Image
            ZStack {
                if imageRequest.isEmpty {
                    LocationImagePlaceholderView()
                        .frame(height: 180)
                        .cornerRadius(12, corners: [.topLeft, .topRight])
                } else {
                    POPOSPhotoView(
                        request: imageRequest,
                        accessibilityDescription: "popos.image.accessibility".localized(with: location.localizedName)
                    )
                    .frame(height: 180)
                    .clipped()
                    .cornerRadius(12, corners: [.topLeft, .topRight])
                }

                // Heart button overlay in top right
                VStack {
                    HStack {
                        Spacer()
                        Button(action: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                favoritesManager.toggleFavorite(location)
                            }
                        }) {
                            Image(systemName: favoritesManager.isFavorite(location) ? "heart.fill" : "heart")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundColor(favoritesManager.isFavorite(location) ? .red : .white)
                                .frame(width: 44, height: 44)
                                .background(.black.opacity(0.45), in: Circle())
                        }
                        .buttonStyle(PlainButtonStyle())
                        .accessibilityLabel((favoritesManager.isFavorite(location) ? "place.remove_saved" : "place.save").localized)
                        .accessibilityValue(favoritesManager.isFavorite(location) ? "place.saved".localized : "")
                        .padding(10)
                    }
                    Spacer()
                }
            }

            // Content below image with lighter background
            VStack(alignment: .leading, spacing: 10) {
                // Name and Status in same row
                identityLayout {
                    Text(location.localizedName)
                        .font(.headline)
                        .foregroundColor(.primary)

                    if !dynamicTypeSize.isAccessibilitySize { Spacer() }

                    HStack(spacing: 8) {
                        // Rating display - compact, next to title
                        if let rating = location.rating, location.reviewCount != nil {
                            Button(action: {
                                showReviewDetails = true
                            }) {
                                HStack(spacing: 4) {
                                    Text(String(format: "%.1f", rating))
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.primary)

                                    Image(systemName: "star.fill")
                                        .font(.system(size: 12))
                                        .foregroundColor(.yellow)
                                }
                            }
                            .buttonStyle(PlainButtonStyle())
                        }

                        // Open/Closed status button - aligned with name
                        statusBadge(at: statusDate)
                    }
                }

                // Address, Distance, Hours
                VStack(alignment: .leading, spacing: 8) {
                    // Address
                    Text(location.address.components(separatedBy: ",").first ?? location.address)
                        .font(.subheadline)
                        .foregroundColor(.primary)

                    // Distance with map icon - only show if location is available and authorized
                    if let userLocation = locationManager.location,
                       locationManager.authorizationStatus == .authorizedWhenInUse || locationManager.authorizationStatus == .authorizedAlways,
                       let distance = calculateDistance(from: userLocation, to: location) {
                        HStack(spacing: 6) {
                            Image(systemName: "mappin.circle.fill")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text(formatDistance(distance))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }

                    // Hours - clean and simple
                    hoursSummary(at: statusDate)

                    if !highlightedAmenities.isEmpty {
                        amenitiesLayout {
                            ForEach(highlightedAmenities, id: \.self) { amenity in
                                Label(amenity.localizedTitle, systemImage: amenity.systemImageName)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color(.secondarySystemBackground))
                                    .clipShape(Capsule(style: .continuous))
                            }
                        }
                    }
                }
            }
            .padding(16)
            .background(Color(.systemGray6).opacity(0.5)) // Lighter background to distinguish cards
        }
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 2)
        .onAppear { statusDate = Date() }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { date in
            statusDate = date
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                statusDate = Date()
            }
        }
        .sheet(isPresented: $showReviewDetails) {
            if let rating = location.rating, let reviewCount = location.reviewCount {
                ReviewDetailsSheet(rating: rating, reviewCount: reviewCount)
            }
        }
    }

    private func hoursSummary(at date: Date) -> some View {
        let status = POPOSHoursStatus.evaluate(LocationOverrides.effectiveHours(for: location), at: date)
        return Text(isPermanentlyClosed || (status == .unknown && !displayHours.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) ? displayHours : status.localizedSummary(at: date))
            .font(.caption)
            .foregroundColor(.secondary)
            .lineLimit(2)
    }

    private func statusBadge(at date: Date) -> some View {
        let status = POPOSHoursStatus.evaluate(LocationOverrides.effectiveHours(for: location), at: date)
        let unknown = !isPermanentlyClosed && status.isOpen == nil
        return Text(isPermanentlyClosed ? "status.permanently_closed".localized : (unknown ? "status.hours_unknown".localized : (status.isOpen == true ? "status.open".localized : "status.closed".localized)))
            .font(.caption.weight(.semibold))
            .foregroundColor(unknown ? .secondary : (status.isOpen == true && !isPermanentlyClosed ? .green : .secondary))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(status.isOpen == true && !isPermanentlyClosed ? Color.green.opacity(0.12) : Color(.secondarySystemBackground))
            .cornerRadius(8)
            .fixedSize(horizontal: false, vertical: true)
    }

}

/// Small discovery preview; the full card remains available in the catalog below.
struct HomeDiscoveryCard: View {
    let location: POPOSLocation
    let date: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            POPOSPhotoView(request: .card(for: location), accessibilityDescription: "popos.image.accessibility".localized(with: location.localizedName))
                .frame(height: 125)
                .clipped()
            VStack(alignment: .leading, spacing: 6) {
                Text(location.localizedName)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(POPOSHoursStatus.evaluate(LocationOverrides.effectiveHours(for: location), at: date).localizedSummary(at: date))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 30, alignment: .top)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .contentShape(Rectangle())
    }
}
