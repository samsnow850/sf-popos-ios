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

struct CenteredLargeTitleModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(NavigationBarAccessor())
    }
}

struct NavigationBarAccessor: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        let controller = UIViewController()
        return controller
    }
    
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let window = windowScene.windows.first {
                findAndCenterLargeTitle(in: window)
            }
        }
    }
    
    private func findAndCenterLargeTitle(in view: UIView) {
        if let label = view as? UILabel,
           label.font.pointSize >= 30,
           (label.text == "SF POPOS" || label.text == "app.title".localized) {
            label.textAlignment = .center
            return
        }
        for subview in view.subviews {
            findAndCenterLargeTitle(in: subview)
        }
    }
}

extension View {
    func centeredLargeTitle() -> some View {
        self.modifier(CenteredLargeTitleModifier())
    }
}

// Native iOS Button Style
struct NativeButtonStyle: ButtonStyle {
    var isActive: Bool
    var activeColor: Color
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline)
            .fontWeight(.medium)
            .foregroundColor(isActive ? .white : activeColor)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                Group {
                    if isActive {
                        activeColor
                    } else {
                        Color(.systemGray6)
                    }
                }
            )
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isActive ? Color.clear : Color(.systemGray4), lineWidth: 0.5)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.8 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct ContentView: View {
    @State private var searchText = ""
    @State private var selectedLocation: POPOSLocation?
    @State private var showFilterSheet = false
    @State private var sortOption: SortOption = .distance
    @State private var areaFilter: AreaFilter = .all
    @State private var selectedAmenityFilters: Set<AmenityListFilterOption> = []
    @State private var visitedFilter: VisitedFilter = .all
    @State private var showOpenNowOnly = false
    @State private var show24HoursOnly = false
    @State private var showSurpriseMeLoading = false
    @State private var showNoLocationsMessage = false
    @State private var showSmartSurprise = false
    @State private var showTripPlanner = false
    @StateObject private var locationManager = LocationManager()
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    
    var mockLocations: [POPOSLocation] {
        _ = overrideManager.lastUpdated
        return LocationOverrides.publicCatalog()
    }
    
    var filteredLocations: [POPOSLocation] {
        _ = overrideManager.lastUpdated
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
               showOpenNowOnly || 
               show24HoursOnly ||
               !searchText.isEmpty
    }
    
    // Check if device is iPad
    private var isIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }
    
    // Clear all filters to default values
    private func clearAllFilters() {
        sortOption = .distance
        areaFilter = .all
        selectedAmenityFilters = []
        visitedFilter = .all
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
    
    // Extract iPad layout to reduce complexity
    private var iPadLayout: some View {
        ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 16) {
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
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                    }
                }
                .id("top")
            }
            .scrollContentBackground(.hidden)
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
                // Invisible top anchor row that `ScrollViewReader` can target on tab re-tap.
                Color.clear
                    .frame(height: 0)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .id("top")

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
            }) {
                Text("button.clear_all_filters".localized)
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .cornerRadius(12)
            }
            .padding(.horizontal, 40)
            .padding(.top, 10)
        }
    }
    
    var body: some View {
        NavigationStack {
            Group {
                if isIPad {
                    iPadLayout
                } else {
                    iPhoneLayout
                }
            }
            .navigationTitle("app.title".localized)
            .navigationBarTitleDisplayMode(.large)
            .centeredLargeTitle()
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button(action: {
                        showSmartSurprise = true
                    }) {
                        Image(systemName: "dice.fill")
                            .foregroundColor(.primary)
                    }
                    .accessibilityIdentifier("home-surprise-button")

                    Button(action: {
                        showFilterSheet = true
                    }) {
                        Image(systemName: "slider.horizontal.3")
                            .foregroundColor(.primary)
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { showTripPlanner = true } label: { Image(systemName: "figure.walk") }
                        .accessibilityLabel("Plan a walk")
                        .accessibilityIdentifier("home-trip-planner-button")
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
            .fullScreenCover(isPresented: $showSurpriseMeLoading) {
                SurpriseMeOverlay(
                    showNoLocationsMessage: showNoLocationsMessage,
                    onDismiss: {
                        showSurpriseMeLoading = false
                        showNoLocationsMessage = false
                    }
                )
            }
            .sheet(isPresented: $showSmartSurprise) {
                SmartSurpriseSheet(locationManager: locationManager) { selectedLocation = $0 }
            }
            .sheet(isPresented: $showTripPlanner) {
                TripPlannerView(locationManager: locationManager) { selectedLocation = $0 }
            }
            .sheet(isPresented: $showFilterSheet) {
                FilterBottomSheet(
                    sortOption: $sortOption,
                    areaFilter: $areaFilter,
                    selectedAmenityFilters: $selectedAmenityFilters,
                    visitedFilter: $visitedFilter,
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
        
        // Match Android: 1s before "no open" message; 3–5s random delay before picking a location
        if openLocations.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                showNoLocationsMessage = true
            }
        } else {
            let delay = Double.random(in: 3.0...5.0)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                let randomLocation = openLocations.randomElement()!
                showSurpriseMeLoading = false
                // Let the full-screen cover dismiss before pushing location detail.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    selectedLocation = randomLocation
                }
            }
        }
    }
}

