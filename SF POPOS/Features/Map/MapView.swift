//
//  MapView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import FirebaseAnalytics
import SwiftUI
import MapKit
import MapLibre
import UIKit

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

// Map View
struct MapView: View {
    @State private var mapCommand: POPOSMapCommand?
    @AppStorage("popos.mapType") private var mapTypeRaw = POPOSMapType.standard.rawValue
    @State private var cityOverview: MKCoordinateRegion
    @State private var selectedLocationID: UUID?
    @State private var detailLocation: POPOSLocation?
    @State private var isMapCarouselVisible = true
    @State private var suppressInitialCameraFocus = false
    @StateObject private var locationManager = LocationManager()
    @State private var showRecenterButton = false
    @State private var overviewVisibleRegion: MKCoordinateRegion?
    @State private var awaitingOverview = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showFilterSheet = false
    @State private var neighborhoodFilter: AreaFilter = .all
    @State private var selectedAmenityFilters: Set<AmenityListFilterOption> = []
    @State private var hasArtFilter: Bool = false
    @State private var hasAccessibilityFilter: Bool = false
    @State private var isOpenNowFilter: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @ObservedObject private var imageMetadata = POPOSImageMetadataService.shared
    @ObservedObject private var overrideManager = LocationOverrideManager.shared

    private var usesWideLayout: Bool {
        horizontalSizeClass == .regular
    }

    var locations: [POPOSLocation] {
        _ = overrideManager.lastUpdated
        return LocationOverrides.publicCatalog()
    }
    
    init() {
        _cityOverview = State(initialValue: Self.cityOverviewRegion(for: LocationOverrides.publicCatalog()))
    }

    private var mapType: POPOSMapType { POPOSMapType(rawValue: mapTypeRaw) ?? .standard }

    private var userLocationAuthorized: Bool {
        locationManager.authorizationStatus == .authorizedWhenInUse || locationManager.authorizationStatus == .authorizedAlways
    }

    /// Pins for the OpenStreetMap map: green when open, red when closed or permanently closed.
    private var mapPins: [POPOSMapPin] {
        let now = Date()
        return mapLocations.map { location in
            let open = !LocationOverrides.isPermanentlyClosed(location)
                && POPOSHoursStatus.evaluate(LocationOverrides.effectiveHours(for: location), at: now).isOpen == true
            return POPOSMapPin(
                id: location.id,
                coordinate: coordinate(for: location),
                isOpen: open,
                name: location.localizedName
            )
        }
    }

    private func zoomMap(by delta: Double) {
        mapCommand = POPOSMapCommand(kind: .zoomBy(delta))
    }

    private func showUserOnMap() {
        if userLocationAuthorized {
            locationManager.requestLocation()
            mapCommand = POPOSMapCommand(kind: .showUser)
        } else {
            locationManager.requestLocationPermission()
        }
    }

