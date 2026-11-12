//
//  ContentView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//

import SwiftUI
import UIKit
import MapKit
import CoreLocation
import UserNotifications
import FirebaseFirestore

struct ContentView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var discoveryDate = Date()
    @ObservedObject private var visitedManager = VisitedManager.shared
    @State private var searchText = ""
    @State private var homeTitle = HomeGreeting.current()
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedLocation: POPOSLocation?
    @State private var scrollAnchorID: UUID?
    @State private var showFilterSheet = false
    @State private var sortOption: SortOption = .distance
    @State private var areaFilter: AreaFilter = .all
    @State private var selectedAmenityFilters: Set<AmenityListFilterOption> = []
    @State private var visitedFilter: VisitedFilter = .all
    @State private var photoFilter: PhotoFilter = .all
    @State private var showOpenNowOnly = false
    @State private var show24HoursOnly = false
    @State private var showSurpriseMeLoading = false
    @State private var showNoLocationsMessage = false
    @StateObject private var locationManager = LocationManager()
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    @ObservedObject private var imageMetadata = POPOSImageMetadataService.shared
    
    var mockLocations: [POPOSLocation] {
        _ = overrideManager.lastUpdated
        return LocationOverrides.publicCatalog()
    }
    
    var filteredLocations: [POPOSLocation] {
        _ = overrideManager.lastUpdated
        _ = imageMetadata.catalog.fetchedAt
        var locations = mockLocations
        
        // Apply search filter
        if !searchText.isEmpty {
            locations = locations.filter { location in
                location.localizedName.localizedCaseInsensitiveContains(searchText) ||
                location.name.localizedCaseInsensitiveContains(searchText) ||
                location.address.localizedCaseInsensitiveContains(searchText) ||
                location.description.localizedCaseInsensitiveContains(searchText) ||
                location.hours.localizedCaseInsensitiveContains(searchText)
            }
        }
        
        // Apply area filter
        if areaFilter != .all {
            locations = locations.filter { location in
                getAreaForLocation(location) == areaFilter
            }
        }
        
        if !selectedAmenityFilters.isEmpty {
            locations = locations.filter { location in
                selectedAmenityFilters.allSatisfy { matchesAmenityListFilter(location, $0) }
            }
        }
        
        // Apply visited filter
        if visitedFilter != .all {
            locations = locations.filter { location in
                let isVisited = VisitedManager.shared.isVisited(location)
                return visitedFilter == .visited ? isVisited : !isVisited
            }
        }

        if photoFilter != .all {
            locations = locations.filter { location in
                let hasPhotos = POPOSImageCatalogStore.showsImages(for: location)
                return photoFilter == .withPhotos ? hasPhotos : !hasPhotos
            }
        }
        
        // Apply availability filter
        if showOpenNowOnly {
            locations = locations.filter { location in
                isLocationOpenNow(location)
            }
        }
        
        // Apply 24/7 filter
        if show24HoursOnly {
            locations = locations.filter { location in
                !isPermanentlyClosed(location) && isOpen24Hours(location)
            }
        }
        
        // Apply sorting
        switch sortOption {
        case .distance:
            // Sort by distance if location permission granted
            if let userLocation = locationManager.location {
                locations = locations.sorted { loc1, loc2 in
                    let dist1 = calculateDistance(from: userLocation, to: loc1) ?? Double.infinity
                    let dist2 = calculateDistance(from: userLocation, to: loc2) ?? Double.infinity
                    return dist1 < dist2
                }
            } else {
                // If no location, fall back to alphabetical
                locations = locations.sorted { $0.name < $1.name }
            }
        case .alphabetical:
            locations = locations.sorted { $0.name < $1.name }
        case .area:
            locations = locations.sorted { loc1, loc2 in
                let area1 = getAreaForLocation(loc1).rawValue
                let area2 = getAreaForLocation(loc2).rawValue
                if area1 == area2 {
                    return loc1.name < loc2.name
                }
                return area1 < area2
            }
        }
        
        return locations
    }
    
    // Check if any filters are active
    var hasActiveFilters: Bool {
        return areaFilter != .all ||
               !selectedAmenityFilters.isEmpty ||
               visitedFilter != .all ||
               photoFilter != .all ||
               showOpenNowOnly || 
               show24HoursOnly ||
               !searchText.isEmpty
    }
    
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var usesWideLayout: Bool {
        horizontalSizeClass == .regular
    }
    
    // Clear all filters to default values
    private func clearAllFilters() {
        areaFilter = .all
        selectedAmenityFilters = []
        visitedFilter = .all
        photoFilter = .all
        showOpenNowOnly = false
        show24HoursOnly = false
        searchText = ""
    }
    
    // Refresh function to update location and reload list
    @MainActor
    private func refreshLocations() async {
        // Request location update
        if locationManager.authorizationStatus == .authorizedWhenInUse || 
           locationManager.authorizationStatus == .authorizedAlways {
            locationManager.requestLocation()
        }
        // Small delay to allow location to update
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
    }
    
    private var openSuggestions: [POPOSLocation] {
        filteredLocations.filter {
            !isPermanentlyClosed($0) && POPOSHoursStatus.evaluate(LocationOverrides.effectiveHours(for: $0), at: discoveryDate).isOpen == true
        }
    }

    private var suggestedLocations: [POPOSLocation] {
        let candidates = openSuggestions.isEmpty ? filteredLocations.filter { !isPermanentlyClosed($0) } : openSuggestions
        let photoLedCandidates = candidates.withPhotosFirst()
        let unvisited = photoLedCandidates.filter { !visitedManager.isVisited($0) }
        let visited = photoLedCandidates.filter { visitedManager.isVisited($0) }
        return Array((unvisited + visited).prefix(5))
    }

    private var discoverySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !hasActiveFilters && !suggestedLocations.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text((openSuggestions.isEmpty ? "home.discover.plan" : "home.discover.open").localized)
                        .font(.title2.bold())
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text("home.discover.subtitle".localized)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 16)

                if dynamicTypeSize.isAccessibilitySize {
                    VStack(spacing: 16) {
                        ForEach(suggestedLocations) { location in
                            featuredPlaceButton(location)
                        }
                    }
                    .padding(.horizontal, 16)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .top, spacing: 12) {
                            ForEach(suggestedLocations) { location in
                                featuredPlaceButton(location)
                                    .frame(width: 250)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }

            HStack(alignment: .firstTextBaseline) {
                Text((hasActiveFilters ? "home.discover.results" : "home.discover.all").localized)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Text(filteredLocations.count, format: .number)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                if hasActiveFilters {
                    Button("button.clear_all_filters".localized) { clearAllFilters() }
                        .font(.subheadline)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .padding(.vertical, 8)
    }

    private func featuredPlaceButton(_ location: POPOSLocation) -> some View {
        Button { selectedLocation = location } label: {
            HomeDiscoveryCard(location: location, date: discoveryDate)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home-featured-\(location.id.uuidString)")
    }

    // Extract iPad layout to reduce complexity
    private var iPadLayout: some View {
        ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 16) {
                        DiscoveryQuickFilterBar(
                            showOpenNow: $showOpenNowOnly,
                            selectedAmenities: $selectedAmenityFilters
                        )
                        .padding(.top, 4)

                        discoverySection

                        // Locations Grid or Empty State
                    if filteredLocations.isEmpty && hasActiveFilters {
                        emptyStateView
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 60)
                    } else {
                        // 2-column grid for locations
                        let columns = [
                            GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12)
                        ]
                        
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(filteredLocations) { location in
                                Button(action: {
                                    selectedLocation = location
                                }) {
                                    LocationRowView(location: location, locationManager: locationManager)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                        .scrollTargetLayout()
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                    }
                }
                .id("top")
            }
            .scrollContentBackground(.hidden)
            .scrollPosition(id: $scrollAnchorID)
            .refreshable {
                await refreshLocations()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("ScrollToTop"))) { _ in
                withAnimation {
                    proxy.scrollTo("top", anchor: .top)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("SetSelectedLocation"))) { notification in
                if let location = notification.object as? POPOSLocation {
                    selectedLocation = location
                }
            }
        }
    }
    
    // Extract iPhone layout to reduce complexity
    private var iPhoneLayout: some View {
        ScrollViewReader { proxy in
            List {
                DiscoveryQuickFilterBar(
                    showOpenNow: $showOpenNowOnly,
                    selectedAmenities: $selectedAmenityFilters
                )
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .id("top")

                discoverySection
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)

                // Locations Section or Empty State
                Section {
                    if filteredLocations.isEmpty && hasActiveFilters {
                        emptyStateView
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 60)
                            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                            .listRowBackground(Color.clear)
                    } else {
                        ForEach(filteredLocations) { location in
                            Button(action: {
                                selectedLocation = location
                            }) {
                                LocationRowView(location: location, locationManager: locationManager)
                            }
                            .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .buttonStyle(PlainButtonStyle())
                            .accessibilityIdentifier("location-card-\(location.id.uuidString)")
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .refreshable {
                await refreshLocations()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("SetSelectedLocation"))) { notification in
                if let location = notification.object as? POPOSLocation {
                    selectedLocation = location
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("ScrollToTop"))) { _ in
                withAnimation {
                    proxy.scrollTo("top", anchor: .top)
                }
            }
        }
    }
    
    // Extract empty state view to reduce complexity
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
                .padding(.top, 40)
            
            Text("home.empty_state.title".localized)
                .font(.headline)
                .multilineTextAlignment(.center)
                .foregroundColor(.primary)
            
            Text("home.empty_state.message".localized)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal)
            
            Button(action: {
                clearAllFilters()
                scrollAnchorID = nil
            }) {
                Text("button.clear_all_filters".localized)
                    .font(.headline)
                    .foregroundColor(Color(uiColor: .systemBackground))
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.accentColor)
                    .cornerRadius(12)
            }
            .accessibilityIdentifier("home-reset-results")
            .padding(.horizontal, 40)
            .padding(.top, 10)
        }
    }
    
    var body: some View {
        ZStack {
            homeStack

            // Sits outside the navigation stack so the roll dims the whole screen,
            // navigation bar included.
            if showSurpriseMeLoading {
                SurpriseMeOverlay(
                    showNoLocationsMessage: showNoLocationsMessage,
                    onDismiss: {
                        showSurpriseMeLoading = false
                        showNoLocationsMessage = false
                    }
                )
            }
        }
    }

    private func refreshHomeTitle() {
        let greeting = HomeGreeting.current()
        if greeting != homeTitle { homeTitle = greeting }
    }

    private var homeStack: some View {
        NavigationStack {
            Group {
                if usesWideLayout {
                    iPadLayout
                } else {
                    iPhoneLayout
                }
            }
            .navigationTitle(homeTitle)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { refreshHomeTitle(); discoveryDate = Date() }
            .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { discoveryDate = $0 }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { refreshHomeTitle(); discoveryDate = Date() }
            }
            .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
                refreshHomeTitle()
            }
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button(action: {
                        surpriseMe()
                    }) {
                        Image(systemName: "dice.fill")
                            .foregroundColor(.primary)
                    }
                    .accessibilityLabel("Surprise Me")
                    .accessibilityIdentifier("home-surprise-button")

                    Button(action: {
                        showFilterSheet = true
                    }) {
                        Image(systemName: "slider.horizontal.3")
                            .foregroundColor(.primary)
                    }
                    .accessibilityLabel("filter.title".localized)
                    .accessibilityIdentifier("home-filter-button")
                }
            }
            .navigationDestination(isPresented: Binding(
                get: { selectedLocation != nil },
                set: { 
                    if !$0 { 
                        selectedLocation = nil
                        // Ensure tab bar is shown when navigating back
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            showTabBar()
                        }
                    } else {
                        // Hide tab bar when entering overlay
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            hideTabBar()
                        }
                    }
                }
            )) {
                if let location = selectedLocation {
                    LocationDetailView(location: location)
                } else {
                    EmptyView()
                }
            }
            .onChange(of: selectedLocation) { oldValue, newValue in
                if newValue != nil {
                    // Hide tab bar when entering overlay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        hideTabBar()
                    }
                }
            }
            .onChange(of: showSurpriseMeLoading) { _, newValue in
                // The roll owns the screen; the tab bar stays visible but inert.
                setTabBarInteractionEnabled(!newValue)
                if !newValue {
                    showNoLocationsMessage = false
                }
            }
            .sheet(isPresented: $showFilterSheet) {
                FilterBottomSheet(
                    sortOption: $sortOption,
                    areaFilter: $areaFilter,
                    selectedAmenityFilters: $selectedAmenityFilters,
                    visitedFilter: $visitedFilter,
                    photoFilter: $photoFilter,
                    showOpenNowOnly: $showOpenNowOnly,
                    show24HoursOnly: $show24HoursOnly,
                    locationManager: locationManager
                )
            }
            .onAppear {
                // Request location if permission granted
                if locationManager.authorizationStatus == .authorizedWhenInUse || 
                   locationManager.authorizationStatus == .authorizedAlways {
                    locationManager.requestLocation()
                }
            }
            // Tab re-tap → scroll to top is handled by each layout's own `ScrollViewReader`
            // (`iPhoneLayout` and `iPadLayout` both observe `ScrollToTop` directly).
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("TriggerRandomPOPOS"))) { _ in
                surpriseMe()
            }
        }
    }
    
    private func surpriseMe() {
        showSurpriseMeLoading = true
        showNoLocationsMessage = false
        
        // Filter for open locations (exclude permanently closed and currently closed)
        let openLocations = mockLocations.filter { location in
            !isPermanentlyClosed(location) && isLocationOpenNow(location)
        }
        
        // Keep the dice transition brief; the local result is already available.
        let delay = reduceMotion ? 0.0 : 0.55
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            if openLocations.isEmpty {
                showNoLocationsMessage = true
            } else {
                showSurpriseMeLoading = false
                selectedLocation = openLocations.randomElement()
            }
        }
    }
}