struct FilterBottomSheet: View {
    @Binding var sortOption: SortOption
    @Binding var areaFilter: AreaFilter
    @Binding var selectedAmenityFilters: Set<AmenityListFilterOption>
    @Binding var visitedFilter: VisitedFilter
    @Binding var showOpenNowOnly: Bool
    @Binding var show24HoursOnly: Bool
    @ObservedObject var locationManager: LocationManager
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            Form {
                // Sort Section
                Section(header: Text("filter.sort_by".localized)) {
                    ForEach(SortOption.allCases, id: \.self) { option in
                        Button(action: {
                            sortOption = option
                        }) {
                            HStack {
                                Text(option.localizedTitle)
                                    .foregroundColor(.primary)
                                Spacer()
                                if sortOption == option {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                    
                    // Show note if distance sorting but no location
                    if sortOption == .distance && locationManager.location == nil {
                        HStack {
                            Image(systemName: "info.circle")
                                .foregroundColor(.orange)
                            Text("filter.location_permission_needed".localized)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.top, 4)
                    }
                }
                
                // Area Filter Section
                Section(header: Text("filter.area".localized)) {
                    ForEach(AreaFilter.allCases, id: \.self) { area in
                        Button(action: {
                            areaFilter = area
                        }) {
                            HStack {
                                Text(area.localizedTitle)
                                    .foregroundColor(.primary)
                                Spacer()
                                if areaFilter == area {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
                
                // Amenities (multi-select, AND)
                Section(header: Text("filter.amenities".localized)) {
                    ForEach(AmenityListFilterOption.allCases, id: \.self) { option in
                        let isSelected = selectedAmenityFilters.contains(option)
                        Button(action: {
                            var next = selectedAmenityFilters
                            if next.contains(option) {
                                next.remove(option)
                            } else {
                                next.insert(option)
                            }
                            selectedAmenityFilters = next
                        }) {
                            HStack {
                                Image(systemName: option.systemImageName)
                                    .foregroundStyle(isSelected ? Color.blue : Color.primary)
                                    .frame(width: 24)
                                Text(option.localizedTitle)
                                    .foregroundStyle(isSelected ? Color.blue : Color.primary)
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.blue)
                                }
                            }
                        }
                    }
                }
                
                // Visited Filter Section
                Section(header: Text("filter.visited_status".localized)) {
                    ForEach(VisitedFilter.allCases, id: \.self) { filter in
                        Button(action: {
                            visitedFilter = filter
                        }) {
                            HStack {
                                Text(filter.localizedTitle)
                                    .foregroundColor(.primary)
                                Spacer()
                                if visitedFilter == filter {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
                
                // Availability Filter Section
                Section(header: Text("filter.availability".localized)) {
                    Toggle(isOn: $showOpenNowOnly) {
                        HStack {
                            Image(systemName: "clock.fill")
                                .foregroundColor(.blue)
                            Text("filter.show_open_now".localized)
                        }
                    }
                    
                    Toggle(isOn: $show24HoursOnly) {
                        HStack {
                            Image(systemName: "clock.badge.fill")
                                .foregroundColor(.blue)
                            Text("Open 24/7")
                        }
                    }
                }
            }
            .listSectionSpacing(.compact)
            .contentMargins(.vertical, 4, for: .scrollContent)
            .navigationTitle("filter.title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityLabel(Text("button.done".localized))
                }
            }
        }
        .presentationDetents([.fraction(0.8), .large])
        .presentationDragIndicator(.visible)
    }
}

// Map Filter Bottom Sheet
struct MapFilterBottomSheet: View {
    @Binding var neighborhoodFilter: AreaFilter
    @Binding var selectedAmenityFilters: Set<AmenityListFilterOption>
    @Binding var hasArtFilter: Bool
    @Binding var hasAccessibilityFilter: Bool
    @Binding var isOpenNowFilter: Bool
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            Form {
                // Neighborhood Filter Section
                Section(header: Text("filter.area".localized)) {
                    ForEach(AreaFilter.allCases, id: \.self) { area in
                        Button(action: {
                            neighborhoodFilter = area
                        }) {
                            HStack {
                                Text(area.localizedTitle)
                                    .foregroundColor(.primary)
                                Spacer()
                                if neighborhoodFilter == area {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
                
                Section(header: Text("filter.amenities".localized)) {
                    ForEach(AmenityListFilterOption.allCases, id: \.self) { option in
                        let isSelected = selectedAmenityFilters.contains(option)
                        Button(action: {
                            var next = selectedAmenityFilters
                            if next.contains(option) {
                                next.remove(option)
                            } else {
                                next.insert(option)
                            }
                            selectedAmenityFilters = next
                        }) {
                            HStack {
                                Image(systemName: option.systemImageName)
                                    .foregroundStyle(isSelected ? Color.blue : Color.primary)
                                    .frame(width: 24)
                                Text(option.localizedTitle)
                                    .foregroundStyle(isSelected ? Color.blue : Color.primary)
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.blue)
                                }
                            }
                        }
                    }
                }
                
                // Types Section
                Section(header: Text("filter.types".localized)) {
                    Toggle(isOn: $hasArtFilter) {
                        HStack {
                            Image(systemName: "paintbrush.fill")
                                .foregroundColor(.purple)
                            Text("amenity.art".localized)
                        }
                    }
                    
                    Toggle(isOn: $hasAccessibilityFilter) {
                        HStack {
                            Image(systemName: "figure.roll")
                                .foregroundColor(.purple)
                            Text("detail.accessible".localized)
                        }
                    }
                }
                
                // Open Now Section
                Section(header: Text("filter.availability_label".localized)) {
                    Toggle(isOn: $isOpenNowFilter) {
                        HStack {
                            Image(systemName: "clock.fill")
                                .foregroundColor(.blue)
                            Text("filter.open_now_label".localized)
                        }
                    }
                }
            }
            .listSectionSpacing(.compact)
            .contentMargins(.vertical, 4, for: .scrollContent)
            .navigationTitle("filter.title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityLabel(Text("button.done".localized))
                }
            }
        }
        .presentationDetents([.fraction(0.8), .large])
        .presentationDragIndicator(.visible)
    }
}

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

// Extension to round specific corners
// Review Details Sheet
struct ReviewDetailsSheet: View {
    let rating: Double
    let reviewCount: Int
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                // Large rating display
                VStack(spacing: 12) {
                    HStack(spacing: 8) {
                        Text(String(format: "%.1f", rating))
                            .font(.system(size: 48, weight: .bold))
                            .foregroundColor(.primary)
                        
                        Image(systemName: "star.fill")
                            .font(.system(size: 32))
                            .foregroundColor(.yellow)
                    }
                    
                    // Star rating
                    HStack(spacing: 4) {
                        ForEach(0..<5) { index in
                            let starValue = Double(index) + 1.0
                            if starValue <= rating {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 24))
                                    .foregroundColor(.yellow)
                            } else if starValue - 0.5 <= rating {
                                Image(systemName: "star.lefthalf.fill")
                                    .font(.system(size: 24))
                                    .foregroundColor(.yellow)
                            } else {
                                Image(systemName: "star")
                                    .font(.system(size: 24))
                                    .foregroundColor(.yellow.opacity(0.3))
                            }
                        }
                    }
                }
                .padding(.top, 4)
                
                // Review count
                Text("detail.reviews_count".localized(with: reviewCount))
                    .font(.title2)
                    .foregroundColor(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
            .navigationTitle("detail.rating_reviews".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("button.done".localized) {
                        dismiss()
                    }
                }
            }
        }
        .presentationFittedSizingIfAvailable()
        .presentationDragIndicator(.visible)
    }
}

extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
}

struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity
    var corners: UIRectCorner = .allCorners

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

/// SF Symbol for a single amenity token on the location detail screen (icon above localized label).
func localizedDetailAmenityTitle(_ amenity: String) -> String {
    let key = "amenity.\(amenity.lowercased().replacingOccurrences(of: " ", with: "_"))"
    let bundle = LanguageManager.shared.bundle
    let localized = NSLocalizedString(key, bundle: bundle, comment: "")
    return localized == key ? amenity : localized
}

func detailAmenitySystemImage(for rawAmenity: String) -> String {
    let t = rawAmenity.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    if t.contains("wi-fi") || t.contains("wifi") { return "wifi" }
    if t.contains("greenhouse") { return "house.fill" }
    if t == "indoor" || (t.contains("indoor") && !t.contains("outdoor")) { return "house.fill" }
    if t.contains("dog"), t.contains("park") { return "pawprint.fill" }
    if t.contains("seat") || t.contains("bench") { return "chair.fill" }
    if t.contains("art") { return "paintpalette.fill" }
    if t.contains("walkway") { return "figure.walk" }
    if t.contains("terrace") || t.contains("plaza") || t.contains("garden") || t.contains("atrium") { return "tree.fill" }
    if t == "park" || t.hasSuffix(" park") { return "tree.fill" }
    if t.contains("kid") || t.contains("child") || t.contains("good for") { return "figure.and.child.holdinghands" }
    if t.contains("light") { return "lightbulb.fill" }
    if t.contains("water") { return "drop.fill" }
    if t.contains("trash") { return "trash.fill" }
    return "leaf.fill"
}

private struct DetailAmenityIconColumn: View {
    let systemImage: String
    let title: String
    
    var body: some View {
        VStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(.primary)
                .frame(height: 40)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: 68, idealWidth: 82, maxWidth: 100)
        }
        .accessibilityElement(children: .combine)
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
    @State private var showReportSheet = false
    @State private var showReportSuccessAlert = false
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
        self._currentLocation = State(initialValue: LocationOverrides.resolved(bundled))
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
                        // Name with rating
                        HStack(alignment: .center, spacing: 12) {
                            Text(location.localizedName)
                                .font(.system(size: 28, weight: .bold))
                                .background(
                                    GeometryReader { titleGeo in
                                        // Track the bottom of the title in screen coordinates so we can
                                        // reveal the inline nav-bar title exactly when it scrolls past.
                                        Color.clear.preference(
                                            key: LocationDetailTitleOffsetKey.self,
                                            value: titleGeo.frame(in: .global).maxY
                                        )
                                    }
                                )
                            
                            Spacer()
                            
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
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, -8)

                        // Address, status, and access notes grouped tightly under the title
                        VStack(alignment: .leading, spacing: 6) {
                            Text(location.address)
                                .font(.subheadline)
                                .foregroundColor(.secondary)

                            // Status Indicator (green if open/24/7, red if closed)
                            HStack(spacing: 6) {
                                Image(systemName: "clock.fill")
                                    .font(.subheadline)
                                    .foregroundColor(isStatusOpen ? .green : .red)
                                Text(statusText)
                                    .font(.subheadline)
                                    .foregroundColor(isStatusOpen ? .green : .red)
                            }

                            if let notes = LocationOverrides.override(for: location.name)?.accessNotesOverride {
                                Label(notes, systemImage: "door.left.hand.open")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }

                            VerificationLabel(location: location)
                        }
                        .padding(.horizontal, 20)

                        // Favorite and Mark Visited buttons
                        HStack(spacing: 12) {
                            Button(action: {
                                withAnimation {
                                    favoritesManager.toggleFavorite(location)
                                }
                            }) {
                                Label("action.favorite".localized, systemImage: favoritesManager.isFavorite(location) ? "heart.fill" : "heart")
                            }
                            .buttonStyle(NativeButtonStyle(
                                isActive: favoritesManager.isFavorite(location),
                                activeColor: .red
                            ))
                            
                            Button(action: {
                                withAnimation {
                                    visitedManager.toggleVisited(location)
                                }
                            }) {
                                Label(visitedManager.isVisited(location) ? "action.visited".localized : "action.mark_visited".localized, systemImage: visitedManager.isVisited(location) ? "checkmark.circle.fill" : "checkmark.circle")
                            }
                            .buttonStyle(NativeButtonStyle(
                                isActive: visitedManager.isVisited(location),
                                activeColor: .green
                            ))
                        }
                        .padding(.horizontal, 20)

                        AddToCollectionMenu(location: location)
                            .padding(.horizontal, 20)
                        
                        Divider()
                            .padding(.horizontal, 20)
                        
                        // About Section
                        let descriptionToShow = !location.localizedDescription.isEmpty ? location.localizedDescription : (location.fullDescription ?? location.description)
                        if !descriptionToShow.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("detail.about_space".localized)
                                    .font(.headline)
                                    .padding(.horizontal, 20)
                                
                                Text(descriptionToShow)
                                    .font(.body)
                                    .padding(.horizontal, 20)
                            }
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
                                Text("detail.amenities".localized)
                                    .font(.headline)
                                    .padding(.horizontal, 20)
                                
                                // Amenities: large icon with label below (no chip backgrounds)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(alignment: .top, spacing: 12) {
                                        if let localizedType = location.localizedType, !localizedType.isEmpty {
                                            DetailAmenityIconColumn(systemImage: "square.grid.2x2", title: localizedType)
                                        }
                                        
                                        if let amenities = location.amenities, !amenities.isEmpty {
                                            ForEach(amenities.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }, id: \.self) { amenity in
                                                DetailAmenityIconColumn(
                                                    systemImage: detailAmenitySystemImage(for: String(amenity)),
                                                    title: localizedDetailAmenityTitle(String(amenity))
                                                )
                                            }
                                        }
                                        
                                        if let foodService = location.foodService, !foodService.isEmpty && foodService.lowercased() != "no" {
                                            DetailAmenityIconColumn(systemImage: "fork.knife", title: "detail.food_service".localized)
                                        }
                                        
                                        if let restrooms = location.restrooms, !restrooms.isEmpty && restrooms.lowercased() != "no" {
                                            DetailAmenityIconColumn(systemImage: "toilet.fill", title: "detail.restrooms".localized)
                                        }
                                        
                                        if let accessibility = location.accessibility, !accessibility.isEmpty {
                                            DetailAmenityIconColumn(systemImage: "figure.roll", title: "detail.accessible".localized)
                                        }
                                    }
                                    .padding(.horizontal, 20)
                                }
                            }
                            .padding(.vertical, 8)
                            
                            Divider()
                                .padding(.horizontal, 20)
                        }
                        
                        // Hours Section (at bottom)
                        if !effectiveHours.isEmpty {
                            VStack(alignment: .leading, spacing: 0) {
                                if is24Hours {
                                    // Non-clickable 24/7 hours
                                    VStack(alignment: .leading, spacing: 12) {
                                        Text("detail.hours".localized)
                                            .font(.headline)
                                            .padding(.horizontal, 20)
                                        
                                        Text(localizeHours(effectiveHours))
                                            .font(.body)
                                            .padding(.horizontal, 20)
                                    }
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
                                                Text("detail.hours".localized)
                                                    .font(.headline)
                                                    .foregroundColor(.primary)
                                                
                                                Spacer()
                                                
                                                Image(systemName: isHoursExpanded ? "chevron.up" : "chevron.down")
                                                    .font(.caption)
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
                                                            .foregroundColor(isCurrentDay ? .primary : .primary)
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
                                                .font(.body)
                                                .foregroundColor(.secondary)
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
                                Text("detail.location".localized)
                                    .font(.headline)
                                    .padding(.horizontal, 20)
                                    .padding(.top, 8)
                                
                                LocationDetailMapView(
                                    latitude: latitude,
                                    longitude: longitude,
                                    name: location.localizedName
                                )
                                .frame(height: 250)
                                .cornerRadius(12)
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
                    HStack {
                        Image(systemName: "location.fill")
                        Text("button.directions".localized)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(12)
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
                    Button(action: { showReportSheet = true }) {
                        Image(systemName: "flag")
                            .foregroundStyle(.primary)
                    }
                    .tint(.primary)
                    .accessibilityLabel("report.button.accessibility".localized)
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
            if let rating = location.rating, let reviewCount = location.reviewCount {
                ReviewDetailsSheet(rating: rating, reviewCount: reviewCount)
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
        .alert("report.success.title".localized, isPresented: $showReportSuccessAlert) {
            Button("button.ok".localized, role: .cancel) { }
        } message: {
            Text("report.success.message".localized)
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

// Location Detail Map View - Shows a single location on a map
struct LocationDetailMapView: View {
    let latitude: Double
    let longitude: Double
    let name: String
    
    @State private var cameraPosition: MapCameraPosition
    
    init(latitude: Double, longitude: Double, name: String) {
        self.latitude = latitude
        self.longitude = longitude
        self.name = name
        
        // Initialize camera position zoomed in on the location
        let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        let region = MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005) // Zoomed in view
        )
        _cameraPosition = State(initialValue: .region(region))
    }
    
    var body: some View {
        Map(position: $cameraPosition) {
            Annotation(name, coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude)) {
                Image(systemName: "mappin.circle.fill")
                    .font(.system(size: 40))
                    .foregroundColor(.red)
                    .background(
                        Circle()
                            .fill(Color.white)
                            .frame(width: 32, height: 32)
                    )
                    .shadow(radius: 3)
            }
        }
        .mapStyle(.standard)
        .mapControls {
            MapCompass()
            MapUserLocationButton()
        }
    }
}

// Typewriter Text View
struct TypewriterText: View {
    let fullText: String
    @Binding var displayedText: String
    @Binding var isTyping: Bool
    let onComplete: () -> Void
    
    @State private var currentIndex = 0
    @State private var timer: Timer?
    
    var body: some View {
        Text(displayedText)
            .font(.system(size: 28, weight: .semibold))
            .lineSpacing(8)
            .multilineTextAlignment(.center)
            .onAppear {
                startTyping()
            }
            .onDisappear {
                timer?.invalidate()
            }
    }
    
    private func startTyping() {
        // Cancel any existing timers
        timer?.invalidate()
        
        displayedText = ""
        currentIndex = 0
        isTyping = true
        
        // Small delay to ensure state is reset
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.timer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { _ in
                if self.currentIndex < self.fullText.count {
                    let index = self.fullText.index(self.fullText.startIndex, offsetBy: self.currentIndex)
                    self.displayedText = String(self.fullText[..<self.fullText.index(after: index)])
                    self.currentIndex += 1
                    
                    // Haptic feedback on every 3rd character to avoid being too intense
                    if self.currentIndex % 3 == 0 {
                        let generator = UIImpactFeedbackGenerator(style: .light)
                        generator.prepare()
                        generator.impactOccurred()
                    }
                } else {
                    // Stop everything immediately when typing finishes
                    self.timer?.invalidate()
                    self.isTyping = false
                    self.onComplete()
                }
            }
        }
    }
}

// Confetti View
struct ConfettiView: View {
    @State private var confettiPieces: [ConfettiPiece] = []
    let colors: [Color] = [
        Color(red: 1.0, green: 0.42, blue: 0.42), // #FF6B6B
        Color(red: 0.31, green: 0.80, blue: 0.77), // #4ECDC4
        Color(red: 0.27, green: 0.72, blue: 0.82), // #45B7D1
        Color(red: 0.59, green: 0.81, blue: 0.71), // #96CEB4
        Color(red: 1.0, green: 0.92, blue: 0.65)  // #FFEAA7
    ]
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(confettiPieces) { piece in
                    Rectangle()
                        .fill(piece.color)
                        .frame(width: 10, height: 10)
                        .position(x: piece.x, y: piece.y)
                        .rotationEffect(.degrees(piece.rotation))
                }
            }
            .onAppear {
                createConfetti(screenWidth: geometry.size.width, screenHeight: geometry.size.height)
            }
        }
    }
    
    private func createConfetti(screenWidth: Double, screenHeight: Double) {
        confettiPieces = (0..<20).map { index in
            let randomX = Double.random(in: 0...screenWidth)
            let randomColor = colors.randomElement() ?? .blue
            let randomRotation = Double.random(in: 0...360)
            let randomDuration = Double.random(in: 1.5...2.5)
            
            return ConfettiPiece(
                id: UUID(),
                x: randomX,
                y: -20,
                targetY: screenHeight + 100,
                color: randomColor,
                rotation: randomRotation,
                targetRotation: randomRotation + Double.random(in: 360...720),
                duration: randomDuration
            )
        }
        
        // Animate each piece individually
        for i in confettiPieces.indices {
            withAnimation(.linear(duration: confettiPieces[i].duration)) {
                confettiPieces[i].y = confettiPieces[i].targetY
                confettiPieces[i].rotation = confettiPieces[i].targetRotation
            }
        }
    }
}