    private static func cityOverviewRegion(for locations: [POPOSLocation]) -> MKCoordinateRegion {
        let coordinates = locations.compactMap { location -> CLLocationCoordinate2D? in
            guard let latitude = location.latitude, let longitude = location.longitude else { return nil }
            return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        }
        guard let minLat = coordinates.map(\.latitude).min(),
              let maxLat = coordinates.map(\.latitude).max(),
              let minLon = coordinates.map(\.longitude).min(),
              let maxLon = coordinates.map(\.longitude).max() else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194),
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            )
        }
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2),
            span: MKCoordinateSpan(latitudeDelta: max((maxLat - minLat) * 1.3, 0.05), longitudeDelta: max((maxLon - minLon) * 1.3, 0.05))
        )
    }

    private func updateRecenterVisibility(for region: MKCoordinateRegion) {
        if awaitingOverview {
            overviewVisibleRegion = region
            awaitingOverview = false
            showRecenterButton = false
            return
        }
        let overview = overviewVisibleRegion ?? Self.cityOverviewRegion(for: locations)
        showRecenterButton = abs(region.center.latitude - overview.center.latitude) > overview.span.latitudeDelta * 0.2
            || abs(region.center.longitude - overview.center.longitude) > overview.span.longitudeDelta * 0.2
            || region.span.latitudeDelta < overview.span.latitudeDelta * 0.75
            || region.span.latitudeDelta > overview.span.latitudeDelta * 1.8
    }

    private func recenterOnCity() {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.4)) {
            awaitingOverview = true
            cityOverview = Self.cityOverviewRegion(for: locations)
            mapCommand = POPOSMapCommand(kind: .fit(cityOverview))
            showRecenterButton = false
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

    static let carouselHeight: CGFloat = 200

    private var mapCarouselAnimation: Animation {
        .smooth(duration: 0.45, extraBounce: 0)
    }

    private func focusMapOn(_ location: POPOSLocation) {
        guard let lat = location.latitude, let lon = location.longitude else { return }
        let coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        mapCommand = POPOSMapCommand(kind: .focus(coordinate, zoom: 15.4))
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
    
    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                POPOSMapLibreView(
                    pins: mapPins,
                    selectedID: selectedLocationID,
                    mapType: mapType,
                    isDark: colorScheme == .dark,
                    showsUserLocation: userLocationAuthorized,
                    bottomInset: (!mapLocations.isEmpty && isMapCarouselVisible) ? Self.carouselHeight : 0,
                    initialRegion: cityOverview,
                    command: mapCommand,
                    onSelect: { id in
                        withAnimation(mapCarouselAnimation) {
                            isMapCarouselVisible = true
                            selectedLocationID = id
                        }
                    },
                    onRegionChange: { region in
                        updateRecenterVisibility(for: region)
                    }
                )
                .ignoresSafeArea(edges: .bottom)
                .accessibilityIdentifier("popos-map")

                VStack {
                    HStack {
                        VStack(spacing: 10) {
                            Button(action: {
                                showFilterSheet = true
                            }) {
                                Image(systemName: "slider.horizontal.3")
                                    .foregroundColor(.primary)
                                    .font(.system(size: 18, weight: .medium))
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plain)
                            .modifier(MapFilterGlassModifier())
                            .accessibilityLabel(Text("filter.title".localized))

                            if showRecenterButton {
                                Button(action: recenterOnCity) {
                                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                                        .font(.system(size: 18, weight: .medium))
                                        .foregroundStyle(Color.primary)
                                        .frame(width: 44, height: 44)
                                }
                                .buttonStyle(.plain)
                                .modifier(MapFilterGlassModifier())
                                .accessibilityLabel("map.recenter_city".localized)
                            }
                        }
                        .modifier(MapControlsGlassContainer())
                        .padding(.leading, 16)
                        .padding(.top, 8)

                        Spacer()

                        VStack(alignment: .trailing, spacing: 10) {
                            mapTypeSwitch

                            Button(action: showUserOnMap) {
                                Image(systemName: userLocationAuthorized ? "location.fill" : "location")
                                    .font(.system(size: 18, weight: .medium))
                                    .foregroundStyle(Color.primary)
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plain)
                            .modifier(MapFilterGlassModifier())
                            .accessibilityLabel("map.show_my_location".localized)
                        }
                        .modifier(MapControlsGlassContainer())
                        .padding(.trailing, 16)
                        .padding(.top, 8)
                    }

                    Spacer()
                }

                if mapLocations.isEmpty {
                    VStack(spacing: 12) {
                        Text("home.no_locations".localized).font(.headline)
                        Text("map.empty.message".localized).foregroundStyle(.secondary)
                        Button("button.clear_all_filters".localized) {
                            neighborhoodFilter = .all
                            selectedAmenityFilters = []
                            hasArtFilter = false
                            hasAccessibilityFilter = false
                            isOpenNowFilter = false
                        }
                        .buttonStyle(.borderedProminent)
                        .foregroundStyle(Color(uiColor: .systemBackground))
                        .accessibilityIdentifier("map-reset-results")
                    }
                    .multilineTextAlignment(.center)
                    .padding(20)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal, 24)
                    .padding(.top, 72)
                }
            }
            .navigationBarHidden(true)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !mapLocations.isEmpty && isMapCarouselVisible {
                    GeometryReader { geo in
                        mapBottomCarousel(size: geo.size)
                    }
                    .frame(height: Self.carouselHeight)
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
                                        .foregroundStyle(.primary)
                                }
                                .tint(.primary)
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
            .analyticsScreen(name: "map", class: "MapView")
            .onAppear {
                NotificationManager.shared.sendMapWelcomeNotificationIfNeeded()

                if locationManager.authorizationStatus == .authorizedWhenInUse || locationManager.authorizationStatus == .authorizedAlways {
                    locationManager.requestLocation()
                }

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
    private func mapBottomCarousel(size: CGSize) -> some View {
        let cardTargetWidth: CGFloat = usesWideLayout ? min(520, max(360, size.width * 0.6)) : min(size.width, 400)
        let pageSize = CGSize(width: cardTargetWidth, height: size.height)

        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(mapLocations) { location in
                    mapCarouselCard(for: location, pageSize: pageSize)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $selectedLocationID, anchor: .center)
    }

    @ViewBuilder
    private func mapCarouselCard(for location: POPOSLocation, pageSize: CGSize) -> some View {
        let horizontalGutter: CGFloat = usesWideLayout ? 16 : 22
        let cardWidth = min(usesWideLayout ? 480 : 420, max(0, pageSize.width - horizontalGutter * 2))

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

                        Text(location.address.components(separatedBy: ",").first ?? location.address)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)

                        TimelineView(.periodic(from: .now, by: 60)) { context in
                            Text(POPOSHoursStatus.evaluate(LocationOverrides.effectiveHours(for: location), at: context.date).localizedSummary(at: context.date))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.trailing, 40)

                Spacer(minLength: 0)

                Button {
                    detailLocation = location
                } label: {
                    Text("button.view_details".localized)
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .onboardingPrimaryButtonStyle()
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
                        .font(.footnote.weight(.bold))
                }
                .buttonBorderShape(.circle)
                .controlSize(.regular)
                .onboardingSecondaryButtonStyle()
                .tint(.primary)
                .accessibilityLabel(Text("map.carousel.dismiss".localized))
                .padding(.top, 14)
                .padding(.trailing, 14)
            }
            Spacer(minLength: 0)
        }
        .frame(width: pageSize.width, height: pageSize.height)
    }

    private var mapTypeSwitch: some View {
        HStack(spacing: 0) {
            ForEach(POPOSMapType.allCases) { type in
                Button {
                    mapTypeRaw = type.rawValue
                } label: {
                    Image(systemName: type == .standard ? "map" : "globe.americas.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(mapType == type ? Color(.systemBackground) : Color.primary)
                        .frame(width: 44, height: 36)
                        .background(mapType == type ? Color.primary : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(type == .standard ? "Map" : "Satellite"))
                .accessibilityAddTraits(mapType == type ? .isSelected : [])
            }
        }
        .padding(4)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.secondary.opacity(0.2), lineWidth: 1))
        .shadow(color: .black.opacity(0.15), radius: 6, x: 0, y: 2)
    }

    @ViewBuilder
    private func mapCarouselThumbnail(for location: POPOSLocation) -> some View {
        let request = POPOSImageRequest.mapThumbnail(for: location)
        Group {
            if request.isEmpty {
                LocationImagePlaceholderView(iconSize: 28, showSubtitle: false, showTitle: false)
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
                    .background(Color.accentColor)
                    .foregroundColor(Color(uiColor: .systemBackground))
                    .cornerRadius(10)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 5)
    }
}

private struct MapFilterGlassModifier: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.interactive(), in: Circle())
        } else {
            content
                .background(.ultraThinMaterial, in: Circle())
                .shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 2)
        }
    }
}

private struct MapControlsGlassContainer: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 10) { content }
        } else {
            content
        }
    }
}
