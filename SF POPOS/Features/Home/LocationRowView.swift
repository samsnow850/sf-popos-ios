//
//  LocationRowView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI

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
    
    private var isCurrentlyOpen: Bool {
        _ = overrideManager.lastUpdated
        return isLocationOpenNow(location)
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
                // Name and Status in same row
                HStack(alignment: .center, spacing: 12) {
                    Text(location.localizedName)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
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
                        Text(isPermanentlyClosed ? "status.permanently_closed".localized : (isCurrentlyOpen ? "status.open".localized : "status.closed".localized))
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(isPermanentlyClosed ? Color.red : (isCurrentlyOpen ? Color.green : Color.red))
                            .cornerRadius(8)
                    }
                }
                
                // Address, Distance, Hours
                VStack(alignment: .leading, spacing: 12) {
                    // Address
                    Text(location.address)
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
                    Text(displayHours)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)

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
}