struct ConfettiPiece: Identifiable {
    let id: UUID
    var x: Double
    var y: Double
    let targetY: Double
    let color: Color
    var rotation: Double
    let targetRotation: Double
    let duration: Double
}

// Progress Bar
struct OnboardingProgressBar: View {
    let progress: Double // 0.0 to 1.0
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Only show background if there's progress
                if progress > 0 {
                    Rectangle()
                        .fill(Color(.systemGray5).opacity(0.3))
                        .frame(height: 4)
                        .cornerRadius(2)
                    
                    Rectangle()
                        .fill(Color.accentColor)
                        .frame(width: geometry.size.width * progress, height: 4)
                        .cornerRadius(2)
                        .animation(.easeInOut(duration: 0.3), value: progress)
                }
            }
        }
        .frame(width: 120, height: 4)
    }
}

// Onboarding View
struct OnboardingView: View {
    /// Use `ObservedObject` for shared singletons so SwiftUI reliably refreshes when auth completes from the full-screen auth flow.
    @ObservedObject private var onboardingManager = OnboardingManager.shared
    @ObservedObject private var authManager = AuthManager.shared

    @State private var backgroundImage: UIImage?
    @State private var selectedURL: URL?
    @State private var showAuthSheet = false
    @State private var authSheetEntry: AuthFlowSheet.Entry = .signUp
    /// Fixed width for welcome “Create an account” / “Skip” (not full screen width).
    private let welcomeActionButtonWidth: CGFloat = 260

