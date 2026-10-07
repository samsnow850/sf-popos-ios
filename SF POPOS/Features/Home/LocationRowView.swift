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
    let location: POPOSLocation
    @ObservedObject var locationManager: LocationManager
    @ObservedObject private var favoritesManager = FavoritesManager.shared
    @ObservedObject private var visitedManager = VisitedManager.shared
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    /// Observed so cards fill in as soon as cloud image metadata arrives.
    @ObservedObject private var imageMetadata = POPOSImageMetadataService.shared
    @State private var showReviewDetails = false
    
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

    var body: some View {
        // Keep the clock outside ViewThatFits so it measures only the badge text.
        TimelineView(.periodic(from: .now, by: 60)) { context in
            card(at: context.date)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func card(at date: Date) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Image
            ZStack {
                if imageRequest.isEmpty {
                    LocationImagePlaceholderView()
                        .frame(height: 200)
                        .cornerRadius(12, corners: [.topLeft, .topRight])
                } else {
                    POPOSPhotoView(
                        request: imageRequest,
                        accessibilityDescription: "popos.image.accessibility".localized(with: location.localizedName)
                    )
                    .frame(height: 200)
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
                                .shadow(color: Color.black.opacity(0.3), radius: 2, x: 0, y: 1)
                        }
                        .buttonStyle(PlainButtonStyle())
                        .padding(12)
                    }
                    Spacer()
                }
            }
            
            // Content below image with lighter background
            VStack(alignment: .leading, spacing: 16) {
                // Name and optional rating
                HStack(alignment: .center, spacing: 12) {
                    Text(location.localizedName)
                        .font(.headline)
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(1)
                    
                    Spacer()
                    
                    // Keep the existing review action beside the name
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
                }

                // Status and distance follow the name, wrapping at larger text sizes.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        statusBadge(at: date)
                        distanceLabel
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: 8) {
                        statusBadge(at: date)
                        distanceLabel
                    }
                }
                .fixedSize(horizontal: false, vertical: true)

                // Address, hours, and amenities are secondary information.
                VStack(alignment: .leading, spacing: 12) {
                    Text(location.address)
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    // Hours - clean and simple
                    let status = POPOSHoursStatus.evaluate(LocationOverrides.effectiveHours(for: location), at: date)
                    Text(isPermanentlyClosed || (status == .unknown && !displayHours.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) ? displayHours : status.localizedSummary(at: date))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    if !highlightedAmenities.isEmpty {
                        HStack(spacing: 8) {
                            ForEach(highlightedAmenities, id: \.self) { amenity in
                                Label(amenity.localizedTitle, systemImage: amenity.systemImageName)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color(.secondarySystemBackground))
                                    .clipShape(Capsule(style: .continuous))
                            }
                        }
                    }
                }
            }
            // List rows should size to their content, including wrapped accessibility text.
            .fixedSize(horizontal: false, vertical: true)
            .padding(16)
            .background(Color(.systemGray6).opacity(0.5)) // Lighter background to distinguish cards
        }
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 2)
        .sheet(isPresented: $showReviewDetails) {
            if let rating = location.rating, let reviewCount = location.reviewCount {
                ReviewDetailsSheet(rating: rating, reviewCount: reviewCount)
            }
        }
    }

    private func statusBadge(at date: Date) -> some View {
        let status = POPOSHoursStatus.evaluate(LocationOverrides.effectiveHours(for: location), at: date)
        let unknown = !isPermanentlyClosed && status.isOpen == nil
        return Text(isPermanentlyClosed ? "status.permanently_closed".localized : (unknown ? "status.hours_unknown".localized : (status.isOpen == true ? "status.open".localized : "status.closed".localized)))
            .font(.subheadline.weight(.semibold))
            .foregroundColor(unknown ? .primary : .white)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(unknown ? Color(.secondarySystemBackground) : (isPermanentlyClosed ? Color.red : (status.isOpen == true ? Color.green : Color.red)))
            .cornerRadius(8)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var distanceLabel: some View {
        if let userLocation = locationManager.location,
           locationManager.authorizationStatus == .authorizedWhenInUse || locationManager.authorizationStatus == .authorizedAlways,
           let distance = calculateDistance(from: userLocation, to: location) {
            Label(formatDistance(distance), systemImage: "mappin.circle.fill")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

}
