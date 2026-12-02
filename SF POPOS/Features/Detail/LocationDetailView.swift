//
//  LocationDetailView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import FirebaseAnalytics
import SwiftUI
import UIKit
import POPOSShared

/// Localized display title for a single amenity token on the location detail screen.
func localizedDetailAmenityTitle(_ amenity: String) -> String {
    let key = "amenity.\(amenity.lowercased().replacingOccurrences(of: " ", with: "_"))"
    let bundle = LanguageManager.shared.bundle
    let localized = NSLocalizedString(key, bundle: bundle, comment: "")
    return localized == key ? amenity : localized
}

/// Small uppercase, tracked section label ("ABOUT THIS SPACE") used between detail sections.
private struct DetailSectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .tracking(0.6)
            .textCase(.uppercase)
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Compact gray tag for an amenity.
private struct DetailAmenityChip: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.footnote.weight(.medium))
            .foregroundStyle(.primary.opacity(0.85))
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

/// Left-aligned layout that wraps subviews onto new rows when they run out of width.
private struct DetailWrappingLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(proposal: proposal, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(proposal: ProposedViewSize(width: bounds.width, height: nil), subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                var size = subviews[index].sizeThatFits(.unspecified)
                size.width = min(size.width, bounds.width)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(proposal: ProposedViewSize, subviews: Subviews) -> [Row] {
        let maxWidth = proposal.width ?? .infinity
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let proposedWidth = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if !current.indices.isEmpty && proposedWidth > maxWidth {
                rows.append(current)
                current = Row()
            }
            current.width = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }
}

/// Tracks the bottom of the in-content title in the scroll viewport so the inline nav-bar
/// title can fade in exactly when it scrolls past — matches the standard iOS Settings /
/// Photos detail-screen behavior.
private struct LocationDetailTitleOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = .greatestFiniteMagnitude
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

/// Walks `presentedViewController` / nav visible / tab selected so `UIActivityViewController`
/// presents from the same VC tree as SwiftUI (e.g. `fullScreenCover`), not only `rootViewController`.
private func poposTopViewControllerForModalPresentation() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
    guard let windowScene = scene,
          let root = (windowScene.windows.first { $0.isKeyWindow } ?? windowScene.windows.first)?.rootViewController
    else { return nil }
    return poposCanonicalTopViewController(from: root)
}

private func poposCanonicalTopViewController(from vc: UIViewController) -> UIViewController {
    if let presented = vc.presentedViewController {
        return poposCanonicalTopViewController(from: presented)
    }
    if let nav = vc as? UINavigationController, let visible = nav.visibleViewController {
        return poposCanonicalTopViewController(from: visible)
    }
    if let tab = vc as? UITabBarController, let selected = tab.selectedViewController {
        return poposCanonicalTopViewController(from: selected)
    }
    return vc
}

// Location Detail View
struct LocationDetailView: View {
    @State private var currentLocation: POPOSLocation
    @State private var currentImageIndex = 0
    @State private var showPhotoViewer = false
    /// One entry per carousel slide. Rebuilt when cloud metadata or admin overrides change.
    @State private var imageRequests: [POPOSImageRequest] = []
    @State private var showHours = false
    @State private var showReviewDetails = false
    @State private var showsNavBarTitle = false
    @State private var detailTab: DetailTab = .overview
    @State private var websiteURL: URL?
    @State private var showStandardInfo = false
    @StateObject private var locationManager = LocationManager()
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var favoritesManager = FavoritesManager.shared
    @ObservedObject private var visitedManager = VisitedManager.shared
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    @ObservedObject private var authManager = AuthManager.shared
    @ObservedObject private var imageMetadata = POPOSImageMetadataService.shared
    @ObservedObject private var placeRatingsManager = PlaceRatingsManager.shared
    @State private var showReportSheet = false
    @State private var showReportSuccessAlert = false
    @State private var showContributeSheet = false
    @State private var showContributeSuccessAlert = false
    @State private var showContributeAuthSheet = false
    @State private var showMapChoiceAlert = false
    @Environment(\.dismiss) var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    // Check if device is iPad or wide foldable (such as unfolded iPhone Duo)
    private var isIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    private var usesWideLayout: Bool {
        horizontalSizeClass == .regular || isIPad
    }
    
    // Image height - larger on iPad for better visibility
    private var imageHeight: CGFloat {
        isIPad ? 500 : 300
    }
    
    // Computed property for easier access
    private var location: POPOSLocation {
        currentLocation
    }

    private var livePlaceRating: PlaceRatingSnapshot? {
        placeRatingsManager.snapshot(for: location.id)
            ?? placeRatingsManager.snapshot(forName: location.name)
    }

    private var displayRating: Double? {
        if let live = livePlaceRating?.rating, live > 0 {
            return live
        }
        return location.rating
    }