    var body: some View {
        ZStack {
            if let backgroundImage = backgroundImage {
                Image(uiImage: backgroundImage)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .overlay(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color.black.opacity(0.3),
                                Color.black.opacity(0.1)
                            ]),
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            } else {
                Color.black
                    .ignoresSafeArea()
            }

            VStack(spacing: 0) {
                // Title + subtitle (match Android: system sans 40pt bold / 17pt body)
                VStack(spacing: 16) {
                    Text("app.title".localized)
                        .font(.system(size: 40, weight: .bold))
                        .foregroundColor(.white)
                        .shadow(color: Color.black.opacity(0.5), radius: 10, x: 0, y: 5)

                    Text("onboarding.subtitle".localized)
                        .font(.system(size: 17, weight: .regular))
                        .foregroundColor(.white.opacity(0.95))
                        .multilineTextAlignment(.center)
                        .shadow(color: Color.black.opacity(0.3), radius: 5, x: 0, y: 2)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 32)
                .padding(.top, 24)

                Spacer()

                // Bottom section with login text and buttons
                VStack(spacing: 16) {
                    Text("onboarding.login_prompt".localized)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundColor(.white.opacity(0.9))
                        .multilineTextAlignment(.center)
                        .shadow(color: Color.black.opacity(0.3), radius: 5, x: 0, y: 2)

                    // Create account + Skip (fixed width, centered — not full-bleed)
                    HStack {
                        Spacer(minLength: 0)
                        VStack(spacing: 12) {
                            Button {
                                authSheetEntry = .signUp
                                showAuthSheet = true
                            } label: {
                                Text("auth.create_account".localized)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(width: welcomeActionButtonWidth, height: 48)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(Color.accentColor.opacity(0.95))
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(authManager.isLoading)
                            .opacity(authManager.isLoading ? 0.6 : 1.0)

                            Button(action: {
                                completeOnboarding()
                            }) {
                                Text("button.skip".localized)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.white.opacity(0.9))
                                    .frame(width: welcomeActionButtonWidth, height: 44)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(Color.black.opacity(0.4))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 8)
                                                    .stroke(Color.white.opacity(0.2), lineWidth: 1)
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(authManager.isLoading)
                            .opacity(authManager.isLoading ? 0.6 : 1.0)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)

                    HStack(spacing: 8) {
                        Button {
                            openURL(LegalWebURLs.privacy, selectedURL: $selectedURL)
                        } label: {
                            Text("button.privacy_policy".localized)
                                .font(.system(size: 12, weight: .regular))
                                .foregroundColor(.white.opacity(0.8))
                                .underline()
                        }

                        Text("•")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.8))

                        Button {
                            openURL(LegalWebURLs.terms, selectedURL: $selectedURL)
                        } label: {
                            Text("button.terms_conditions".localized)
                                .font(.system(size: 12, weight: .regular))
                                .foregroundColor(.white.opacity(0.8))
                                .underline()
                        }
                    }
                    .padding(.top, 8)

                    // Disclaimer: independent app, not a government / City of San Francisco product.
                    Text("welcome.not_affiliated".localized)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(.white.opacity(0.65))
                        .multilineTextAlignment(.center)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 6)
                        .padding(.horizontal, 24)
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 50)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .inAppSafariSheet(url: $selectedURL)
        .fullScreenCover(isPresented: $showAuthSheet) {
            AuthFlowSheet(entry: authSheetEntry)
        }
        .onAppear {
            loadBackgroundImage()

            // Already signed in (e.g. returning user) but onboarding flag still false — don’t trap them on welcome.
            if authManager.isAuthenticated {
                completeOnboarding()
            }
        }
        .onChange(of: authManager.isAuthenticated) { _, newValue in
            if newValue {
                showAuthSheet = false
                completeOnboarding()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("AuthStateChanged"))) { _ in
            if authManager.isAuthenticated {
                showAuthSheet = false
                completeOnboarding()
            }
        }
    }
    
    private func loadBackgroundImage() {
        let base = "golden-gate-bridge"
        let extensions = ["avif", "jpeg"]
        for ext in extensions {
            if let path = Bundle.main.path(forResource: base, ofType: ext, inDirectory: "assets"),
               let img = UIImage(contentsOfFile: path) {
                backgroundImage = img
                return
            }
            if let path = Bundle.main.path(forResource: base, ofType: ext),
               let img = UIImage(contentsOfFile: path) {
                backgroundImage = img
                return
            }
            if let url = Bundle.main.url(forResource: base, withExtension: ext, subdirectory: "assets"),
               let data = try? Data(contentsOf: url),
               let img = UIImage(data: data) {
                backgroundImage = img
                return
            }
            if let url = Bundle.main.url(forResource: base, withExtension: ext),
               let data = try? Data(contentsOf: url),
               let img = UIImage(data: data) {
                backgroundImage = img
                return
            }
        }
    }
    
    
    private func completeOnboarding() {
        withAnimation(.easeOut(duration: 0.5)) {
            onboardingManager.completeOnboarding()
        }
    }
}

// Recommended Permissions Modal
struct RecommendedPermissionsModal: View {
    @Binding var locationPermissionGranted: Bool
    @Binding var notificationPermissionGranted: Bool
    @ObservedObject var locationManager: LocationManager
    let onDismiss: () -> Void
    let onSkip: () -> Void
    let onComplete: () -> Void
    @StateObject private var notificationManager = NotificationManager.shared
    @State private var allEnabled = false
    
    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 8) {
                        Text("notification.recommended_message".localized)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets(top: 20, leading: 20, bottom: 20, trailing: 20))
                }
                
                Section {
                    PermissionRow(
                        icon: "location.fill",
                        iconColor: .blue,
                        title: "notification.location.title".localized,
                        description: "notification.location.description".localized,
                        isEnabled: locationPermissionGranted,
                        onEnable: {
                            // Check current status first
                            let currentStatus = locationManager.authorizationStatus
                            
                            // Only request if not determined
                            if currentStatus == .notDetermined {
                                locationManager.requestLocationPermission()
                                // The onChange observer will update locationPermissionGranted when status changes
                            } else if currentStatus == .authorizedWhenInUse || currentStatus == .authorizedAlways {
                                // Already authorized
                                locationPermissionGranted = true
                                checkAllEnabled()
                            }
                            // If denied/restricted, user needs to go to Settings
                        }
                    )
                    
                    PermissionRow(
                        icon: "bell.fill",
                        iconColor: .orange,
                        title: "notification.notifications.title".localized,
                        description: "notification.notifications.description".localized,
                        isEnabled: notificationPermissionGranted,
                        onEnable: {
                            // Store previous status before requesting
                            let _ = notificationPermissionGranted
                            
                            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
                                DispatchQueue.main.async {
                                    // Don't show alerts during onboarding
                                    // Don't send notifications during onboarding
                                    
                                    notificationPermissionGranted = granted
                                    if granted {
                                        // Register for remote notifications to get device token
                                        UIApplication.shared.registerForRemoteNotifications()
                                    }
                                    checkAllEnabled()
                                }
                            }
                        }
                    )
                }
                
                if allEnabled {
                    VStack(spacing: 8) {
                        Text("notification.all_enabled".localized)
                            .font(.headline)
                            .foregroundColor(.primary)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 8, trailing: 16))
                    .listRowBackground(Color.clear)
                    
                    Button(action: onComplete) {
                        HStack {
                            Spacer()
                            Text("button.get_started".localized)
                                .fontWeight(.semibold)
                            Spacer()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .listRowBackground(Color.clear)
                }
                
                Section {
                    Button(action: onSkip) {
                        HStack {
                            Spacer()
                            Text("notification.skip_for_now".localized)
                            Spacer()
                        }
                    }
                    .foregroundColor(.secondary)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text("notification.recommended_permissions".localized)
                            .font(.headline)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("button.done".localized) {
                        onDismiss()
                    }
                }
            }
        }
        .onAppear {
            // Update locationPermissionGranted based on current status
            let currentStatus = locationManager.authorizationStatus
            locationPermissionGranted = currentStatus == .authorizedWhenInUse || currentStatus == .authorizedAlways
            checkAllEnabled()
        }
        .onChange(of: locationManager.authorizationStatus) { _, newStatus in
            let isAuthorized = newStatus == .authorizedWhenInUse || newStatus == .authorizedAlways
            if locationPermissionGranted != isAuthorized {
                locationPermissionGranted = isAuthorized
            }
            checkAllEnabled()
        }
        .onChange(of: locationPermissionGranted) { _, _ in
            checkAllEnabled()
        }
        .onChange(of: notificationPermissionGranted) { _, _ in
            checkAllEnabled()
        }
        .alert("alert.notifications.disabled.title".localized, isPresented: $notificationManager.showDisabledAlert) {
            Button("button.done".localized, role: .cancel) { }
        } message: {
            Text("alert.notifications.disabled_title".localized)
        }
    }
    
    private func checkAllEnabled() {
        allEnabled = locationPermissionGranted && notificationPermissionGranted
    }
}

struct PermissionRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let description: String
    let isEnabled: Bool
    let onEnable: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundColor(iconColor)
                .frame(width: 32, height: 32)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.body)
                    .foregroundColor(.primary)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            if isEnabled {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                    .font(.system(size: 22))
            } else {
                Button(action: onEnable) {
                    Text("button.enable".localized)
                        .font(.subheadline)
                        .fontWeight(.medium)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(.vertical, 4)
    }
}

// Tab Identifiers
enum TabValue: Int, AnimatedTabSelectionProtocol {
    case home = 0
    case map = 1
    case favorites = 2
    case settings = 3
    case search = 4
    case debug = 5
    
    var symbolImage: String {
        switch self {
        case .home: return "house.fill"
        case .map: return "map.fill"
        case .favorites: return "heart.fill"
        case .settings: return "gearshape.fill"
        case .search: return "magnifyingglass"
        case .debug: return "wrench.and.screwdriver.fill"
        }
    }
    
    var title: String {
        switch self {
        case .home: return "tab.home".localized
        case .map: return "tab.map".localized
        case .favorites: return "tab.favorites".localized
        case .settings: return "tab.settings".localized
        case .search: return "tab.search".localized
        case .debug: return "Debug"
        }
    }
}

// Search View with searchable modifier
struct SearchView: View {
    @Binding var searchText: String
    @Binding var isSearchFocused: Bool
    @State private var selectedLocation: POPOSLocation?
    @StateObject private var locationManager = LocationManager()
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    
    var allLocations: [POPOSLocation] {
        _ = overrideManager.lastUpdated
        return LocationOverrides.publicCatalog()
    }
    
