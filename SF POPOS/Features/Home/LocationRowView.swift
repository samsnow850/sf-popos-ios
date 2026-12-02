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
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    /// Observed so cards fill in as soon as cloud image metadata arrives.
    @ObservedObject private var imageMetadata = POPOSImageMetadataService.shared
    @State private var statusDate = Date()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    private static let heroHeight: CGFloat = 185
    private static let cornerRadius: CGFloat = 16

    /// Photo shown on the card. Empty when this POPOS has no photos or an admin hid them.
    private var imageRequest: POPOSImageRequest {
        POPOSImageRequest.card(for: location)
    }

    private var distanceText: String? {
        guard let userLocation = locationManager.location,
              locationManager.authorizationStatus == .authorizedWhenInUse || locationManager.authorizationStatus == .authorizedAlways,
              let distance = calculateDistance(from: userLocation, to: location) else { return nil }
        return formatDistance(distance)
    }

    private var eyebrow: String {
        let area = getAreaForLocation(location).localizedTitle
        let type = (location.localizedType ?? "").trimmingCharacters(in: .whitespaces)
        return [type.isEmpty ? "POPOS" : type, area].joined(separator: " · ").uppercased()
    }

    var body: some View {
        _ = overrideManager.lastUpdated
        let info = PlaceStatusInfo.evaluate(location, at: statusDate)
        let isFavorite = favoritesManager.isFavorite(location)

        return VStack(alignment: .leading, spacing: 0) {
            hero(info: info, isFavorite: isFavorite)

            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(eyebrow)
                        .font(.system(size: 12, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text(location.localizedName)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                PlaceReviewsWebsiteRow(location: location)

                VStack(alignment: .leading, spacing: 6) {
                    metaRow(symbol: "mappin.and.ellipse", text: location.address.components(separatedBy: ",").first ?? location.address)
                    metaRow(symbol: "clock", text: info.hoursLine(for: location, at: statusDate))
                }

                PlaceAmenityChipsView(chips: PlaceAmenities.chips(for: location))
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(colorScheme == .dark ? Color(red: 0x18 / 255, green: 0x19 / 255, blue: 0x1B / 255) : Color.white)
        .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                .strokeBorder(colorScheme == .dark ? Color(red: 0x2B / 255, green: 0x2D / 255, blue: 0x31 / 255) : Color(red: 0xE6 / 255, green: 0xE8 / 255, blue: 0xEC / 255), lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 2)
        .onAppear { statusDate = Date() }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { date in
            statusDate = date
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                statusDate = Date()
            }
        }
    }

    private func hero(info: PlaceStatusInfo, isFavorite: Bool) -> some View {
        ZStack {
            if imageRequest.isEmpty {
                LocationImagePlaceholderView()
            } else {
                POPOSPhotoView(
                    request: imageRequest,
                    accessibilityDescription: "popos.image.accessibility".localized(with: location.localizedName)
                )
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.heroHeight)
        .clipped()
        .overlay(alignment: .top) {
            HStack(alignment: .center, spacing: 8) {
                PlaceStatusPill(info: info)
                Spacer(minLength: 8)
                if let distanceText {
                    PlaceDistancePill(text: distanceText)
                }
            }
            .padding(12)
        }
        .overlay(alignment: .bottomTrailing) {
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    favoritesManager.toggleFavorite(location)
                }
            } label: {
                Image(systemName: isFavorite ? "heart.fill" : "heart")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(isFavorite ? Color(red: 1, green: 0.23, blue: 0.19) : .white)
                    .frame(width: 34, height: 34)
                    .background(Color(red: 17 / 255, green: 24 / 255, blue: 39 / 255).opacity(0.72), in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(7)
            .accessibilityLabel((isFavorite ? "place.remove_saved" : "place.save").localized)
            .accessibilityValue(isFavorite ? "place.saved".localized : "")
        }
    }

    private func metaRow(symbol: String, text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: symbol)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(width: 16)
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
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