    private var displayReviewCount: Int? {
        if let live = livePlaceRating?.reviewCount, live > 0 {
            return live
        }
        return location.reviewCount
    }
    
    private var effectiveHours: String {
        _ = overrideManager.lastUpdated
        return LocationOverrides.effectiveHours(for: location)
    }
    
    private var showsLocationImages: Bool {
        _ = overrideManager.lastUpdated
        return POPOSImageCatalogStore.showsImages(for: location)
    }
    
    // Check if this location is permanently closed
    private var isPermanentlyClosed: Bool {
        _ = overrideManager.lastUpdated
        return LocationOverrides.isPermanentlyClosed(location)
    }
    
    // Get the banner message for permanently closed locations
    private var permanentlyClosedMessage: String {
        if let custom = LocationOverrides.customClosedMessage(for: location.name) {
            return custom
        }
        if location.name == "543 Howard" {
            return "detail.closed.543_howard".localized
        }
        return "status.permanently_closed".localized
    }
    
    init(location: POPOSLocation) {
        let bundled = LocationDataManager.shared.allLocations.first(where: { $0.name == location.name }) ?? location
        let resolved = LocationOverrides.resolved(bundled)
        self._currentLocation = State(initialValue: resolved)
        self._imageRequests = State(initialValue: POPOSImageRequest.detailCarousel(for: resolved))
    }
    
    private var weekHours: [PlaceHoursDay] {
        PlaceHoursDay.week(hours: effectiveHours, permanentlyClosed: isPermanentlyClosed)
    }

    private var statusColor: Color {
        switch currentStatus.isOpen {
        case true?: palette.open
        case false?: palette.closed
        case nil: palette.secondary
        }
    }

    private var showsFoodServiceChip: Bool {
        guard let foodService = location.foodService else { return false }
        return !foodService.isEmpty && foodService.lowercased() != "no"
    }

    private var showsRestroomsChip: Bool {
        guard let restrooms = location.restrooms else { return false }
        return !restrooms.isEmpty && restrooms.lowercased() != "no"
    }

    /// "Food" and "Restrooms" amenity tags repeat the Food Service / Restrooms chips, so drop them when those show.
    private func isCoveredByServiceChip(_ amenity: String) -> Bool {
        switch amenity.lowercased() {
        case "food": return showsFoodServiceChip
        case "restrooms": return showsRestroomsChip
        default: return false
        }
    }

    // MARK: - 3.5 detail design (matches the Expo app)

    private enum DetailTab: CaseIterable, Hashable {
        case overview, reviews, photos

        var title: String {
            switch self {
            case .overview: return "detail.v35.tab.overview".localized
            case .reviews: return "detail.v35.tab.reviews".localized
            case .photos: return "detail.v35.tab.photos".localized
            }
        }
    }

    private struct Palette {
        let isDark: Bool
        var bg: Color { isDark ? Color(red: 0x11 / 255, green: 0x12 / 255, blue: 0x14 / 255) : Color(red: 0xF4 / 255, green: 0xF5 / 255, blue: 0xF7 / 255) }
        var surface: Color { isDark ? Color(red: 0x1D / 255, green: 0x1F / 255, blue: 0x23 / 255) : .white }
        var surfaceElevated: Color { isDark ? Color(red: 0x27 / 255, green: 0x2A / 255, blue: 0x30 / 255) : Color(red: 0xEA / 255, green: 0xEC / 255, blue: 0xEF / 255) }
        var border: Color { isDark ? Color(red: 0x2B / 255, green: 0x2E / 255, blue: 0x35 / 255) : Color(red: 0xE5 / 255, green: 0xE7 / 255, blue: 0xEB / 255) }
        var text: Color { isDark ? Color(red: 0xF9 / 255, green: 0xFA / 255, blue: 0xFB / 255) : Color(red: 0x11 / 255, green: 0x18 / 255, blue: 0x27 / 255) }
        var secondary: Color { isDark ? Color(red: 0x9C / 255, green: 0xA3 / 255, blue: 0xAF / 255) : Color(red: 0x6B / 255, green: 0x72 / 255, blue: 0x80 / 255) }
        var pill: Color { isDark ? Color.white.opacity(0.14) : Color(red: 17 / 255, green: 24 / 255, blue: 39 / 255).opacity(0.08) }
        var open: Color { isDark ? Color(red: 0x4A / 255, green: 0xDE / 255, blue: 0x80 / 255) : Color(red: 0x16 / 255, green: 0xA3 / 255, blue: 0x4A / 255) }
        var closed: Color { isDark ? Color(red: 0xF8 / 255, green: 0x71 / 255, blue: 0x71 / 255) : Color(red: 0xDC / 255, green: 0x26 / 255, blue: 0x26 / 255) }
        var ticketBg: Color { isDark ? Color(red: 0x2B / 255, green: 0x35 / 255, blue: 0x48 / 255) : Color(red: 0xDB / 255, green: 0xEA / 255, blue: 0xFE / 255) }
        var ticketFg: Color { isDark ? Color(red: 0x93 / 255, green: 0xC5 / 255, blue: 0xFD / 255) : Color(red: 0x1D / 255, green: 0x4E / 255, blue: 0xD8 / 255) }
        var blue: Color { Color(red: 0x1A / 255, green: 0x73 / 255, blue: 0xE8 / 255) }
    }