    // Check if device is iPad
    private var isIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }
    
    var filteredLocations: [POPOSLocation] {
        if searchText.isEmpty {
            return allLocations
        } else {
            return allLocations.filter { location in
                location.localizedName.localizedCaseInsensitiveContains(searchText) ||
                location.name.localizedCaseInsensitiveContains(searchText) ||
                location.address.localizedCaseInsensitiveContains(searchText) ||
                location.description.localizedCaseInsensitiveContains(searchText) ||
                location.hours.localizedCaseInsensitiveContains(searchText)
            }
        }
    }
    
    // iPad layout with 2-column grid
    private var iPadLayout: some View {
        ScrollView {
            VStack(spacing: 16) {
                if filteredLocations.isEmpty && !searchText.isEmpty {
                    // Empty state for search
                    ContentUnavailableView.search(text: searchText)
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
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
            }
        }
        .scrollContentBackground(.hidden)
    }
    
    // iPhone layout with List
    private var iPhoneLayout: some View {
        List {
            if filteredLocations.isEmpty && !searchText.isEmpty {
                Section {
                    ContentUnavailableView.search(text: searchText)
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                        .listRowBackground(Color.clear)
                }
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
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }
    
    var body: some View {
        NavigationStack {
            Group {
                if isIPad {
                    iPadLayout
                } else {
                    iPhoneLayout
                }
            }
            .navigationTitle("nav.search".localized)
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $searchText, isPresented: $isSearchFocused)
            .navigationDestination(isPresented: Binding(
                get: { selectedLocation != nil },
                set: { 
                    if !$0 { 
                        selectedLocation = nil
                        // Show tab bar when leaving overlay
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
        }
    }
}

// Floating Sprite Button Component
struct FloatingSpriteButton: View {
    var action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Image(systemName: "sparkles")
                .font(.title2)
                .padding(15)
                .background(.regularMaterial)
                .clipShape(Circle())
                .shadow(radius: 6, x: 0, y: 4)
        }
        .padding(.bottom, 10)
    }
}

// Main Tab View
struct MainTabView: View {
    @StateObject private var themeManager = ThemeManager.shared
    @ObservedObject private var languageManager = LanguageManager.shared
    @State private var selectedTab: TabValue = .home
    @State private var searchText: String = ""
    @State private var isSearchFocused: Bool = false
    @State private var updateAppInfo: VersionCheckManager.ReturnResult?
    @State private var forcedAppUpdate: Bool = false
    /// App Store / update link shown in `SFSafariViewController` (presented from tab root so it survives dismissing the update sheet).
    @State private var appUpdateSafariURL: URL?
    @EnvironmentObject var urlHandler: WidgetURLHandler
    @State private var locationToOpen: POPOSLocation?
    @State private var languageRefreshID = UUID()
    @State private var showFeedbackForm = false
    @AppStorage("tabBarHapticsEnabled") private var tabBarHapticsEnabled: Bool = true
    @ObservedObject private var authManager = AuthManager.shared
    @State private var showSessionInvalidationToast = false
    @State private var showWhatsNew = false
    
    init() {
        // Configure tab bar appearance
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor.systemBackground
        
        UITabBar.appearance().standardAppearance = appearance
        if #available(iOS 15.0, *) {
            UITabBar.appearance().scrollEdgeAppearance = appearance
        }
    }
    
    /// Binding that fires its setter on every tab press (even re-taps of the same tab),
    /// so we can detect tap-to-scroll-to-top — `.onChange` would only fire on a value change.
    private var tabSelectionBinding: Binding<TabValue> {
        Binding(
            get: { selectedTab },
            set: { newTab in
                let isReTap = (newTab == selectedTab)
                if isReTap {
                    // Native UITabBarController already scrolls topmost scroll views to top on
                    // re-tap (Favorites, Settings). Home wraps its List in modifiers that the
                    // system can't always reach, so post our own notification for it to handle.
                    if newTab == .home {
                        NotificationCenter.default.post(name: NSNotification.Name("ScrollToTop"), object: nil)
                    }
                } else {
                    selectedTab = newTab
                }
            }
        )
    }

    private var homeTabContent: some View {
        ContentView()
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("OpenLocationFromWidget"))) { notification in
                if let location = notification.object as? POPOSLocation {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        NotificationCenter.default.post(name: NSNotification.Name("SetSelectedLocation"), object: location)
                    }
                }
            }
    }

    var body: some View {
        Group {
            if #available(iOS 18.0, *) {
                AnimatedTabView(selection: tabSelectionBinding) {
                    Tab(TabValue.home.title, systemImage: TabValue.home.symbolImage, value: .home) {
                        homeTabContent
                    }

                    Tab(TabValue.map.title, systemImage: TabValue.map.symbolImage, value: .map) {
                        MapView()
                    }

                    Tab(TabValue.favorites.title, systemImage: TabValue.favorites.symbolImage, value: .favorites) {
                        SavedExplorationHub()
                    }

                    Tab(TabValue.settings.title, systemImage: TabValue.settings.symbolImage, value: .settings) {
                        SettingsView()
                    }

                    // Search Tab with role: .search for bottom bar integration
                    if #available(iOS 26.0, *) {
                        Tab(TabValue.search.title, systemImage: TabValue.search.symbolImage, value: .search, role: .search) {
                            SearchView(searchText: $searchText, isSearchFocused: $isSearchFocused)
                        }
                    } else {
                        Tab(TabValue.search.title, systemImage: TabValue.search.symbolImage, value: .search) {
                            SearchView(searchText: $searchText, isSearchFocused: $isSearchFocused)
                        }
                    }
                } effects: { tab in
                    switch tab {
                    case .home: [.bounce.up]
                    case .map: [.bounce.down]
                    case .favorites: [.pulse]
                    case .settings: [.rotate]
                    case .search: [.wiggle]
                    case .debug: [.pulse]
                    }
                }
            } else {
                TabView(selection: tabSelectionBinding) {
                    homeTabContent
                        .tabItem {
                            Label(TabValue.home.title, systemImage: TabValue.home.symbolImage)
                        }
                        .tag(TabValue.home)

                    MapView()
                        .tabItem {
                            Label(TabValue.map.title, systemImage: TabValue.map.symbolImage)
                        }
                        .tag(TabValue.map)

                    SavedExplorationHub()
                        .tabItem {
                            Label(TabValue.favorites.title, systemImage: TabValue.favorites.symbolImage)
                        }
                        .tag(TabValue.favorites)

                    SettingsView()
                        .tabItem {
                            Label(TabValue.settings.title, systemImage: TabValue.settings.symbolImage)
                        }
                        .tag(TabValue.settings)

                    SearchView(searchText: $searchText, isSearchFocused: $isSearchFocused)
                        .tabItem {
                            Label(TabValue.search.title, systemImage: TabValue.search.symbolImage)
                        }
                        .tag(TabValue.search)
                }
            }
        }
        .preferredColorScheme(themeManager.colorScheme)
        .id(languageRefreshID) // Force refresh when language changes
        .onAppear {
            themeManager.updateColorScheme()
            AuthManager.shared.validateSignedInAccount { _ in }
        }
        .onChange(of: authManager.sessionInvalidationMessage) { _, message in
            showSessionInvalidationToast = message != nil
        }
        .overlay(alignment: .bottom) {
            if showSessionInvalidationToast,
               let message = authManager.sessionInvalidationMessage {
                Text(message)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.85))
                    )
                    .padding(.bottom, 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                            withAnimation {
                                showSessionInvalidationToast = false
                                authManager.clearSessionInvalidationMessage()
                            }
                        }
                    }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showSessionInvalidationToast)
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("AppLanguageChanged"))) { _ in
            languageRefreshID = UUID()
        }
        .onReceive(NotificationCenter.default.publisher(for: .shortcutMap)) { _ in
            withAnimation {
                selectedTab = .map
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .shortcutFavorites)) { _ in
            withAnimation {
                selectedTab = .favorites
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .shortcutFeedback)) { _ in
            showFeedbackForm = true
        }
        .sheet(isPresented: $showFeedbackForm) {
            FeedbackFormView()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("SwitchToHomeTab"))) { _ in
            withAnimation {
                selectedTab = .home
            }
        }
        .onChange(of: urlHandler.shouldOpenMap) { _, shouldOpen in
            if shouldOpen {
                withAnimation {
                    selectedTab = .map
                }
                urlHandler.shouldOpenMap = false
            }
        }
        .onChange(of: urlHandler.shouldOpenFavorites) { _, shouldOpen in
            if shouldOpen {
                withAnimation {
                    selectedTab = .favorites
                }
                urlHandler.shouldOpenFavorites = false
            }
        }
        .onChange(of: urlHandler.locationIDToOpen) { _, locationID in
            if let locationID = locationID {
                // Find the location and open it
                if let location = LocationDataManager.shared.allLocations.first(where: { $0.id == locationID }),
                   !LocationOverrides.isHidden(location) {
                    locationToOpen = LocationOverrides.resolved(location)
                    // Switch to home tab to show the location
                    withAnimation {
                        selectedTab = .home
                    }
                    // Post notification to ContentView to open this location
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        NotificationCenter.default.post(name: NSNotification.Name("OpenLocationFromWidget"), object: location)
                    }
                }
                urlHandler.locationIDToOpen = nil
            }
        }
        .onChange(of: selectedTab) { oldTab, newTab in
            // Tab bar haptics: light tap on every tab switch when enabled in Settings
            if tabBarHapticsEnabled && oldTab != newTab {
                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.prepare()
                generator.impactOccurred()
            }
            // Open the search bar as soon as the search page is shown
            if newTab == .search {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    isSearchFocused = true
                }
            }
        }
        .sheet(item: $updateAppInfo) { info in
            AppUpdateView(appInfo: info, forcedUpdate: $forcedAppUpdate, safariURL: $appUpdateSafariURL)
        }
        .sheet(isPresented: $showWhatsNew, onDismiss: {
            WhatsNewPresentation.markShown()
        }) {
            WhatsNewSheet()
        }
        .inAppSafariSheet(url: $appUpdateSafariURL)
        .task {
            try? await Task.sleep(nanoseconds: 450_000_000)
            if WhatsNewPresentation.shouldShow {
                showWhatsNew = true
            }
        }
        .task {
            #if os(iOS)
            if let result = await VersionCheckManager.shared.checkIfAppUpdateAvailable() {
                updateAppInfo = result
                
                /// Use release notes to determine whether to show or not the update view with forced update or not!
                
                //                let notes = result.releaseNotes
                
                //                if notes.contains("!") {
                //                    /// Means Important Update
                //                    forcedAppUpdate = true
                //                    updateAppInfo = result
                //                } else if notes.contains("|") {
                //                    /// Means Optional Update
                //                    forcedAppUpdate = false
                //                    updateAppInfo = result
                //                } else {
                //                    /// Don't need to show the update Page
                //                }
            } else {
                print("No Updates Available!")
            }
            #endif
        }
    }
}

