//
//  LocationDetailView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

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
    @State private var isHoursExpanded = false
    @State private var showReviewDetails = false
    @State private var showsNavBarTitle = false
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
    @Environment(\.colorScheme) private var colorScheme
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
    
    // Check if hours are 24/7
    private var is24Hours: Bool {
        POPOSHoursStatus.dayValues(effectiveHours).allSatisfy { $0 == .open24Hours }
    }

    // Get current day name
    private var currentDayName: String {
        let calendar = POPOSHoursStatus.sanFranciscoCalendar
        let weekday = calendar.component(.weekday, from: Date())
        // Keep English names for dictionary keys
        let dayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        return dayNames[weekday - 1] // weekday is 1-7, array is 0-6
    }
    
    // Helper to localize day names for display
    private func localizeDayName(_ englishDayName: String) -> String {
        let dayMap: [String: String] = [
            "Sunday": "day.sunday".localized,
            "Monday": "day.monday".localized,
            "Tuesday": "day.tuesday".localized,
            "Wednesday": "day.wednesday".localized,
            "Thursday": "day.thursday".localized,
            "Friday": "day.friday".localized,
            "Saturday": "day.saturday".localized
        ]
        return dayMap[englishDayName] ?? englishDayName
    }
    
    private var todayHoursText: String {
        let days = parseHoursByDay()
        return "status.today".localized(with: days[currentDayName] ?? "status.hours_unknown".localized)
    }

    private func parseHoursByDay() -> [String: String] {
        let values = POPOSHoursStatus.dayValues(effectiveHours)
        let schedule = POPOSWeeklyHoursSchedule.allClosed
        return Dictionary(uniqueKeysWithValues: POPOSWeeklyHoursSchedule.dayNames.enumerated().map { index, name in
            let text: String
            switch values[index] {
            case .closed?: text = "status.closed".localized
            case .open24Hours?: text = "status.open_24_7".localized
            case .timeRange?: text = localizeHours(schedule.displayString(for: values[index]!))
            case nil: text = "status.hours_unknown".localized
            }
            return (name, text)
        })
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

    private var identityStatusPill: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let status = POPOSHoursStatus.evaluate(effectiveHours, at: context.date)
            let text = isPermanentlyClosed ? "status.permanently_closed".localized : status.localizedSummary(at: context.date)
            Label(text, systemImage: status.isOpen == nil && !isPermanentlyClosed ? "clock.badge.questionmark" : "clock")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(status.isOpen == nil && !isPermanentlyClosed ? Color.primary : .white)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(isPermanentlyClosed ? Color.red : (status.isOpen == nil ? Color(.secondarySystemBackground) : (status.isOpen == true ? Color.green : Color.red)))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    @ViewBuilder
    private var identityRatingPill: some View {
        if let rating = displayRating, let reviewCount = displayReviewCount, rating > 0, reviewCount > 0 {
            Button {
                showReviewDetails = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "star.fill")
                        .foregroundStyle(.yellow)
                    Text(String(format: "%.1f", rating))
                        .fontWeight(.semibold)
                    Text("(\(reviewCount))")
                        .foregroundStyle(.secondary)
                }
                .font(.footnote)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("\(rating), \(reviewCount)"))
        }
    }

    private var identitySection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(location.localizedName)
                .font(.system(.largeTitle, weight: .bold))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .background(
                    GeometryReader { titleGeo in
                        Color.clear.preference(
                            key: LocationDetailTitleOffsetKey.self,
                            value: titleGeo.frame(in: .named("locationDetailViewport")).maxY
                        )
                    }
                )

            Label {
                Text(location.address)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "mappin")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.tint)
            }
            .padding(.top, 10)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    identityStatusPill
                    VerificationLabel(location: location)
                    identityRatingPill
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        identityStatusPill
                        identityRatingPill
                    }
                    VerificationLabel(location: location)
                }
            }
            .padding(.top, 14)

            if let notes = locationEntranceNotes(location) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("detail.getting_inside".localized, systemImage: "door.left.hand.open")
                        .font(.subheadline.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text(notes)
                        .font(.callout)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.top, 14)
            }

            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        withAnimation {
                            favoritesManager.toggleFavorite(location)
                        }
                    } label: {
                        Label("action.favorite".localized, systemImage: favoritesManager.isFavorite(location) ? "heart.fill" : "heart")
                    }
                    .buttonStyle(NativeButtonStyle(
                        isActive: favoritesManager.isFavorite(location),
                        activeColor: .red
                    ))

                    Button {
                        withAnimation {
                            visitedManager.toggleVisited(location)
                        }
                    } label: {
                        Label(visitedManager.isVisited(location) ? "action.visited".localized : "action.mark_visited".localized, systemImage: visitedManager.isVisited(location) ? "checkmark.circle.fill" : "checkmark.circle")
                    }
                    .buttonStyle(NativeButtonStyle(
                        isActive: visitedManager.isVisited(location),
                        activeColor: .green
                    ))
                }

                AddToCollectionMenu(location: location)
            }
            .padding(.top, 20)
        }
        .padding(.horizontal, 20)
        .padding(.top, 26)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
        )
        .padding(.horizontal, 12)
        .padding(.top, isPermanentlyClosed ? 16 : -18)
    }
    
    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Image Carousel
                    ZStack {
                        if imageRequests.isEmpty {
                            LocationImagePlaceholderView(iconSize: 56)
                                .frame(height: imageHeight)
                                .clipped()
                        } else {
                            TabView(selection: Binding(
                                get: { currentImageIndex },
                                set: { newValue in
                                    currentImageIndex = newValue
                                }
                            )) {
                                ForEach(Array(imageRequests.enumerated()), id: \.offset) { index, request in
                                    POPOSPhotoView(
                                        request: request,
                                        placeholderIconSize: 56,
                                        accessibilityDescription: "popos.image.accessibility.numbered".localized(
                                            with: location.localizedName, index + 1, imageRequests.count
                                        )
                                    )
                                    .frame(height: imageHeight)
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
                            .frame(height: imageHeight)
                            .tabViewStyle(.page(indexDisplayMode: .never))
                            .id(imageRequests.count) // Force refresh when the photo set changes
                            
                            // Navigation buttons - centered vertically
                            HStack {
                                Button(action: {
                                    withAnimation(.easeInOut(duration: 0.3)) {
                                        if currentImageIndex > 0 {
                                            currentImageIndex -= 1
                                        } else {
                                            currentImageIndex = imageRequests.count - 1
                                        }
                                    }
                                }) {
                                    Image(systemName: "chevron.left")
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundColor(.white)
                                        .frame(width: 40, height: 40)
                                        .background(Color.black.opacity(0.5))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(PlainButtonStyle())
                                .padding(.leading, 12)
                                
                                Spacer()
                                
                                Button(action: {
                                    withAnimation(.easeInOut(duration: 0.3)) {
                                        if currentImageIndex < imageRequests.count - 1 {
                                            currentImageIndex += 1
                                        } else {
                                            currentImageIndex = 0
                                        }
                                    }
                                }) {
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundColor(.white)
                                        .frame(width: 40, height: 40)
                                        .background(Color.black.opacity(0.5))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(PlainButtonStyle())
                                .padding(.trailing, 12)
                            }
                            .frame(height: imageHeight)
                            .allowsHitTesting(true)
                            
                            // Page indicator at bottom
                            VStack {
                                Spacer()
                                
                                HStack(spacing: 6) {
                                    ForEach(0..<imageRequests.count, id: \.self) { index in
                                        let isCurrent = (index == currentImageIndex)
                                        Capsule()
                                            .fill(isCurrent ? Color.white : Color.white.opacity(0.3))
                                            .frame(width: isCurrent ? 24 : 8, height: 4)
                                            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: currentImageIndex)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .accessibilityElement()
                                .accessibilityLabel(Text("popos.image.page_indicator".localized(
                                    with: currentImageIndex + 1, imageRequests.count
                                )))
                            }
                            .frame(height: imageHeight)
                        }
                    }
                    
                    // Permanently Closed Banner
                    if isPermanentlyClosed {
                        VStack(spacing: 0) {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.white)
                                    .font(.headline)
                                Text(permanentlyClosedMessage)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(.white)
                                Spacer()
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 14)
                            .background(Color.red)
                        }
                    }
                    
                    VStack(alignment: .leading, spacing: 16) {
                        identitySection

                        if LocationOverrides.override(for: location.name)?.photosUnderReview == true {
                            Label {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("photos.review.title".localized).font(.subheadline.weight(.semibold))
                                    Text("photos.review.notice".localized).font(.subheadline)
                                }
                            } icon: {
                                Image(systemName: "exclamationmark.triangle")
                                    .foregroundStyle(Color.primary)
                            }
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                            .padding(.horizontal, 20)
                            .accessibilityElement(children: .combine)
                        }

                        Divider()
                            .padding(.horizontal, 20)
                        
                        // About Section
                        let descriptionToShow = !location.localizedDescription.isEmpty ? location.localizedDescription : (location.fullDescription ?? location.description)
                        if !descriptionToShow.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                DetailSectionHeader(title: "detail.about_space".localized)

                                Text(descriptionToShow)
                                    .font(.callout)
                                    .foregroundStyle(.primary.opacity(0.85))
                                    .lineSpacing(4)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 8)
                            
                            Divider()
                                .padding(.horizontal, 20)
                        }
                        
                        // Amenities Section - only show if there are amenities
                        let hasAmenities = (location.type != nil && !location.type!.isEmpty) ||
                                         (location.amenities != nil && !location.amenities!.isEmpty) ||
                                         (location.foodService != nil && !location.foodService!.isEmpty && location.foodService!.lowercased() != "no") ||
                                         (location.restrooms != nil && !location.restrooms!.isEmpty && location.restrooms!.lowercased() != "no") ||
                                         (location.accessibility != nil && !location.accessibility!.isEmpty)
                        
                        if hasAmenities {
                            VStack(alignment: .leading, spacing: 12) {
                                DetailSectionHeader(title: "detail.amenities".localized)

                                DetailWrappingLayout(spacing: 8) {
                                    if let localizedType = location.localizedType, !localizedType.isEmpty {
                                        DetailAmenityChip(title: localizedType)
                                    }

                                    if let amenities = location.amenities, !amenities.isEmpty {
                                        ForEach(amenities.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !isCoveredByServiceChip($0) }, id: \.self) { amenity in
                                            DetailAmenityChip(title: localizedDetailAmenityTitle(String(amenity)))
                                        }
                                    }

                                    if let foodService = location.foodService, !foodService.isEmpty && foodService.lowercased() != "no" {
                                        DetailAmenityChip(title: "detail.food_service".localized)
                                    }

                                    if let restrooms = location.restrooms, !restrooms.isEmpty && restrooms.lowercased() != "no" {
                                        DetailAmenityChip(title: "detail.restrooms".localized)
                                    }

                                    if hasAccessibility(location) {
                                        DetailAmenityChip(title: "detail.access_reported".localized)
                                    }
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 8)
                            
                            Divider()
                                .padding(.horizontal, 20)
                        }
                        
                        if let accessNotes = location.accessibility?.trimmingCharacters(in: .whitespacesAndNewlines), !accessNotes.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                DetailSectionHeader(title: "detail.access_notes".localized)
                                Text(accessNotes)
                                    .font(.callout)
                                    .fixedSize(horizontal: false, vertical: true)
                                if !hasAccessibility(location) {
                                    Text("detail.access_unverified".localized)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 8)
                            Divider().padding(.horizontal, 20)
                        }

                        // Hours Section (at bottom)
                        Group {
                            VStack(alignment: .leading, spacing: 0) {
                                if POPOSHoursStatus.dayValues(effectiveHours).allSatisfy({ $0 == nil }) {
                                    VStack(alignment: .leading, spacing: 10) {
                                        DetailSectionHeader(title: "detail.hours".localized)
                                        Text("status.hours_unknown".localized)
                                            .font(.callout)
                                            .foregroundStyle(.secondary)
                                        if !effectiveHours.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                            Text(localizeHours(effectiveHours))
                                                .font(.callout)
                                        }
                                    }
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 8)
                                } else if is24Hours {
                                    // Non-clickable 24/7 hours
                                    VStack(alignment: .leading, spacing: 10) {
                                        DetailSectionHeader(title: "detail.hours".localized)

                                        Text(localizeHours(effectiveHours))
                                            .font(.callout)
                                            .foregroundStyle(.primary.opacity(0.85))
                                    }
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 8)
                                } else {
                                    // Clickable expandable hours
                                    VStack(alignment: .leading, spacing: 0) {
                                        Button(action: {
                                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                                isHoursExpanded.toggle()
                                            }
                                        }) {
                                            HStack {
                                                DetailSectionHeader(title: "detail.hours".localized)
                                                
                                                Spacer()
                                                
                                                Image(systemName: isHoursExpanded ? "chevron.up" : "chevron.down")
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundColor(.secondary)
                                            }
                                            .padding(.horizontal, 20)
                                            .padding(.vertical, 12)
                                        }
                                        .buttonStyle(PlainButtonStyle())
                                        
                                        if isHoursExpanded {
                                            let dayHours = parseHoursByDay()
                                            // English names for dictionary keys
                                            let englishDayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
                                            
                                            VStack(alignment: .leading, spacing: 8) {
                                                ForEach(englishDayNames, id: \.self) { englishDay in
                                                    let isCurrentDay = englishDay == currentDayName
                                                    let localizedDay = localizeDayName(englishDay)
                                                    
                                                    HStack(spacing: 12) {
                                                        Text(localizedDay)
                                                            .font(.subheadline)
                                                            .fontWeight(isCurrentDay ? .semibold : .medium)
                                                            .foregroundColor(.primary)
                                                            .frame(width: 110, alignment: .leading)
                                                        
                                                        Text(dayHours[englishDay] ?? localizeHours(effectiveHours))
                                                            .font(.subheadline)
                                                            .foregroundColor(isCurrentDay ? .primary : .secondary)
                                                        
                                                        Spacer()
                                                    }
                                                    .padding(.horizontal, 16)
                                                    .padding(.vertical, 10)
                                                    .background(
                                                        isCurrentDay ? Color.primary.opacity(0.1) : Color.clear
                                                    )
                                                    .cornerRadius(10)
                                                }
                                            }
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 8)
                                            .padding(.bottom, 12)
                                        } else {
                                            Text(todayHoursText)
                                                .font(.callout)
                                                .foregroundStyle(.primary.opacity(0.85))
                                                .padding(.horizontal, 20)
                                                .padding(.bottom, 12)
                                        }
                                    }
                                }
                            }
                            
                            Divider()
                                .padding(.horizontal, 20)
                        }
                        
                        // Map Section
                        if let latitude = location.latitude, let longitude = location.longitude {
                            VStack(alignment: .leading, spacing: 12) {
                                DetailSectionHeader(title: "detail.location".localized)
                                    .padding(.horizontal, 20)
                                    .padding(.top, 8)
                                
                                LocationDetailMapView(
                                    latitude: latitude,
                                    longitude: longitude,
                                    name: location.localizedName
                                )
                                .frame(height: 250)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .padding(.horizontal, 20)
                            }
                            .padding(.vertical, 8)
                            
                            Divider()
                                .padding(.horizontal, 20)
                        }
                        
                        // Add bottom padding for fixed bottom bar
                        Color.clear
                            .frame(height: 60)
                    }
                }
                .frame(maxWidth: usesWideLayout ? 720 : .infinity)
                .frame(maxWidth: .infinity)
            }
            
            // Fixed Bottom Bar - positioned at absolute bottom
            VStack {
                Spacer()
                
                // Directions only (share moved to navigation bar trailing, like Android)
                Button(action: {
                    presentDirections()
                }) {
                    Label("button.directions".localized, systemImage: "location.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(colorScheme == .dark ? Color.black : Color("AccentColor"))
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .frame(maxWidth: usesWideLayout ? 720 : .infinity)
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 34) // Extra padding for safe area
                .frame(maxWidth: .infinity)
                .background(
                    Color(.systemBackground)
                        .shadow(color: Color.black.opacity(0.1), radius: 10, y: -5)
                )
            }
            .ignoresSafeArea(edges: .bottom)
            
        }
        .coordinateSpace(name: "locationDetailViewport")
        .modifier(SoftHeaderScrollEdgeModifier())
        .navigationBarTitleDisplayMode(.inline)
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
                showsNavBarTitle = titleMaxY <= 0
            }
        .fullScreenCover(isPresented: $showPhotoViewer) {
            ContributionPhotoLightboxView(
                requests: imageRequests,
                locationName: location.localizedName,
                initialIndex: currentImageIndex,
                onDismiss: { showPhotoViewer = false }
            )
        }
        .sheet(isPresented: $showReviewDetails) {
            if let rating = displayRating, let reviewCount = displayReviewCount {
                ReviewDetailsSheet(
                    rating: rating,
                    reviewCount: reviewCount,
                    reviews: livePlaceRating?.reviews ?? [],
                    googleMapsUri: livePlaceRating?.googleMapsUri
                )
            }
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
        .onAppear {
            refreshImageRequests()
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