    private var palette: Palette { Palette(isDark: colorScheme == .dark) }

    private var heroHeight: CGFloat { usesWideLayout ? 460 : 310 }
    private var neighborhoodTitle: String { getAreaForLocation(location).localizedTitle }
    private var spaceTypeTitle: String {
        let type = (location.localizedType ?? "").trimmingCharacters(in: .whitespaces)
        return type.isEmpty ? "POPOS" : type
    }

    private var distanceText: String? {
        guard locationManager.authorizationStatus == .authorizedWhenInUse || locationManager.authorizationStatus == .authorizedAlways,
              let user = locationManager.location,
              let meters = calculateDistance(from: user, to: location) else { return nil }
        return formatDistance(meters)
    }

    private var currentStatus: (isOpen: Bool?, text: String, label: String) {
        let status = POPOSHoursStatus.evaluate(effectiveHours, at: Date())
        if isPermanentlyClosed {
            return (false, permanentlyClosedMessage, "status.permanently_closed".localized)
        }
        let label = status.isOpen == nil ? "status.hours_unknown".localized : (status.isOpen == true ? "status.open".localized : "status.closed".localized)
        return (status.isOpen, status.localizedSummary(at: Date()), label)
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12, content: content)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
    }

    private func cardTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 17, weight: .bold))
            .foregroundStyle(palette.text)
            .accessibilityAddTraits(.isHeader)
    }

    private func detailTag(_ text: String, symbol: String, tint: Color? = nil) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint ?? palette.text)
            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.text)
                .lineLimit(1)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(palette.pill, in: Capsule())
    }

    // MARK: Hero

    @ViewBuilder
    private func detailHero(topInset: CGFloat) -> some View {
        let height = heroHeight + topInset
        ZStack(alignment: .bottom) {
            if imageRequests.isEmpty {
                ZStack {
                    LocationImagePlaceholderView(iconSize: 52)
                        .padding(.top, topInset)
                    LinearGradient(
                        colors: [palette.surfaceElevated.opacity(0), palette.bg],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 150)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .allowsHitTesting(false)
                }
                .frame(height: height)
            } else {
                TabView(selection: $currentImageIndex) {
                    ForEach(Array(imageRequests.enumerated()), id: \.offset) { index, request in
                        POPOSPhotoView(
                            request: request,
                            placeholderIconSize: 56,
                            accessibilityDescription: "popos.image.accessibility.numbered".localized(
                                with: location.localizedName, index + 1, imageRequests.count
                            )
                        )
                        .frame(height: height)
                        .clipped()
                        .contentShape(Rectangle())
                        .onTapGesture {
                            currentImageIndex = index
                            showPhotoViewer = true
                        }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction {
                            currentImageIndex = index
                            showPhotoViewer = true
                        }
                        .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: height)
                .id(imageRequests.count)

                // Soft scrim so the toolbar buttons stay readable over any photo.
                LinearGradient(colors: [.black.opacity(0.42), .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 110 + topInset)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .allowsHitTesting(false)

                // Photo melts into the page.
                LinearGradient(
                    stops: [
                        .init(color: palette.bg.opacity(0), location: 0),
                        .init(color: palette.bg.opacity(0.72), location: 0.58),
                        .init(color: palette.bg, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 150)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .allowsHitTesting(false)
            }

            // Distance pill + page dots.
            HStack {
                if let distanceText {
                    HStack(spacing: 6) {
                        Image(systemName: "location.fill").font(.system(size: 11, weight: .semibold))
                        Text(distanceText).font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color(red: 24 / 255, green: 26 / 255, blue: 30 / 255).opacity(0.72), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.2), lineWidth: 0.5))
                }
                Spacer()
                if imageRequests.count > 1 {
                    HStack(spacing: 5) {
                        ForEach(0..<imageRequests.count, id: \.self) { index in
                            Capsule()
                                .fill(index == currentImageIndex ? Color.white : Color.white.opacity(0.45))
                                .frame(width: index == currentImageIndex ? 16 : 6, height: 6)
                        }
                    }
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: currentImageIndex)
                    .accessibilityElement()
                    .accessibilityLabel(Text("popos.image.page_indicator".localized(with: currentImageIndex + 1, imageRequests.count)))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .frame(height: height)
        .clipped()
    }

    // MARK: Header, summary cards, action circles

    private var detailHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(location.localizedName)
                .font(.system(size: 30, weight: .heavy))
                .foregroundStyle(palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .background(
                    GeometryReader { titleGeo in
                        Color.clear.preference(
                            key: LocationDetailTitleOffsetKey.self,
                            value: titleGeo.frame(in: .named("locationDetailViewport")).maxY
                        )
                    }
                )

            DetailWrappingLayout(spacing: 8) {
                detailTag(spaceTypeTitle, symbol: "leaf")
                if hasAccessibility(location) {
                    detailTag("detail.access_reported".localized, symbol: "figure.roll", tint: colorScheme == .dark ? Color(red: 0.38, green: 0.65, blue: 0.98) : Color(red: 0.15, green: 0.39, blue: 0.92))
                }
                detailTag(neighborhoodTitle, symbol: "square.3.layers.3d")
            }

            VerificationLabel(location: location)
        }
    }

    private var summaryCards: some View {
        let status = currentStatus
        return glassGroup {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { summaryButtons(status: status) }
                VStack(spacing: 12) { summaryButtons(status: status) }
            }
        }
    }

    @ViewBuilder
    private func summaryButtons(status: (isOpen: Bool?, text: String, label: String)) -> some View {
        Button {
            showReviewDetails = true
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                if let rating = displayRating, let count = displayReviewCount, rating > 0, count > 0 {
                    HStack(spacing: 6) {
                        Text(String(format: "%.1f", rating))
                            .font(.system(size: 22, weight: .heavy))
                            .foregroundStyle(palette.text)
                        PlaceReviewStars(rating: rating, size: 12).accessibilityHidden(true)
                    }
                    Text("detail.v35.reviews_count".localized(with: count))
                        .font(.system(size: 13))
                        .foregroundStyle(palette.secondary)
                } else {
                    Text("detail.v35.new".localized)
                        .font(.system(size: 22, weight: .heavy))
                        .foregroundStyle(palette.text)
                    Text("detail.v35.no_ratings".localized)
                        .font(.system(size: 13))
                        .foregroundStyle(palette.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .modifier(DetailButtonGlass(shape: RoundedRectangle(cornerRadius: 18), fallback: palette.surface, border: palette.border))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("place-reviews-summary")

        Button {
            showHours = true
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(status.label)
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundStyle(statusColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(status.text)
                    .font(.system(size: 13))
                    .foregroundStyle(palette.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .modifier(DetailButtonGlass(shape: RoundedRectangle(cornerRadius: 18), fallback: palette.surface, border: palette.border))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("place-hours-summary")
    }

    private func actionCircle(symbol: String, title: String, tint: Color? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(tint ?? palette.text)
                    .frame(width: 56, height: 56)
                    .modifier(DetailButtonGlass(shape: Circle(), fallback: palette.surface, border: palette.border, tint: tint))
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func glassGroup<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 12, content: content)
        } else {
            content()
        }
    }

    private var actionCircles: some View {
        let favorite = favoritesManager.isFavorite(location)
        let visited = visitedManager.isVisited(location)
        return glassGroup {
            HStack(alignment: .top, spacing: 12) {
                actionCircle(
                    symbol: favorite ? "heart.fill" : "heart",
                    title: favorite ? "detail.v35.favorited".localized : "action.favorite".localized,
                    tint: favorite ? Color(red: 1, green: 0.23, blue: 0.19) : nil
                ) { withAnimation { favoritesManager.toggleFavorite(location) } }

                actionCircle(
                    symbol: visited ? "checkmark.circle.fill" : "checkmark.circle",
                    title: visited ? "action.visited".localized : "action.mark_visited".localized,
                    tint: visited ? Color(red: 0.09, green: 0.64, blue: 0.29) : nil
                ) { withAnimation { visitedManager.toggleVisited(location) } }

                actionCircle(symbol: "globe", title: "about_developer.website.action".localized) {
                    websiteURL = PlaceWebsite.url(for: location, snapshot: livePlaceRating)
                }
        }
        }
    }

    // MARK: Tab panels

    @ViewBuilder
    private var overviewPanel: some View {
        let imageCount = imageRequests.count

        // Public entry
        card {
            HStack {
                cardTitle("detail.v35.public_entry".localized)
                Spacer()
                Button {
                    showStandardInfo = true
                } label: {
                    HStack(spacing: 4) {
                        Text("detail.v35.standard".localized).font(.system(size: 12))
                        Image(systemName: "info.circle").font(.system(size: 12))
                    }
                    .foregroundStyle(palette.secondary)
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 12) {
                Image(systemName: "ticket")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.ticketFg)
                    .frame(width: 40, height: 40)
                    .background(palette.ticketBg, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(location.localizedName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.text)
                        .lineLimit(2)
                    Text("detail.v35.public_access".localized)
                        .font(.system(size: 13))
                        .foregroundStyle(palette.secondary)
                }
                Spacer(minLength: 8)
                Text("detail.v35.free".localized)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(palette.open)
            }
            if imageCount > 0 {
                HStack(spacing: 10) {
                    ForEach(Array(imageRequests.prefix(2).enumerated()), id: \.offset) { index, request in
                        Button {
                            detailTab = .photos
                        } label: {
                            POPOSPhotoView(request: request, placeholderIconSize: 28, showsPlaceholderSubtitle: false)
                                .frame(height: 96)
                                .frame(maxWidth: .infinity)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("popos.image.accessibility.numbered".localized(with: location.localizedName, index + 1, imageCount)))
                    }
                }
            }
        }

        // About + address
        let descriptionToShow = !location.localizedDescription.isEmpty ? location.localizedDescription : (location.fullDescription ?? location.description)
        card {
            cardTitle("detail.about_space".localized)
            if !descriptionToShow.isEmpty {
                Text(descriptionToShow)
                    .font(.system(size: 15))
                    .foregroundStyle(palette.secondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Rectangle().fill(palette.border).frame(height: 1)
            metaRow("mappin.and.ellipse", location.address)
            metaRow("clock", localizeHours(effectiveHours).replacingOccurrences(of: "\n", with: " · "))
        }

        // How to get there
        if let notes = locationEntranceNotes(location) {
            card {
                HStack(spacing: 8) {
                    Image(systemName: "figure.walk").foregroundStyle(palette.open)
                    cardTitle("detail.v35.how_to_get_there".localized)
                }
                Text(notes)
                    .font(.system(size: 15))
                    .foregroundStyle(palette.secondary)
                    .lineSpacing(4)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }

        // Amenities
        if hasAnyAmenity {
            card {
                cardTitle("detail.amenities".localized)
                DetailWrappingLayout(spacing: 8) {
                    if let type = location.localizedType, !type.isEmpty {
                        amenityPill(type, symbol: "leaf")
                    }
                    if let amenities = location.amenities, !amenities.isEmpty {
                        ForEach(amenities.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !isCoveredByServiceChip($0) }, id: \.self) { amenity in
                            amenityPill(localizedDetailAmenityTitle(amenity), symbol: PlaceAmenities.symbol(forAmenity: amenity) ?? "sparkle")
                        }
                    }
                    if showsFoodServiceChip { amenityPill("detail.food_service".localized, symbol: "fork.knife") }
                    if showsRestroomsChip { amenityPill("detail.restrooms".localized, symbol: "toilet") }
                    if hasAccessibility(location) { amenityPill("detail.access_reported".localized, symbol: "figure.roll") }
                }
            }
        }

        if location.amenities?.split(separator: ",").contains(where: {
            $0.trimmingCharacters(in: .whitespaces).caseInsensitiveCompare("seating") == .orderedSame
        }) == true || LocationOverrides.override(for: location.name)?.discoveryTags.contains(.seating) == true {
            card {
                cardTitle("Seating & Capacity")
                Text("Public seating available")
                    .font(.subheadline)
                    .foregroundStyle(palette.secondary)
            }
        }

        // Access notes
        if let accessNotes = location.accessibility?.trimmingCharacters(in: .whitespacesAndNewlines), !accessNotes.isEmpty {
            card {
                cardTitle("detail.access_notes".localized)
                Text(accessNotes)
                    .font(.system(size: 15))
                    .foregroundStyle(palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                if !hasAccessibility(location) {
                    Text("detail.access_unverified".localized)
                        .font(.system(size: 13))
                        .foregroundStyle(palette.secondary)
                }
            }
        }

        // Opening hours (weekly)
        card {
            Button {
                showHours = true
            } label: {
                HStack {
                    cardTitle("detail.v35.opening_hours".localized)
                    Spacer()
                    Text(currentStatus.label)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(statusColor)
                    Image(systemName: "chevron.up")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            VStack(spacing: 0) {
                ForEach(weekHours) { day in
                    PlaceHoursRow(day: day, todayColor: statusColor)
                        .font(.subheadline)
                        .padding(.vertical, 8)
                }
            }
        }

        // Location map
        if let latitude = location.latitude, let longitude = location.longitude {
            card {
                cardTitle("detail.location".localized)
                LocationDetailMapView(
                    locationID: location.id,
                    latitude: latitude,
                    longitude: longitude,
                    name: location.localizedName,
                    isOpen: currentStatus.isOpen == true
                )
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }

    private var hasAnyAmenity: Bool {
        (location.type?.isEmpty == false) || (location.amenities?.isEmpty == false) || showsFoodServiceChip || showsRestroomsChip || hasAccessibility(location)
    }

    private func metaRow(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 15))
                .foregroundStyle(palette.secondary)
                .frame(width: 20)
            Text(text)
                .font(.system(size: 15))
                .foregroundStyle(palette.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func amenityPill(_ title: String, symbol: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 13))
            Text(title).font(.system(size: 14, weight: .medium)).lineLimit(1)
        }
        .foregroundStyle(palette.text)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(palette.surfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    @ViewBuilder
    private var reviewsPanel: some View {
        card {
            if let rating = displayRating, let count = displayReviewCount, rating > 0, count > 0 {
                HStack {
                    HStack(spacing: 8) {
                        Text(String(format: "%.1f", rating))
                            .font(.system(size: 22, weight: .heavy))
                            .foregroundStyle(palette.text)
                        PlaceReviewStars(rating: rating, size: 15).accessibilityHidden(true)
                    }
                    Spacer()
                    Text("detail.v35.reviews_count".localized(with: count))
                        .font(.system(size: 13))
                        .foregroundStyle(palette.secondary)
                }
            } else {
                Text("detail.v35.no_reviews".localized)
                    .font(.system(size: 15))
                    .foregroundStyle(palette.secondary)
            }
        }
        ForEach(livePlaceRating?.reviews ?? []) { review in
            ReviewSnippetCard(review: review)
        }
        Button {
            showReviewDetails = true
        } label: {
            Label("detail.rating_reviews".localized, systemImage: "text.bubble")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.text)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .modifier(DetailButtonGlass(shape: Capsule(), fallback: palette.surface, border: palette.border))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var photosPanel: some View {
        if imageRequests.isEmpty {
            LocationImagePlaceholderView(iconSize: 40)
                .frame(height: 190)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        } else {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Array(imageRequests.enumerated()), id: \.offset) { index, request in
                    Button {
                        currentImageIndex = index
                        showPhotoViewer = true
                    } label: {
                        POPOSPhotoView(request: request, placeholderIconSize: 32, showsPlaceholderSubtitle: false)
                            .frame(height: 130)
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("popos.image.accessibility.numbered".localized(with: location.localizedName, index + 1, imageRequests.count)))
                }
            }
        }
    }

    // MARK: Assembled screen

    private var detailContent: some View {
        GeometryReader { proxy in
            let topInset = proxy.safeAreaInsets.top
            ZStack(alignment: .bottom) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        detailHero(topInset: topInset)

                        VStack(alignment: .leading, spacing: 14) {
                            if isPermanentlyClosed {
                                HStack(spacing: 10) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                    Text(permanentlyClosedMessage).fontWeight(.medium)
                                    Spacer(minLength: 0)
                                }
                                .font(.subheadline)
                                .foregroundStyle(.white)
                                .padding(14)
                                .background(Color.red, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }

                            detailHeader

                            if LocationOverrides.override(for: location.name)?.photosUnderReview == true {
                                Label {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("photos.review.title".localized).font(.subheadline.weight(.semibold))
                                        Text("photos.review.notice".localized).font(.subheadline)
                                    }
                                } icon: {
                                    Image(systemName: "exclamationmark.triangle")
                                }
                                .foregroundStyle(palette.text)
                                .padding(16)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .accessibilityElement(children: .combine)
                            }

                            summaryCards
                            actionCircles

                            Picker("", selection: $detailTab) {
                                ForEach(DetailTab.allCases, id: \.self) { Text($0.title).tag($0) }
                            }
                            .pickerStyle(.segmented)

                            switch detailTab {
                            case .overview: overviewPanel
                            case .reviews: reviewsPanel
                            case .photos: photosPanel
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, -12)
                        .padding(.bottom, 120)
                        .frame(maxWidth: usesWideLayout ? 720 : .infinity)
                        .frame(maxWidth: .infinity)
                    }
                }
                .modifier(HideTopScrollEdgeEffect(hidden: !showsNavBarTitle))
                .modifier(DetailScrollOffsetTracker(titleRevealOffset: heroHeight + 28, isRevealed: $showsNavBarTitle))
                .ignoresSafeArea(edges: .top)
                .background(palette.bg.ignoresSafeArea())

                // Sticky directions button.
                LinearGradient(
                    stops: [
                        .init(color: palette.bg.opacity(0), location: 0),
                        .init(color: palette.bg.opacity(0.78), location: 0.4),
                        .init(color: palette.bg, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 120)
                .allowsHitTesting(false)
                .ignoresSafeArea(edges: .bottom)

                directionsButton
                    .frame(maxWidth: usesWideLayout ? 720 : .infinity)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
            }
        }
    }

    @ViewBuilder
    private var directionsButton: some View {
        let label = Label("button.directions".localized, systemImage: "arrow.triangle.turn.up.right.diamond.fill")
            .font(.headline)
            .frame(maxWidth: .infinity)
        if #available(iOS 26.0, *) {
            Button(action: presentDirections) { label.padding(.vertical, 8) }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
                .tint(palette.blue)
        } else {
            Button(action: presentDirections) {
                label
                    .foregroundStyle(.white)
                    .frame(minHeight: 54)
                    .background(palette.blue, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    var body: some View {
        detailContent
        .coordinateSpace(name: "locationDetailViewport")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(showsNavBarTitle ? .automatic : .hidden, for: .navigationBar)
        .toolbarColorScheme(!showsNavBarTitle && !imageRequests.isEmpty ? .dark : nil, for: .navigationBar)
        .hideTabBarWhenVisible()
        .toolbar(.hidden, for: .tabBar)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(location.localizedName)
                        .font(.headline)
                        .lineLimit(1)
                        .opacity(showsNavBarTitle ? 1 : 0)
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: showsNavBarTitle)
                        .accessibilityHidden(!showsNavBarTitle)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if imageRequests.isEmpty || authManager.isAdmin {
                        Menu {
                            if authManager.isAdmin {
                                NavigationLink {
                                    AdminPlaceEditorView(locationName: location.name)
                                } label: {
                                    Label("photos.review.manage".localized, systemImage: "pencil")
                                }
                            }
                            Button {
                                showContributeSheet = true
                            } label: {
                                Label("button.add_photos".localized, systemImage: "photo.badge.plus")
                            }

                            Button {
                                showReportSheet = true
                            } label: {
                                Label("report.title".localized, systemImage: "flag")
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .foregroundStyle(.primary)
                                .foregroundColor(.primary)
                        }
                        .tint(.primary)
                        .accessibilityLabel("button.more_options".localized)
                    } else {
                        Button(action: { showReportSheet = true }) {
                            Image(systemName: "flag")
                                .foregroundStyle(.primary)
                                .foregroundColor(.primary)
                        }
                        .tint(.primary)
                        .accessibilityLabel("report.button.accessibility".localized)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { shareLocation() }) {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundStyle(.primary)
                            .foregroundColor(.primary)
                    }
                    .tint(.primary)
                    .accessibilityLabel("Share")
                }
            }
            .onPreferenceChange(LocationDetailTitleOffsetKey.self) { titleMaxY in
                // The viewport starts below the navigation bar, including in modal presentations.
                // Reveal the compact name once the full title has scrolled behind the header.
                // iOS 18+ uses the scroll-offset tracker; this covers iOS 17.
                if #unavailable(iOS 18.0) { showsNavBarTitle = titleMaxY <= 0 }
            }
        .fullScreenCover(isPresented: $showPhotoViewer) {
            ContributionPhotoLightboxView(
                requests: imageRequests,
                locationName: location.localizedName,
                initialIndex: currentImageIndex,
                onDismiss: { showPhotoViewer = false }
            )
        }
        .inAppSafariSheet(url: $websiteURL)
        .alert("detail.v35.standard".localized, isPresented: $showStandardInfo) {
            Button("button.ok".localized, role: .cancel) { }
        } message: {
            Text("detail.v35.standard.message".localized)
        }
        .sheet(isPresented: $showHours) {
            PlaceHoursSheet(placeName: location.localizedName, days: weekHours, todayColor: statusColor)
        }
        .sheet(isPresented: $showReviewDetails) {
            ReviewDetailsSheet(
                rating: displayRating ?? 0,
                reviewCount: displayReviewCount ?? 0,
                placeName: location.localizedName,
                reviews: livePlaceRating?.reviews ?? [],
                googleMapsUri: livePlaceRating?.googleMapsUri
            )
        }
        .sheet(isPresented: $showReportSheet) {
            LocationReportSheet(
                location: location,
                onDismiss: { showReportSheet = false },
                onSubmitted: {
                    showReportSheet = false
                    showReportSuccessAlert = true
                }
            )
        }
        .sheet(isPresented: $showContributeSheet) {
            LocationContributeSheet(
                location: location,
                onDismiss: { showContributeSheet = false },
                onSubmitted: {
                    showContributeSheet = false
                    showContributeSuccessAlert = true
                },
                onRequestSignIn: {
                    showContributeSheet = false
                    showContributeAuthSheet = true
                }
            )
        }
        .fullScreenCover(isPresented: $showContributeAuthSheet, onDismiss: {
            if AuthManager.shared.user != nil {
                showContributeSheet = true
            }
        }) {
            AuthFlowSheet(entry: .signIn)
        }
        .neutralAlerts { host in
            host
                .alert("report.success.title".localized, isPresented: $showReportSuccessAlert) {
                    Button("button.ok".localized, role: .cancel) { }
                } message: {
                    Text("report.success.message".localized)
                }
                .alert("contribute.success.title".localized, isPresented: $showContributeSuccessAlert) {
                    Button("button.ok".localized, role: .cancel) { }
                } message: {
                    Text("contribute.success.message".localized)
                }
                .alert("map.choose.title".localized, isPresented: $showMapChoiceAlert) {
                    Button("settings.map.apple".localized) {
                        POPOSDirectionsHelper.openAppleMaps(for: location)
                    }
                    Button("settings.map.google".localized) {
                        POPOSDirectionsHelper.openGoogleMaps(for: location)
                    }
                    Button("button.cancel".localized, role: .cancel) { }
                } message: {
                    Text("map.choose.message".localized)
                }
        }
        .analyticsScreen(name: "place_detail", class: "LocationDetailView")
        .onAppear {
            refreshImageRequests()
            if locationManager.authorizationStatus == .authorizedWhenInUse || locationManager.authorizationStatus == .authorizedAlways {
                locationManager.requestLocation()
            }
        }
        .onChange(of: imageMetadata.catalog.fetchedAt) { _, _ in
            refreshImageRequests()
        }
        .onChange(of: overrideManager.lastUpdated) { _, _ in
            if let bundled = LocationDataManager.shared.allLocations.first(where: { $0.name == currentLocation.name }) {
                currentLocation = LocationOverrides.resolved(bundled)
            }
            refreshImageRequests()
        }
    }

    /// Rebuilds the carousel slide list. Each slide loads its own photo lazily, so this only
    /// decides *which* photos exist, never fetches them.
    private func refreshImageRequests() {
        let requests = POPOSImageRequest.detailCarousel(for: location)
        guard requests != imageRequests else { return }
        imageRequests = requests
        currentImageIndex = 0
    }
    
    private func presentDirections() {
        if case .showMapChoiceAlert = POPOSDirectionsHelper.handleDirections(for: location) {
            showMapChoiceAlert = true
        }
    }
    
    private func shareLocation() {
        // Create a clean, formatted share text
        var shareText = "\(location.localizedName)\n\n"
        
        // Address
        shareText += "📍 \(location.address)\n\n"
        
        // Hours (localized)
        if !effectiveHours.isEmpty {
            shareText += "🕐 \(localizeHours(effectiveHours))\n\n"
        }
        
        // Description (if available) - prioritize localized version
        let description = !location.localizedDescription.isEmpty ? location.localizedDescription : (location.fullDescription ?? location.description)
        if !description.isEmpty {
            shareText += "\(description)\n\n"
        }
        
        // Add clickable map link
        var mapLink = ""
        if let lat = location.latitude, let lon = location.longitude {
            // Apple Maps link with coordinates
            let encodedName = location.localizedName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            mapLink = "https://maps.apple.com/?ll=\(lat),\(lon)&q=\(encodedName)"
        } else {
            // Fallback to address-based link
            let encodedAddress = location.address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            mapLink = "https://maps.apple.com/?q=\(encodedAddress)"
        }
        
        shareText += "🗺️ \(mapLink)"
        
        let activityVC = UIActivityViewController(activityItems: [shareText], applicationActivities: nil)

        guard let presenter = poposTopViewControllerForModalPresentation() else { return }
        if let popover = activityVC.popoverPresentationController {
            popover.sourceView = presenter.view
            let b = presenter.view.bounds
            popover.sourceRect = CGRect(x: b.midX, y: b.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        presenter.present(activityVC, animated: true)
    }
}

/// The photo hero runs under the navigation buttons, so the system's blurred top edge is off while the photo is showing
/// and comes back once you scroll.
private struct HideTopScrollEdgeEffect: ViewModifier {
    var hidden: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.scrollEdgeEffectHidden(hidden, for: .top)
        } else {
            content
        }
    }
}

/// Reveals the compact nav-bar title (and the normal header) once the in-page title has scrolled under the header.
private struct DetailScrollOffsetTracker: ViewModifier {
    let titleRevealOffset: CGFloat
    @Binding var isRevealed: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top >= titleRevealOffset
            } action: { _, revealed in
                isRevealed = revealed
            }
        } else {
            content
        }
    }
}


private struct DetailButtonGlass<S: Shape>: ViewModifier {
    let shape: S
    let fallback: Color
    let border: Color
    var tint: Color? = nil

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(tint?.opacity(0.22)).interactive(), in: shape)
        } else {
            content
                .background(tint?.opacity(0.12) ?? fallback, in: shape)
                .overlay { shape.stroke(border, lineWidth: 1).allowsHitTesting(false) }
        }
    }
}