// Location Manager for user location
class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var location: CLLocation?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        authorizationStatus = manager.authorizationStatus
    }
    
    func requestLocationPermission() {
        manager.requestWhenInUseAuthorization()
    }
    
    func requestLocation() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            // Permission denied - user needs to enable in Settings
            break
        @unknown default:
            break
        }
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // Save location to UserDefaults for widget access
        if let location = locations.last {
            let lat = location.coordinate.latitude
            let lon = location.coordinate.longitude
            
            // Save to App Group first, then standard UserDefaults
            if let appGroupDefaults = UserDefaults(suiteName: "group.com.sfpopos.app") {
                appGroupDefaults.set(lat, forKey: "lastKnownLatitude")
                appGroupDefaults.set(lon, forKey: "lastKnownLongitude")
                appGroupDefaults.synchronize()
            }
            
            UserDefaults.standard.set(lat, forKey: "lastKnownLatitude")
            UserDefaults.standard.set(lon, forKey: "lastKnownLongitude")
            UserDefaults.standard.synchronize()
        }
        location = locations.first
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Silently handle location errors - don't spam console
        if let clError = error as? CLError {
            switch clError.code {
            case .denied:
                // Permission denied - expected, don't log
                break
            case .locationUnknown:
                // Location unknown - expected in simulator sometimes
                break
            default:
                // Other errors - only log if needed for debugging
                break
            }
        }
    }
}

// Map Annotation
struct LocationAnnotation: Identifiable {
    let location: POPOSLocation
    var id: UUID { location.id }
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: location.latitude ?? 37.7749,
            longitude: location.longitude ?? -122.4194
        )
    }
}

// Pulse ring behind the selected map pin (Kavsoft-style carousel map tutorial)
private struct MapCarouselPulseRingView: View {
    var tint: Color
    var size: CGFloat
    @State private var animate: [Bool] = [false, false, false]
    @State private var showView: Bool = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            if showView {
                ZStack {
                    ring(index: 0)
                    ring(index: 1)
                    ring(index: 2)
                }
            }
        }
        .onChange(of: scenePhase, initial: true) { _, newValue in
            showView = newValue != .background
            if showView {
                startAnimation()
            } else {
                resetAnimation()
            }
        }
        .onAppear {
            showView = true
            startAnimation()
        }
        .onDisappear {
            showView = false
            resetAnimation()
        }
        .frame(width: size, height: size)
    }

    private func startAnimation() {
        for index in 0..<animate.count {
            let delay = Double(index) * 0.2
            withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: false).delay(delay)) {
                animate[index] = true
            }
        }
    }

    private func resetAnimation() {
        animate = [false, false, false]
    }

    @ViewBuilder
    private func ring(index: Int) -> some View {
        Circle()
            .fill(tint)
            .opacity(animate[index] ? 0 : 0.4)
            .scaleEffect(animate[index] ? 2 : 0)
    }
}

// Map View
struct MapView: View {
    @State private var cameraPosition: MapCameraPosition
    @State private var selectedLocationID: UUID?
    @State private var detailLocation: POPOSLocation?
    @State private var isMapCarouselVisible = true
    @State private var suppressInitialCameraFocus = false
    @StateObject private var locationManager = LocationManager()
    @State private var showFilterSheet = false
    @State private var neighborhoodFilter: AreaFilter = .all
    @State private var selectedAmenityFilters: Set<AmenityListFilterOption> = []
    @State private var hasArtFilter: Bool = false
    @State private var hasAccessibilityFilter: Bool = false
    @State private var isOpenNowFilter: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var imageMetadata = POPOSImageMetadataService.shared
    @ObservedObject private var overrideManager = LocationOverrideManager.shared

    var locations: [POPOSLocation] {
        _ = overrideManager.lastUpdated
        return LocationOverrides.publicCatalog()
    }
    
    init() {
        // Calculate initial camera position
        let validLocations = LocationDataManager.shared.allLocations.compactMap { location -> CLLocationCoordinate2D? in
            guard let lat = location.latitude, let lon = location.longitude else { return nil }
            return CLLocationCoordinate2D(latitude: lat, longitude: lon)
        }
        
        if !validLocations.isEmpty {
            let minLat = validLocations.map { $0.latitude }.min() ?? 37.7749
            let maxLat = validLocations.map { $0.latitude }.max() ?? 37.7749
            let minLon = validLocations.map { $0.longitude }.min() ?? -122.4194
            let maxLon = validLocations.map { $0.longitude }.max() ?? -122.4194
            
            let centerLat = (minLat + maxLat) / 2
            let centerLon = (minLon + maxLon) / 2
            let latDelta = max((maxLat - minLat) * 1.3, 0.05)
            let lonDelta = max((maxLon - minLon) * 1.3, 0.05)
            
            let region = MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: centerLat, longitude: centerLon),
                span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
            )
            _cameraPosition = State(initialValue: .region(region))
        } else {
            _cameraPosition = State(initialValue: .region(MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194),
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            )))
        }
    }
    
    var filteredLocations: [POPOSLocation] {
        var filtered = locations
        
        // Apply neighborhood filter
        if neighborhoodFilter != .all {
            filtered = filtered.filter { location in
                getAreaForLocation(location) == neighborhoodFilter
            }
        }
        
        if !selectedAmenityFilters.isEmpty {
            filtered = filtered.filter { location in
                selectedAmenityFilters.allSatisfy { matchesAmenityListFilter(location, $0) }
            }
        }
        
        // Apply art filter
        if hasArtFilter {
            filtered = filtered.filter { location in
                hasArt(location)
            }
        }
        
        // Apply accessibility filter
        if hasAccessibilityFilter {
            filtered = filtered.filter { location in
                hasAccessibility(location)
            }
        }
        
        // Apply open now filter
        if isOpenNowFilter {
            filtered = filtered.filter { location in
                isLocationOpenNow(location)
            }
        }
        
        return filtered
    }

    /// Locations that appear on the map and in the bottom carousel (must have coordinates).
    var mapLocations: [POPOSLocation] {
        filteredLocations.filter { $0.latitude != nil && $0.longitude != nil }
    }

    private var mapCarouselAnimation: Animation {
        .smooth(duration: 0.45, extraBounce: 0)
    }

    private func focusMapOn(_ location: POPOSLocation) {
        guard let lat = location.latitude, let lon = location.longitude else { return }
        let coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        withAnimation(mapCarouselAnimation) {
            cameraPosition = .camera(MapCamera(centerCoordinate: coordinate, distance: 3500))
        }
    }

    private func reconcileSelectionAfterMapLocationsChange() {
        guard !mapLocations.isEmpty else {
            selectedLocationID = nil
            return
        }
        if let id = selectedLocationID, mapLocations.contains(where: { $0.id == id }) {
            return
        }
        let wasNil = selectedLocationID == nil
        selectedLocationID = mapLocations.first?.id
        if wasNil {
            suppressInitialCameraFocus = true
        }
    }

    // Check if any filters are active
    var hasActiveFilters: Bool {
        return neighborhoodFilter != .all ||
               !selectedAmenityFilters.isEmpty ||
               hasArtFilter || 
               hasAccessibilityFilter || 
               isOpenNowFilter
    }
    
    // Check if device is iPad
    private var isIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }
    
    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                Map(position: $cameraPosition) {
                    ForEach(mapLocations) { location in
                        Annotation(location.localizedName, coordinate: coordinate(for: location)) {
                            mapPin(for: location)
                        }
                    }
                }
                .mapStyle(.standard)
                .mapControls {
                    MapCompass()
                    MapUserLocationButton()
                }
                .ignoresSafeArea(edges: .bottom)

                VStack {
                    HStack {
                        Button(action: {
                            showFilterSheet = true
                        }) {
                            Image(systemName: "slider.horizontal.3")
                                .foregroundColor(hasActiveFilters ? .blue : .primary)
                                .font(.system(size: 18, weight: .medium))
                                .frame(width: 44, height: 44)
                                .background(.ultraThinMaterial)
                                .clipShape(Circle())
                                .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 2)
                        }
                        .padding(.leading, 16)
                        .padding(.top, 8)

                        Spacer()
                    }

                    Spacer()
                }

                if mapLocations.isEmpty {
                    VStack {
                        Text("home.no_locations".localized)
                            .padding()
                            .background(Color(.systemBackground))
                            .cornerRadius(8)
                    }
                }
            }
            .navigationBarHidden(true)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !mapLocations.isEmpty && isMapCarouselVisible {
                    GeometryReader { geo in
                        mapBottomCarousel(size: geo.size)
                    }
                    .frame(height: 200)
                }
            }
            .fullScreenCover(item: $detailLocation) { location in
                NavigationStack {
                    LocationDetailView(location: location)
                        .toolbar {
                            ToolbarItem(placement: .topBarLeading) {
                                Button {
                                    detailLocation = nil
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                }
            }
            .onChange(of: mapLocations.map(\.id)) { _, _ in
                reconcileSelectionAfterMapLocationsChange()
            }
            .onChange(of: selectedLocationID) { _, newId in
                guard let id = newId,
                      let location = mapLocations.first(where: { $0.id == id }) else { return }
                if suppressInitialCameraFocus {
                    suppressInitialCameraFocus = false
                    return
                }
                focusMapOn(location)
            }
            .sheet(isPresented: $showFilterSheet) {
                MapFilterBottomSheet(
                    neighborhoodFilter: $neighborhoodFilter,
                    selectedAmenityFilters: $selectedAmenityFilters,
                    hasArtFilter: $hasArtFilter,
                    hasAccessibilityFilter: $hasAccessibilityFilter,
                    isOpenNowFilter: $isOpenNowFilter
                )
            }
            .onAppear {
                NotificationManager.shared.sendMapWelcomeNotificationIfNeeded()

                locationManager.requestLocationPermission()
                locationManager.requestLocation()

                if selectedLocationID == nil, mapLocations.first != nil {
                    suppressInitialCameraFocus = true
                    selectedLocationID = mapLocations.first?.id
                }
            }
        }
    }

    private func coordinate(for location: POPOSLocation) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: location.latitude ?? 37.7749,
            longitude: location.longitude ?? -122.4194
        )
    }

    @ViewBuilder
    private func mapPin(for location: POPOSLocation) -> some View {
        let isSelected = location.id == selectedLocationID
        Button {
            withAnimation(mapCarouselAnimation) {
                isMapCarouselVisible = true
                selectedLocationID = location.id
            }
        } label: {
            Image(systemName: "mappin.circle.fill")
                .font(.system(size: isSelected ? 40 : 28))
                .foregroundColor(.red)
                .background(
                    Circle()
                        .fill(Color.white)
                        .frame(width: isSelected ? 34 : 26, height: isSelected ? 34 : 26)
                )
                .shadow(radius: 3)
                .animation(mapCarouselAnimation, value: isSelected)
        }
        .buttonStyle(.plain)
        .background {
            if isSelected {
                MapCarouselPulseRingView(tint: colorScheme == .dark ? .white : .gray, size: 76)
            }
        }
    }

    @ViewBuilder
    private func mapBottomCarousel(size: CGSize) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(mapLocations) { location in
                    mapCarouselCard(for: location, pageSize: size)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $selectedLocationID, anchor: .center)
    }

    @ViewBuilder
    private func mapCarouselCard(for location: POPOSLocation, pageSize: CGSize) -> some View {
        let horizontalGutter: CGFloat = 22
        let cardWidth = max(0, pageSize.width - horizontalGutter * 2)

        HStack {
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    mapCarouselThumbnail(for: location)
                        .frame(width: 76, height: 76)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color.secondary.opacity(0.22), lineWidth: 1)
                        }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(location.localizedName)
                            .font(.title3)
                            .fontWeight(.semibold)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(location.address)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)

                        if let type = location.type, !type.isEmpty {
                            Text(type)
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.trailing, 32)

                Spacer(minLength: 0)

                Button {
                    detailLocation = location
                } label: {
                    Text("button.view_details".localized)
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .buttonBorderShape(.capsule)
            }
            .padding(14)
            .frame(width: cardWidth, height: pageSize.height - 16, alignment: .topLeading)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color(.systemBackground).opacity(colorScheme == .dark ? 0.92 : 0.96))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
            }
            .overlay(alignment: .topTrailing) {
                Button {
                    withAnimation(mapCarouselAnimation) {
                        isMapCarouselVisible = false
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("map.carousel.dismiss".localized))
                .padding(6)
            }
            Spacer(minLength: 0)
        }
        .frame(width: pageSize.width, height: pageSize.height)
    }

    @ViewBuilder
    private func mapCarouselThumbnail(for location: POPOSLocation) -> some View {
        let request = POPOSImageRequest.mapThumbnail(for: location)
        Group {
            if request.isEmpty {
                LocationImagePlaceholderView(iconSize: 26, showSubtitle: false)
            } else {
                POPOSPhotoView(
                    request: request,
                    placeholderIconSize: 26,
                    showsPlaceholderSubtitle: false
                )
            }
        }
        .clipped()
    }
}

