//
//  PlaceInfoComponents.swift
//  SF POPOS
//
//  3.5: building blocks shared by the redesigned place info cards (Home / Favorites list card and the
//  Map tab's selected-place card): status pill, reviews + website row, amenity chips.
//

import SwiftUI
import POPOSShared

// MARK: - Status

enum PlaceStatusKind {
    case open
    case closed
    case unknown
    case permanentlyClosed
}

struct PlaceStatusInfo {
    let kind: PlaceStatusKind
    let status: POPOSHoursStatus

    @MainActor
    static func evaluate(_ location: POPOSLocation, at date: Date) -> PlaceStatusInfo {
        let status = POPOSHoursStatus.evaluate(LocationOverrides.effectiveHours(for: location), at: date)
        let kind: PlaceStatusKind
        if LocationOverrides.isPermanentlyClosed(location) {
            kind = .permanentlyClosed
        } else if status.isOpen == true {
            kind = .open
        } else if status.isOpen == false {
            kind = .closed
        } else {
            kind = .unknown
        }
        return PlaceStatusInfo(kind: kind, status: status)
    }

    var label: String {
        switch kind {
        case .open: return "filter.open_now_label".localized
        case .closed: return "status.closed".localized
        case .unknown: return "status.hours_unknown".localized
        case .permanentlyClosed: return "status.permanently_closed".localized
        }
    }

    /// Solid pill colors from the 3.5 card design (green open, red closed, gray unknown).
    func background(dark: Bool) -> Color {
        switch kind {
        case .open:
            return dark ? Color(red: 20 / 255, green: 83 / 255, blue: 45 / 255).opacity(0.92)
                        : Color(red: 22 / 255, green: 163 / 255, blue: 74 / 255).opacity(0.94)
        case .closed, .permanentlyClosed:
            return dark ? Color(red: 127 / 255, green: 29 / 255, blue: 29 / 255).opacity(0.92)
                        : Color(red: 220 / 255, green: 38 / 255, blue: 38 / 255).opacity(0.92)
        case .unknown:
            return Color(red: 75 / 255, green: 85 / 255, blue: 99 / 255).opacity(0.9)
        }
    }

    /// The short hours line shown on the card ("Closes at 6 PM", "Opens tomorrow at 8 AM").
    @MainActor
    func hoursLine(for location: POPOSLocation, at date: Date) -> String {
        let raw = localizeHours(LocationOverrides.effectiveHours(for: location))
        if kind == .permanentlyClosed {
            return LocationOverrides.customClosedMessage(for: location.name) ?? "status.permanently_closed".localized
        }
        if kind == .unknown, !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return raw }
        return status.localizedSummary(at: date)
    }
}

struct PlaceStatusPill: View {
    let info: PlaceStatusInfo
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(.white).frame(width: 7, height: 7)
            Text(info.label)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(info.background(dark: colorScheme == .dark), in: Capsule())
        .accessibilityElement(children: .combine)
    }
}

struct PlaceDistancePill: View {
    let text: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "location.fill")
                .font(.system(size: 10, weight: .semibold))
            Text(text)
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color(red: 17 / 255, green: 24 / 255, blue: 39 / 255).opacity(0.78), in: Capsule())
    }
}

// MARK: - Reviews + website

enum PlaceWebsite {
    /// The place's Google Maps listing when one is cached, otherwise a Maps search for the name and address.
    static func url(for location: POPOSLocation, snapshot: PlaceRatingSnapshot?) -> URL? {
        if let raw = snapshot?.googleMapsUri?.trimmingCharacters(in: .whitespacesAndNewlines),
           !raw.isEmpty, let url = URL(string: raw) {
            return url
        }
        var components = URLComponents(string: "https://www.google.com/maps/search/")
        components?.queryItems = [
            URLQueryItem(name: "api", value: "1"),
            URLQueryItem(name: "query", value: "\(location.name) \(location.address)")
        ]
        return components?.url
    }
}

/// "★ 4.5 (46)" (opens the reviews sheet) and a "Website" button (opens the listing in an in-app browser).
struct PlaceReviewsWebsiteRow: View {
    let location: POPOSLocation
    var compact: Bool = false

    @ObservedObject private var ratingsManager = PlaceRatingsManager.shared
    @State private var showReviews = false
    @State private var websiteURL: URL?

    private var snapshot: PlaceRatingSnapshot? {
        ratingsManager.snapshot(for: location.id) ?? ratingsManager.snapshot(forName: location.name)
    }

    private var rating: Double? {
        if let live = snapshot?.rating, live > 0 { return live }
        return location.rating
    }