/// One-tap access to the filters people use most while casually browsing.
/// The full filter sheet remains available for area, visited state, and sorting.
struct DiscoveryQuickFilterBar: View {
    @Binding var showOpenNow: Bool
    @Binding var selectedAmenities: Set<AmenityListFilterOption>

    private let amenities: [AmenityListFilterOption] = [
        .outdoor,
        .indoor,
        .seating,
        .food,
        .outdoorWifi
    ]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 8) {
                quickFilterButton(
                    title: "filter.open_now_label".localized,
                    systemImage: "clock.fill",
                    isSelected: showOpenNow
                ) {
                    showOpenNow.toggle()
                }

                ForEach(amenities, id: \.self) { amenity in
                    quickFilterButton(
                        title: amenity.localizedTitle,
                        systemImage: amenity.systemImageName,
                        isSelected: selectedAmenities.contains(amenity)
                    ) {
                        if selectedAmenities.contains(amenity) {
                            selectedAmenities.remove(amenity)
                        } else {
                            selectedAmenities.insert(amenity)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .accessibilityIdentifier("discovery-quick-filters")
    }

    private func quickFilterButton(
        title: String,
        systemImage: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isSelected ? Color(uiColor: .systemBackground) : Color.primary)
                .padding(.horizontal, 14)
                .frame(minHeight: 38)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? Color.accentColor : Color(.secondarySystemBackground))
                )
                .overlay {
                    if !isSelected {
                        Capsule(style: .continuous)
                            .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// Speech Bubble Component
struct SpeechBubbleView<Content: View>: View {
    let text: String
    let isLarge: Bool
    let delay: Double
    @ViewBuilder let content: Content
    @State private var appear = false
    
    var body: some View {
                    VStack(alignment: .leading, spacing: 12) {
            Text(text)
                .font(isLarge ? .title : .headline)
                .fontWeight(.bold)
            
            content
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 4)
        }
        .overlay(alignment: .bottomLeading) {
            // Speech bubble tail
            Triangle()
                .fill(Color(.systemBackground))
                .frame(width: 20, height: 15)
                .offset(x: 30, y: 10)
                .shadow(color: .black.opacity(0.1), radius: 5, x: 0, y: 2)
        }
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 30)
        .scaleEffect(appear ? 1 : 0.9)
        .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(delay), value: appear)
        .onAppear {
            appear = true
        }
    }
}