// Map Card for Selected Location
struct LocationMapCard: View {
    let location: POPOSLocation
    let onDismiss: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(location.localizedName)
                        .font(.headline)
                    
                    Text(location.address)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            
            NavigationLink(destination: LocationDetailView(location: location)) {
                Text("button.view_details".localized)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 5)
    }
}

/// Favorites tab list filter: All (saved + visited), Favorites (hearted), Visited (marked visited).
private enum FavoritesListFilter: CaseIterable, Hashable {
    case all
    case favoritesOnly
    case visitedOnly

    var localizedTitle: String {
        switch self {
        case .all: return "favorites.filter.all".localized
        case .favoritesOnly: return "favorites.filter.favorites".localized
        case .visitedOnly: return "favorites.filter.visited".localized
        }
    }

    /// Labels in the toolbar filter menu.
    var menuLabel: String {
        switch self {
        case .all: return "favorites.segment.all".localized
        case .favoritesOnly: return "favorites.segment.favorites".localized
        case .visitedOnly: return "favorites.segment.visited".localized
        }
    }
}

struct FavoritesView: View {
    @ObservedObject private var favoritesManager = FavoritesManager.shared
    @ObservedObject private var visitedManager = VisitedManager.shared
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    @StateObject private var locationManager = LocationManager()
    @State private var selectedLocation: POPOSLocation?
    @State private var favoritesListFilter: FavoritesListFilter = .all

    private var isIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    var favoriteLocations: [POPOSLocation] {
        _ = overrideManager.lastUpdated
        return favoritesManager.getVisibleFavoriteLocations()
    }

    private var hasFavoritesOrVisits: Bool {
        !favoriteLocations.isEmpty || !visitedManager.getVisitedLocations().isEmpty
    }

