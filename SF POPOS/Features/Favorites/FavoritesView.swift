//
//  FavoritesView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import UIKit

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
    @ObservedObject private var imageMetadata = POPOSImageMetadataService.shared
    @StateObject private var locationManager = LocationManager()
    @State private var selectedLocation: POPOSLocation?
    @State private var scrollAnchorID: UUID?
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
        _ = overrideManager.lastUpdated
        _ = imageMetadata.catalog.fetchedAt
        let locations: [POPOSLocation]
        switch favoritesListFilter {
        case .all:
            locations = allTabLocations
        case .favoritesOnly:
            locations = favoriteLocations
        case .visitedOnly:
            locations = visitedManager.getVisitedLocations()
        }
        return locations.withPhotosFirst()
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
                ToolbarItem(placement: .navigationBarTrailing) {
                    NavigationLink {
                        SavedCollectionsView()
                    } label: {
                        Image(systemName: "square.stack.3d.up")
                            .foregroundColor(.primary)
                    }
                    .accessibilityLabel(Text("collections.title".localized))
                }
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
        VStack(spacing: 28) {
            // Favorites, Visited and Collections, the three things this tab holds.
            ZStack {
                Image(systemName: "heart")
                    .font(.system(size: 52, weight: .medium))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 128, height: 128)
                    .onboardingGlassSurface(in: Circle())

                Image(systemName: "checkmark")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 52, height: 52)
                    .onboardingGlassSurface(in: Circle())
                    .offset(x: -66, y: 46)

                Image(systemName: "folder")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 52, height: 52)
                    .onboardingGlassSurface(in: Circle())
                    .offset(x: 68, y: -44)
            }
            .frame(height: 150)
            .accessibilityHidden(true)

            VStack(spacing: 10) {
                Text("favorites.empty.title".localized)
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .multilineTextAlignment(.center)

                Text("favorites.empty.message".localized)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
            }
            .padding(.horizontal, 32)

            Button {
                NotificationCenter.default.post(
                    name: NSNotification.Name("SwitchToHomeTab"),
                    object: nil
                )
            } label: {
                Label("about_popos.feature.nearby".localized, systemImage: "location")
                    .font(.headline)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
            }
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .onboardingPrimaryButtonStyle()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 40)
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

            Button("favorites.filter.all".localized) {
                favoritesListFilter = .all
            }
            .buttonStyle(.bordered)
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
            .scrollTargetLayout()
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .scrollPosition(id: $scrollAnchorID)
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
