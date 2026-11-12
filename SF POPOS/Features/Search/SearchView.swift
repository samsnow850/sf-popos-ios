//
//  SearchView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import UIKit

// Search View with searchable modifier
struct SearchView: View {
    @Binding var searchText: String
    @Binding var isSearchFocused: Bool
    @State private var selectedLocation: POPOSLocation?
    @State private var scrollAnchorID: UUID?
    @StateObject private var locationManager = LocationManager()
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    @ObservedObject private var imageMetadata = POPOSImageMetadataService.shared
    @State private var showOpenNowOnly = false
    @State private var selectedAmenityFilters: Set<AmenityListFilterOption> = []
    
    var allLocations: [POPOSLocation] {
        _ = overrideManager.lastUpdated
        return LocationOverrides.publicCatalog()
    }
    
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var usesWideLayout: Bool {
        horizontalSizeClass == .regular
    }
    
    var filteredLocations: [POPOSLocation] {
        _ = imageMetadata.catalog.fetchedAt
        var locations = allLocations
        if !searchText.isEmpty {
            locations = locations.filter { location in
                location.localizedName.localizedCaseInsensitiveContains(searchText) ||
                location.name.localizedCaseInsensitiveContains(searchText) ||
                location.address.localizedCaseInsensitiveContains(searchText) ||
                location.description.localizedCaseInsensitiveContains(searchText) ||
                location.hours.localizedCaseInsensitiveContains(searchText)
            }
        }
        if showOpenNowOnly {
            locations = locations.filter(isLocationOpenNow)
        }
        if !selectedAmenityFilters.isEmpty {
            locations = locations.filter { location in
                selectedAmenityFilters.allSatisfy { matchesAmenityListFilter(location, $0) }
            }
        }
        return locations.withPhotosFirst()
    }

    private var hasActiveQuickFilters: Bool {
        showOpenNowOnly || !selectedAmenityFilters.isEmpty
    }

    private var searchEmptyState: some View {
        VStack(spacing: 16) {
            if searchText.isEmpty {
                ContentUnavailableView(
                    "home.empty_state.title".localized,
                    systemImage: "line.3.horizontal.decrease.circle",
                    description: Text("home.empty_state.message".localized)
                )
            } else {
                ContentUnavailableView.search(text: searchText)
            }
            Button("button.reset_search_filters".localized) {
                searchText = ""
                showOpenNowOnly = false
                selectedAmenityFilters = []
                scrollAnchorID = nil
            }
            .buttonStyle(.borderedProminent)
            .foregroundStyle(Color(uiColor: .systemBackground))
            .accessibilityIdentifier("search-reset-results")
        }
        .padding(.bottom, 24)
    }

    // iPad layout with 2-column grid
    private var iPadLayout: some View {
        ScrollView {
            VStack(spacing: 16) {
                DiscoveryQuickFilterBar(
                    showOpenNow: $showOpenNowOnly,
                    selectedAmenities: $selectedAmenityFilters
                )
                .padding(.top, 4)

                if filteredLocations.isEmpty && (!searchText.isEmpty || hasActiveQuickFilters) {
                    // Empty state for search
                    searchEmptyState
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
        }
        .scrollContentBackground(.hidden)
        .scrollPosition(id: $scrollAnchorID)
    }
    
    // iPhone layout with List
    private var iPhoneLayout: some View {
        List {
            DiscoveryQuickFilterBar(
                showOpenNow: $showOpenNowOnly,
                selectedAmenities: $selectedAmenityFilters
            )
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            if filteredLocations.isEmpty && (!searchText.isEmpty || hasActiveQuickFilters) {
                Section {
                    searchEmptyState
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
                if usesWideLayout {
                    iPadLayout
                } else {
                    iPhoneLayout
                }
            }
            .navigationTitle("nav.search".localized)
            .navigationBarTitleDisplayMode(.inline)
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