    private var reviewCount: Int? {
        if let live = snapshot?.reviewCount, live > 0 { return live }
        return location.reviewCount
    }

    var body: some View {
        HStack(spacing: 10) {
            if let rating, let reviewCount, rating > 0, reviewCount > 0 {
                Button {
                    showReviews = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .font(.system(size: compact ? 11 : 12))
                            .foregroundStyle(.yellow)
                        Text(String(format: "%.1f", rating))
                            .font(.system(size: compact ? 13 : 14, weight: .semibold))
                            .foregroundStyle(.primary)
                        Text("(\(reviewCount))")
                            .font(.system(size: compact ? 12 : 13))
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("\(String(format: "%.1f", rating)), \(reviewCount)"))
            }

            if let url = PlaceWebsite.url(for: location, snapshot: snapshot) {
                Button {
                    websiteURL = url
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "safari")
                            .font(.system(size: compact ? 11 : 12, weight: .semibold))
                        Text("about_developer.website.action".localized)
                            .font(.system(size: compact ? 12 : 13, weight: .semibold))
                    }
                    .foregroundStyle(Color.accentColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.accentColor.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 0)
        }
        .sheet(isPresented: $showReviews) {
            if let rating, let reviewCount {
                ReviewDetailsSheet(
                    rating: rating,
                    reviewCount: reviewCount,
                    reviews: snapshot?.reviews ?? [],
                    googleMapsUri: snapshot?.googleMapsUri
                )
            }
        }
        .inAppSafariSheet(url: $websiteURL)
    }
}

// MARK: - Amenity chips

struct PlaceAmenityChip: Identifiable, Hashable {
    let id: String
    let title: String
    let symbol: String?
}

enum PlaceAmenities {
    /// At most `limit` pills so cards stay the same height (3.5 card design).
    @MainActor
    static func chips(for location: POPOSLocation, limit: Int = 3) -> [PlaceAmenityChip] {
        var result: [PlaceAmenityChip] = []
        var seen = Set<String>()

        func add(_ title: String, symbol: String?) {
            let key = title.lowercased()
            guard !title.isEmpty, !seen.contains(key), result.count < limit else { return }
            seen.insert(key)
            result.append(PlaceAmenityChip(id: key, title: title, symbol: symbol))
        }

        // Filter-backed amenities first (consistent icons with the filter sheet).
        let priority: [AmenityListFilterOption] = [.indoor, .outdoor, .outdoorWifi, .restrooms, .food, .seating]
        for option in priority where matchesAmenityListFilter(location, option) {
            add(option.localizedTitle, symbol: option.systemImageName)
        }

        // Then the catalog's own labels (Terrace, Garden, Art, ...).
        let raw = (location.amenities ?? "").components(separatedBy: ",")
        for item in raw {
            let trimmed = item.trimmingCharacters(in: .whitespaces)
            add(localizedAmenityLabel(trimmed), symbol: symbol(forAmenity: trimmed))
        }
        return result
    }

    private static func localizedAmenityLabel(_ amenity: String) -> String {
        guard !amenity.isEmpty else { return amenity }
        let key = "amenity.\(amenity.lowercased().replacingOccurrences(of: " ", with: "_"))"
        let localized = key.localized
        return localized == key ? amenity : localized
    }

    static func symbol(forAmenity amenity: String) -> String? {
        switch amenity.lowercased() {
        case "outdoor", "terrace": return "sun.max.fill"
        case "indoor": return "building.2.fill"
        case "wifi", "wi-fi": return "wifi"
        case "restrooms": return "toilet.fill"
        case "seating": return "chair.fill"
        case "food": return "fork.knife"
        case "accessible": return "figure.roll"
        case "art": return "paintpalette.fill"
        case "plaza": return "square.grid.2x2.fill"
        case "garden": return "camera.macro"
        case "greenhouse", "park": return "leaf.fill"
        case "dog park": return "pawprint.fill"
        case "walkway": return "figure.walk"
        case "atrium": return "diamond.fill"
        case "good for kids": return "face.smiling.fill"
        case "solar charging": return "bolt.batteryblock.fill"
        default: return nil
        }
    }
}

struct PlaceAmenityChipsView: View {
    let chips: [PlaceAmenityChip]

    var body: some View {
        if !chips.isEmpty {
            HStack(spacing: 6) {
                ForEach(chips) { chip in
                    HStack(spacing: 5) {
                        if let symbol = chip.symbol {
                            Image(systemName: symbol).font(.system(size: 11))
                        }
                        Text(chip.title)
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color(.secondarySystemFill), in: Capsule())
                }
                Spacer(minLength: 0)
            }
        }
    }
}
