//
//  LocationDetailView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import UIKit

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

/// Tracks the bottom of the in-content title in screen coordinates so the inline nav-bar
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
    /// One entry per carousel slide. Rebuilt when cloud metadata or admin overrides change.
    @State private var imageRequests: [POPOSImageRequest] = []
    @State private var isHoursExpanded = false
    @State private var showReviewDetails = false
    @State private var showsNavBarTitle = false
    @ObservedObject private var favoritesManager = FavoritesManager.shared
    @ObservedObject private var visitedManager = VisitedManager.shared
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    @ObservedObject private var imageMetadata = POPOSImageMetadataService.shared
    @ObservedObject private var placeRatingsManager = PlaceRatingsManager.shared
    @State private var showReportSheet = false
    @State private var showReportSuccessAlert = false
    @State private var showContributeSheet = false
    @State private var showContributeSuccessAlert = false
    @State private var showContributeAuthSheet = false
    @State private var showMapChoiceAlert = false
    @Environment(\.dismiss) var dismiss
    
    // Check if device is iPad
    private var isIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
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
        let hoursLower = effectiveHours.lowercased()
        return hoursLower.contains("24/7") || hoursLower.contains("open at all times") || hoursLower.contains("open 24/7")
    }
    
    // Get current day name
    private var currentDayName: String {
        let calendar = Calendar.current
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
    
    // Get status text (e.g., "Closed - Opens Monday at 7:00 AM" or "Open until 7:00 PM")
    private var statusText: String {
        if isPermanentlyClosed {
            return "status.permanently_closed".localized
        }
        if is24Hours {
            return "status.open_24_7".localized
        }
        
        let calendar = Calendar.current
        let now = Date()
        let currentDay = calendar.component(.weekday, from: now) // 1 = Sunday, 2 = Monday, etc.
        let currentHour = calendar.component(.hour, from: now)
        let currentMinute = calendar.component(.minute, from: now)
        let currentTime = currentHour * 60 + currentMinute // minutes since midnight
        
        let dayHours = parseHoursByDay()
        // Keep English names for dictionary keys
        let dayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        let dayIndexMap: [String: Int] = [
            "Sunday": 1, "Monday": 2, "Tuesday": 3, "Wednesday": 4,
            "Thursday": 5, "Friday": 6, "Saturday": 7
        ]
        
        // Check if currently open
        let todayHours = dayHours[currentDayName] ?? "status.closed".localized
        if todayHours != "status.closed".localized {
            // Parse today's hours to see if we're within the time range
            if let timeRange = parseTimeRangeFromHours(todayHours) {
                if currentTime >= timeRange.start && currentTime <= timeRange.end {
                    // Currently open - show closing time
                    let closeTime = formatMinutesToTime(timeRange.end)
                    return String(format: "status.open_until".localized, closeTime)
                } else if currentTime < timeRange.start {
                    // Opens later today
                    let openTime = formatMinutesToTime(timeRange.start)
                    return String(format: "status.closed_opens_today".localized, openTime)
                } else {
                    // Closed for today, find next open day
                    return findNextOpenDay(currentDay: currentDay, dayHours: dayHours, dayNames: dayNames, dayIndexMap: dayIndexMap)
                }
            }
        }
        
        // Currently closed - find next open day
        return findNextOpenDay(currentDay: currentDay, dayHours: dayHours, dayNames: dayNames, dayIndexMap: dayIndexMap)
    }
    
    // Determine if status should be green (open) or red (closed)
    private var isStatusOpen: Bool {
        if isPermanentlyClosed {
            return false
        }
        if is24Hours {
            return true
        }
        
        let calendar = Calendar.current
        let now = Date()
        let currentHour = calendar.component(.hour, from: now)
        let currentMinute = calendar.component(.minute, from: now)
        let currentTime = currentHour * 60 + currentMinute
        
        let dayHours = parseHoursByDay()
        let todayHours = dayHours[currentDayName] ?? "status.closed".localized
        
        if todayHours != "status.closed".localized {
            if let timeRange = parseTimeRangeFromHours(todayHours) {
                return currentTime >= timeRange.start && currentTime <= timeRange.end
            }
        }
        
        return false
    }
    
    private func findNextOpenDay(currentDay: Int, dayHours: [String: String], dayNames: [String], dayIndexMap: [String: Int]) -> String {
        // Check remaining days this week (starting from tomorrow)
        for i in 1..<7 {
            let nextDayIndex = (currentDay + i - 1) % 7
            let nextDayName = dayNames[nextDayIndex]
            if let hours = dayHours[nextDayName], hours != "status.closed".localized {
                if let timeRange = parseTimeRangeFromHours(hours) {
                    let openTime = formatMinutesToTime(timeRange.start)
                    // Localize the day name for display
                    let localizedDayName = localizeDayName(nextDayName)
                    return String(format: "status.closed_opens_day".localized, localizedDayName, openTime)
                } else {
                    // If we can't parse time, just show the day
                    let localizedDayName = localizeDayName(nextDayName)
                    return String(format: "status.closed_opens_day_no_time".localized, localizedDayName)
                }
            }
        }
        return "status.closed".localized
    }
    
    // Get today's hours for display
    private var todayHoursText: String {
        let dayHours = parseHoursByDay()
        let todayHours = dayHours[currentDayName] ?? "status.closed".localized
        if todayHours == "status.closed".localized {
            return localizeHours(effectiveHours)
        }
        return String(format: "status.today".localized, todayHours)
    }
    
    private func parseTimeRangeFromHours(_ hoursStr: String) -> (start: Int, end: Int)? {
        // Parse format like "8AM-6PM" or "8:00AM-6:00PM"
        let pattern = #"(\d{1,2}):?(\d{2})?\s*(AM|PM)\s*[-–]\s*(\d{1,2}):?(\d{2})?\s*(AM|PM)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: hoursStr, range: NSRange(hoursStr.startIndex..., in: hoursStr)) else {
            return nil
        }
        
        let startHourStr = String(hoursStr[Range(match.range(at: 1), in: hoursStr)!])
        let startMinStr = match.range(at: 2).location != NSNotFound ? String(hoursStr[Range(match.range(at: 2), in: hoursStr)!]) : "0"
        let startPeriod = String(hoursStr[Range(match.range(at: 3), in: hoursStr)!]).uppercased()
        
        let endHourStr = String(hoursStr[Range(match.range(at: 4), in: hoursStr)!])
        let endMinStr = match.range(at: 5).location != NSNotFound ? String(hoursStr[Range(match.range(at: 5), in: hoursStr)!]) : "0"
        let endPeriod = String(hoursStr[Range(match.range(at: 6), in: hoursStr)!]).uppercased()
        
        guard let startHour = Int(startHourStr),
              let startMin = Int(startMinStr),
              let endHour = Int(endHourStr),
              let endMin = Int(endMinStr) else {
            return nil
        }
        
        var startMinutes = startHour % 12 * 60 + startMin
        if startPeriod == "PM" && startHour != 12 {
            startMinutes += 12 * 60
        }
        if startPeriod == "AM" && startHour == 12 {
            startMinutes = startMin
        }
        
        var endMinutes = endHour % 12 * 60 + endMin
        if endPeriod == "PM" && endHour != 12 {
            endMinutes += 12 * 60
        }
        if endPeriod == "AM" && endHour == 12 {
            endMinutes = endMin
        }
        
        return (startMinutes, endMinutes)
    }
    
    private func formatMinutesToTime(_ minutes: Int) -> String {
        let hours = minutes / 60
        let mins = minutes % 60
        let period = hours >= 12 ? "PM" : "AM"
        let displayHour = hours > 12 ? hours - 12 : (hours == 0 ? 12 : hours)
        if mins == 0 {
            return "\(displayHour):00 \(period)"
        } else {
            return "\(displayHour):\(String(format: "%02d", mins)) \(period)"
        }
    }
    
    // Parse hours into day-by-day breakdown
    private func parseHoursByDay() -> [String: String] {
        let hours = effectiveHours
        var dayHours: [String: String] = [:]
        
        // Keep English names for dictionary keys
        let dayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        
        // If it's 24/7, set all days to 24/7
        if is24Hours {
            for day in dayNames {
                dayHours[day] = "status.open_24_7".localized
            }
            return dayHours
        }
        
        // Initialize all days as "Closed"
        for day in dayNames {
            dayHours[day] = "status.closed".localized
        }
        
        // Check for "Daily:" or "Daily" format (e.g., "Daily: 8AM-10PM")
        let dailyPattern = #"^(Daily:?\s*)(.+)$"#
        if let regex = try? NSRegularExpression(pattern: dailyPattern, options: .caseInsensitive),
           let match = regex.firstMatch(in: hours, range: NSRange(hours.startIndex..., in: hours)) {
            let timeOnly = String(hours[Range(match.range(at: 2), in: hours)!]).trimmingCharacters(in: .whitespaces)
            // Apply the time to all days, removing "Daily" prefix
            for day in dayNames {
                dayHours[day] = timeOnly
            }
            return dayHours
        }
        
        let dayMap: [String: Int] = [
            "sun": 0, "sunday": 0,
            "mon": 1, "monday": 1, "m": 1,
            "tue": 2, "tuesday": 2, "t": 2,
            "wed": 3, "wednesday": 3, "w": 3,
            "thu": 4, "thursday": 4, "th": 4, "r": 4,
            "fri": 5, "friday": 5, "f": 5,
            "sat": 6, "saturday": 6, "s": 6
        ]
        
        var parsedRange: ClosedRange<Int>? = nil
        var timeString: String = ""
        
        // Try pattern: "Mon-Fri: 8AM-6PM" or "Monday-Friday: 8AM-6PM"
        if let regex = try? NSRegularExpression(pattern: #"([A-Za-z]+)-([A-Za-z]+):\s*([\d:APM\s-]+)"#, options: .caseInsensitive),
           let match = regex.firstMatch(in: hours, range: NSRange(hours.startIndex..., in: hours)) {
            let startDay = String(hours[Range(match.range(at: 1), in: hours)!]).lowercased()
            let endDay = String(hours[Range(match.range(at: 2), in: hours)!]).lowercased()
            timeString = String(hours[Range(match.range(at: 3), in: hours)!]).trimmingCharacters(in: .whitespaces)
            
            if let startIndex = dayMap[startDay], let endIndex = dayMap[endDay] {
                parsedRange = startIndex...endIndex
            }
        }
        // Try pattern: "8AM - 6PM, M-F" or "8AM-6PM, M-F"
        else if let regex = try? NSRegularExpression(pattern: #"([\d:APM\s-]+),\s*([A-Za-z]+)-([A-Za-z]+)"#, options: .caseInsensitive),
                let match = regex.firstMatch(in: hours, range: NSRange(hours.startIndex..., in: hours)) {
            timeString = String(hours[Range(match.range(at: 1), in: hours)!]).trimmingCharacters(in: .whitespaces)
            let startDay = String(hours[Range(match.range(at: 2), in: hours)!]).lowercased()
            let endDay = String(hours[Range(match.range(at: 3), in: hours)!]).lowercased()
            
            if let startIndex = dayMap[startDay], let endIndex = dayMap[endDay] {
                parsedRange = startIndex...endIndex
            }
        }
        // Try pattern: "8AM-6PM M-F" or "10AM-5PM, M-F"
        else if let regex = try? NSRegularExpression(pattern: #"([\d:APM\s-]+)\s+([A-Za-z]+)-([A-Za-z]+)"#, options: .caseInsensitive),
                let match = regex.firstMatch(in: hours, range: NSRange(hours.startIndex..., in: hours)) {
            timeString = String(hours[Range(match.range(at: 1), in: hours)!]).trimmingCharacters(in: .whitespaces)
            let startDay = String(hours[Range(match.range(at: 2), in: hours)!]).lowercased()
            let endDay = String(hours[Range(match.range(at: 3), in: hours)!]).lowercased()
            
            if let startIndex = dayMap[startDay], let endIndex = dayMap[endDay] {
                parsedRange = startIndex...endIndex
            }
        }
        
        // If we successfully parsed a range, set those days to the time, others remain "Closed"
        if let range = parsedRange, !timeString.isEmpty {
            for i in range {
                dayHours[dayNames[i]] = timeString
            }
        } else {
            // If we couldn't parse, show the original hours for all days
            for day in dayNames {
                dayHours[day] = hours
            }
        }
        
        return dayHours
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
        Label(statusText, systemImage: "clock")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(isStatusOpen ? Color.green : Color.red)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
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
                            value: titleGeo.frame(in: .global).maxY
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

            if let notes = LocationOverrides.override(for: location.name)?.accessNotesOverride {
                Label(notes, systemImage: "door.left.hand.open")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(12)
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
                                        Capsule()
                                            .fill(index == currentImageIndex ? Color.white : Color.white.opacity(0.3))
                                            .frame(width: index == currentImageIndex ? 24 : 8, height: 4)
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

                                    if let accessibility = location.accessibility, !accessibility.isEmpty {
                                        DetailAmenityChip(title: "detail.accessible".localized)
                                    }
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 8)
                            
                            Divider()
                                .padding(.horizontal, 20)
                        }
                        
                        // Hours Section (at bottom)
                        if !effectiveHours.isEmpty {
                            VStack(alignment: .leading, spacing: 0) {
                                if is24Hours {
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
                                                        isCurrentDay ? Color.blue.opacity(0.1) : Color.clear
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
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 34) // Extra padding for safe area
                .background(
                    Color(.systemBackground)
                        .shadow(color: Color.black.opacity(0.1), radius: 10, y: -5)
                )
            }
            .ignoresSafeArea(edges: .bottom)
            
        }
        .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(location.localizedName)
                        .font(.headline)
                        .lineLimit(1)
                        .opacity(showsNavBarTitle ? 1 : 0)
                        .animation(.easeInOut(duration: 0.18), value: showsNavBarTitle)
                        .accessibilityHidden(!showsNavBarTitle)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if imageRequests.isEmpty {
                        Menu {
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
                        }
                        .tint(.primary)
                        .accessibilityLabel("button.more_options".localized)
                    } else {
                        Button(action: { showReportSheet = true }) {
                            Image(systemName: "flag")
                                .foregroundStyle(.primary)
                        }
                        .tint(.primary)
                        .accessibilityLabel("report.button.accessibility".localized)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { shareLocation() }) {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundStyle(.primary)
                    }
                    .tint(.primary)
                    .accessibilityLabel("Share")
                }
            }
            .onPreferenceChange(LocationDetailTitleOffsetKey.self) { titleMaxY in
                // Inline nav bar bottom is roughly status bar + 44pt. Once the title's bottom
                // crosses above it, swap in the centered nav-bar title; below it, hide it.
                let threshold: CGFloat = 100
                let shouldShow = titleMaxY < threshold
                if shouldShow != showsNavBarTitle {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        showsNavBarTitle = shouldShow
                    }
                }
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