// Triangle shape for speech bubble tail
struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

// Animated Rounded Box Component
struct AnimatedRoundedBox<Content: View>: View {
    let delay: Double
    @ViewBuilder let content: Content
    @State private var appear = false
    
    var body: some View {
        content
            .background {
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(.systemBackground))
                    .shadow(color: .black.opacity(0.08), radius: 12, x: 0, y: 4)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 20)
                    .stroke(
                        LinearGradient(
                            colors: [.primary.opacity(0.3), .primary.opacity(0.2)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 20)
            .scaleEffect(appear ? 1 : 0.95)
            .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(delay), value: appear)
            .onAppear {
                appear = true
            }
    }
}

// Feature Speech Bubble Component
struct FeatureSpeechBubble: View {
    let icon: String
    let text: String
    let delay: Double
    @State private var appear = false
    
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(
                    LinearGradient(
                        colors: [.primary, .secondary],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 28)
            
            Text(text)
                .font(.body)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.secondarySystemBackground))
                .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
        }
        .opacity(appear ? 1 : 0)
        .offset(x: appear ? 0 : -20)
        .animation(.spring(response: 0.5, dampingFraction: 0.75).delay(delay), value: appear)
        .onAppear {
            appear = true
        }
    }
}

// Feature Row Component
struct FeatureRow: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundColor(.primary)
                .frame(width: 24)
            
            Text(text)
                .font(.body)
                .foregroundColor(.primary)
        }
    }
}

// Quick Fact Row Component
struct QuickFactRow: View {
    let icon: String
    let title: String
    let subtitle: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.primary)
                .frame(width: 32)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding(.vertical, 8)
    }
}

struct RoadmapView: View {
    var body: some View {
        List {
            Section {
                Text("Roadmap")
                    .font(.headline)
                    .padding(.vertical, 8)
            }
        }
        .navigationTitle("nav.roadmap".localized)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct HelpSupportView: View {
    var body: some View {
        List {
            Section {
                Text("Help and Support")
                    .font(.headline)
                    .padding(.vertical, 8)
            }
        }
        .navigationTitle("nav.help_support".localized)
        .navigationBarTitleDisplayMode(.inline)
    }
}