    private var allTabLocations: [POPOSLocation] {
        var byID: [UUID: POPOSLocation] = [:]
        for location in favoriteLocations {
            byID[location.id] = location
        }
        for location in visitedManager.getVisitedLocations() {
            byID[location.id] = location
        }
        return byID.values.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    var displayedFavoriteLocations: [POPOSLocation] {
        switch favoritesListFilter {
        case .all:
            return allTabLocations
        case .favoritesOnly:
            return favoriteLocations
        case .visitedOnly:
            return visitedManager.getVisitedLocations()
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if !hasFavoritesOrVisits {
                    favoritesEmptyNoItemsView
                } else if displayedFavoriteLocations.isEmpty {
                    favoritesEmptyFilterView
                } else if isIPad {
                    favoritesGridView(locations: displayedFavoriteLocations)
                } else {
                    favoritesListView(locations: displayedFavoriteLocations)
                }
            }
            .navigationTitle("favorites.title".localized)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if hasFavoritesOrVisits {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Menu {
                            Picker("favorites.title".localized, selection: $favoritesListFilter) {
                                ForEach(FavoritesListFilter.allCases, id: \.self) { filter in
                                    Text(filter.menuLabel).tag(filter)
                                }
                            }
                        } label: {
                            Image(systemName: "slider.horizontal.3")
                                .foregroundColor(favoritesListFilter == .all ? .primary : .blue)
                        }
                        .accessibilityLabel(Text("favorites.filter.accessibility".localized))
                    }
                }
            }
            .navigationDestination(isPresented: Binding(
                get: { selectedLocation != nil },
                set: { isPresented in
                    if !isPresented {
                        selectedLocation = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            showTabBar()
                        }
                    } else {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            hideTabBar()
                        }
                    }
                }
            )) {
                Group {
                    if let location = selectedLocation {
                        LocationDetailView(location: location)
                    } else {
                        EmptyView()
                    }
                }
            }
            .onChange(of: selectedLocation) { _, newValue in
                if newValue != nil {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        hideTabBar()
                    }
                }
            }
            .onAppear {
                if locationManager.authorizationStatus == .authorizedWhenInUse ||
                    locationManager.authorizationStatus == .authorizedAlways {
                    locationManager.requestLocation()
                }
            }
        }
    }

    private var favoritesEmptyNoItemsView: some View {
        VStack(spacing: 16) {
            Image(systemName: "heart.fill")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
                .padding()

            Text("favorites.empty.title".localized)
                .font(.title2)
                .fontWeight(.semibold)

            Text("favorites.empty.message".localized)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var favoritesEmptyFilterView: some View {
        VStack(spacing: 16) {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
                .padding()

            Text("favorites.filter.empty.title".localized)
                .font(.title3)
                .fontWeight(.semibold)
                .multilineTextAlignment(.center)

            Text("favorites.filter.empty.message".localized)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func favoritesGridView(locations: [POPOSLocation]) -> some View {
        ScrollView {
            let columns = [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ]
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(locations) { location in
                    Button {
                        selectedLocation = location
                    } label: {
                        LocationRowView(location: location, locationManager: locationManager)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
    }

    @ViewBuilder
    private func favoritesListView(locations: [POPOSLocation]) -> some View {
        List {
            ForEach(locations) { location in
                Button {
                    selectedLocation = location
                } label: {
                    LocationRowView(location: location, locationManager: locationManager)
                }
                .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .buttonStyle(.plain)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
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
                            colors: [.blue.opacity(0.3), .purple.opacity(0.2)],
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
                        colors: [.blue, .purple],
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
                .foregroundColor(.blue)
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
                .foregroundColor(.blue)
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

struct ShareFeedbackView: View {
    var body: some View {
        List {
            Section {
                Text("Share Your Feedback")
                    .font(.headline)
                    .padding(.vertical, 8)
            }
        }
        .navigationTitle("nav.share_feedback".localized)
        .navigationBarTitleDisplayMode(.inline)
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

// MARK: - Notification OnBoarding Component
struct NotificationOnBoardingConfig {
    var title: String
    var content: String
    /// Notification Properties
    var notificationTitle: String
    var notificationContent: String
    /// Other Properties
    var primaryButtonTitle: String
    var secondaryButtonTitle: String
}

struct NotificationOnBoarding<NotificationLogo: View>: View {
    var config: NotificationOnBoardingConfig
    @ViewBuilder var notificationLogo: NotificationLogo
    var onPermissionChange: (_ isApproved: Bool) -> ()
    var onPrimaryButtonTap: () -> ()
    var onSecondaryButtonTap: () -> ()
    /// View Properties
    @State private var animateNotification: Bool = false
    @State private var loopContinues: Bool = true
    @State private var askPermission: Bool = false
    @State private var showArrow: Bool = false
    @State private var authorization: UNAuthorizationStatus = .notDetermined
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL
    var body: some View {
        ZStack {
            ZStack {
                Rectangle()
                    .fill(backgroundColor)
                    .ignoresSafeArea()
                    .blurOpacity(askPermission)
                
                /// Allow Button Pointing Arrow
                Image(systemName: "arrow.up")
                    .font(.system(size: 80, weight: .bold))
                    .foregroundStyle(foregroundColor)
                    /// Using Offset to adjust the arrow to point the allow button
                    /// iOS 26 have slightly different offset, since it's having larger button padding!
                    .offset(x: isiOS26 ? 75 : 70, y: 155)
                    .blurOpacity(showArrow)
            }
            .allowsHitTesting(false)
            
            /// Animated Mobile Like Notification UI
            VStack(spacing: 0) {
                iPhonePreview()
                    .padding(.top, 15)
                
                VStack(spacing: 20) {
                    Text(config.title)
                        .font(.largeTitle.bold())
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    
                    Text(config.content)
                        .font(.callout)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                    
                    Spacer(minLength: 0)
                    
                    /// Primary & Secondary Button's
                    Button {
                        if authorization == .authorized {
                            onPrimaryButtonTap()
                        } else if authorization == .denied {
                            /// Visit Settings
                            if let settingsURL = URL(string: UIApplication.openNotificationSettingsURLString) {
                                openURL(settingsURL)
                            }
                        } else {
                            askNotificationPermission()
                        }
                    } label: {
                        Text(authorization == .authorized ? "button.all_set".localized : authorization == .denied ? "button.go_to_settings".localized : config.primaryButtonTitle)
                            .fontWeight(.medium)
                            .frame(maxWidth: .infinity)
                            .foregroundStyle(foregroundColor)
                            .frame(height: 55)
                            .background(backgroundColor, in: .rect(cornerRadius: 20))
                    }
                    .geometryGroup()
                    
                    if authorization == .notDetermined {
                        Button {
                            onSecondaryButtonTap()
                        } label: {
                            Text(config.secondaryButtonTitle)
                                .fontWeight(.semibold)
                                .foregroundStyle(backgroundColor)
                        }
                    }
                }
                .padding(.horizontal, 15)
                .padding(.bottom, 20)
            }
            .blurOpacity(!askPermission)
        }
        /// To Cut off the infinite loop!
        .onDisappear { loopContinues = false }
        .task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            let authorization = settings.authorizationStatus
            self.authorization = authorization
            
            if authorization == .authorized {
                onPermissionChange(true)
            }
            
            if authorization == .denied {
                onPermissionChange(false)
            }
        }
        .interactiveDismissDisabled()
    }
    
    @ViewBuilder
    private func iPhonePreview() -> some View {
        GeometryReader {
            let size = $0.size
            /// Scaling to fit the Preview for smaller devices
            /// You can increase the value 340 to more to have more scaling!
            let scale = min(size.height / 340, 1)
            let width: CGFloat = 320
            let cornerRadius: CGFloat = 30
            
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(backgroundColor.opacity(0.06))
                
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(.gray.opacity(0.5), lineWidth: 1.5)
                
                /// Mock Widgets & App's
                VStack(spacing: 15) {
                    HStack(spacing: 15) {
                        RoundedRectangle(cornerRadius: 20)
                        
                        RoundedRectangle(cornerRadius: 20)
                    }
                    .frame(height: 130)
                    
                    LazyVGrid(columns: Array(repeating: GridItem(spacing: 15), count: 4), spacing: 15) {
                        ForEach(1...12, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 10)
                                .frame(height: 55)
                        }
                    }
                }
                .padding(20)
                .padding(.top, 20)
                .foregroundStyle(backgroundColor.opacity(0.1))
                
                /// Status Bar
                HStack(spacing: 4) {
                    Text("9:41")
                        .fontWeight(.bold)
                    
                    Spacer()
                    
                    Image(systemName: "cellularbars")
                    
                    Image(systemName: "wifi")
                    
                    Image(systemName: "battery.50percent")
                }
                .font(.caption2)
                .padding(.horizontal, 20)
                .padding(.top, 15)
                
                /// Notification View
                NotificationView()
            }
            .frame(width: width)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            /// Gradient Mask
            .mask {
                LinearGradient(stops: [
                    .init(color: .white, location: 0),
                    .init(color: .clear, location: 0.9)
                ], startPoint: .top, endPoint: .bottom)
                /// For the visibility of the border!
                .padding(-1)
            }
            .scaleEffect(scale, anchor: .top)
        }
    }
    
    @ViewBuilder
    private func NotificationView() -> some View {
        HStack(alignment: .center, spacing: 8) {
            notificationLogo
            
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(config.notificationTitle)
                        .font(.callout)
                        .fontWeight(.medium)
                        .lineLimit(1)
                    
                    Spacer(minLength: 0)
                    
                    Text("Now")
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundStyle(.gray)
                }
                
                Text(config.notificationContent)
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundStyle(.gray)
                    .lineLimit(2)
            }
        }
        .padding(12)
        .background(.background)
        .clipShape(.rect(cornerRadius: 20))
        .shadow(color: .gray.opacity(0.5), radius: 1.5)
        .padding(.horizontal, 12)
        .padding(.top, 40)
        .offset(y: animateNotification ? 0 : -200)
        .clipped()
        .task {
            await loopAnimation()
        }
    }
    
    private func loopAnimation() async {
        try? await Task.sleep(for: .seconds(0.5))
        
        withAnimation(.smooth(duration: 1)) {
            animateNotification = true
        }
        
        try? await Task.sleep(for: .seconds(4))
        
        withAnimation(.smooth(duration: 1)) {
            animateNotification = false
        }
        
        guard loopContinues else { return }
        try? await Task.sleep(for: .seconds(1.3))
        await loopAnimation()
    }
    
    private func askNotificationPermission() {
        Task { @MainActor in
            withAnimation(.smooth(duration: 0.3, extraBounce: 0)) {
                askPermission = true
            }
            
            try? await Task.sleep(for: .seconds(0.3))
            
            withAnimation(.linear(duration: 0.3)) {
                showArrow = true
            }
            
            /// Asking Notification Permission!
            let status = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])) ?? false
            let authorization = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            onPermissionChange(status)
            
            /// Removing dark background and arrow view!
            withAnimation(.smooth(duration: 0.3, extraBounce: 0)) {
                askPermission = false
                showArrow = false
                self.authorization = authorization
            }
        }
    }
    
    var backgroundColor: Color {
        colorScheme == .dark ? .white : .black
    }
    
    var foregroundColor: Color {
        colorScheme != .dark ? .white : .black
    }
}

fileprivate extension View {
    @ViewBuilder
    func blurOpacity(_ status: Bool) -> some View {
        self
            .compositingGroup()
            .opacity(status ? 1 : 0)
            .blur(radius: status ? 0 : 10)
    }
    
    var isiOS26: Bool {
        if #available(iOS 26, *) {
            return true
        }
        
        return false
    }
}

// App Update View
struct AppUpdateView: View {
    var appInfo: VersionCheckManager.ReturnResult
    @Binding var forcedUpdate: Bool
    @Binding var safariURL: URL?
    /// View Properties
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(spacing: 15) {
            // App Icon
            if let appLogo = URL(string: appInfo.appLogo) {
                AsyncImage(url: appLogo) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Image(systemName: "app.badge")
                        .font(.system(size: 80))
                        .foregroundColor(.secondary)
                }
                .frame(width: 100, height: 100)
                .clipShape(.rect(cornerRadius: 20))
                .shadow(radius: 10)
            }
            
            VStack(spacing: 8) {
                Text("App Update Available")
                    .font(.title.bold())
                
                Text("There is an app update available from\nversion **\(appInfo.currentVersion)** to version **\(appInfo.availableVersion)**!")
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .padding(.horizontal, 20)
            .padding(.top, 15)
            .padding(.bottom, 5)
            
            VStack(spacing: 8) {
                if let appURL = URL(string: appInfo.appURL) {
                    Button {
                        openURL(appURL, selectedURL: $safariURL)
                        if !forcedUpdate {
                            dismiss()
                        }
                    } label: {
                        Text("Update App")
                            .fontWeight(.medium)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                }
                
                if !forcedUpdate {
                    Button {
                        dismiss()
                    } label: {
                        Text("No Thanks!")
                            .fontWeight(.medium)
                            .padding(.vertical, 5)
                            .contentShape(.rect)
                    }
                }
            }
        }
        .fontDesign(.rounded)
        .padding([.horizontal, .top], 20)
        .padding(.bottom, isiOS26 ? 30 : 10)
        .presentationDetents([.height(450)])
        .presentationCornerRadius(isiOS26 ? nil : 30)
        .interactiveDismissDisabled(forcedUpdate)
        .presentationBackground(.background)
        .ignoresSafeArea(.all, edges: isiOS26 ? .all : [])
    }
    
    var isiOS26: Bool {
        if #available(iOS 26, *) {
            return true
        }
        
        return false
    }
}

// Helper functions for tab bar control (shared across views)
func findTabBarController(in viewController: UIViewController?) -> UITabBarController? {
    if let tabBarController = viewController as? UITabBarController {
        return tabBarController
    }
    
    for child in viewController?.children ?? [] {
        if let tabBarController = findTabBarController(in: child) {
            return tabBarController
        }
    }
    
    if let presented = viewController?.presentedViewController {
        return findTabBarController(in: presented)
    }
    
    return nil
}

func hideTabBar() {
    guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
          let window = windowScene.windows.first else { return }
    
    func attemptHideTabBar(attempt: Int = 0) {
        if let tabBarController = findTabBarController(in: window.rootViewController) {
            DispatchQueue.main.async {
                if #available(iOS 26.0, *) {
                    tabBarController.setTabBarHidden(true, animated: false)
                }
                tabBarController.tabBar.isHidden = true
                tabBarController.tabBar.isUserInteractionEnabled = false
            }
        } else if attempt < 3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                attemptHideTabBar(attempt: attempt + 1)
            }
        }
    }
    
    attemptHideTabBar()
}

func showTabBar() {
    guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
          let window = windowScene.windows.first else { return }
    
    func attemptShowTabBar(attempt: Int = 0) {
        if let tabBarController = findTabBarController(in: window.rootViewController) {
            DispatchQueue.main.async {
                if #available(iOS 26.0, *) {
                    tabBarController.setTabBarHidden(false, animated: false)
                }
                tabBarController.tabBar.isHidden = false
                tabBarController.tabBar.isUserInteractionEnabled = true
            }
        } else if attempt < 3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                attemptShowTabBar(attempt: attempt + 1)
            }
        }
    }
    
    attemptShowTabBar()
}

#Preview {
    MainTabView()
}
