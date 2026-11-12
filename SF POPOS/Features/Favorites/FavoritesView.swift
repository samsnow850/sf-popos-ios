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
    case toVisit
    case visitedOnly

    var localizedTitle: String {
        switch self {
        case .all: return "favorites.filter.all".localized
        case .favoritesOnly: return "favorites.filter.favorites".localized
        case .toVisit: return "favorites.segment.unvisited".localized
        case .visitedOnly: return "favorites.filter.visited".localized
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
    @State private var savedSearchText = ""
    @State private var favoritesListFilter: FavoritesListFilter = .all

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var usesWideLayout: Bool {
        horizontalSizeClass == .regular
    }

    var favoriteLocations: [POPOSLocation] {
        _ = overrideManager.lastUpdated
        return favoritesManager.getVisibleFavoriteLocations()
    }

    private var visitedLocations: [POPOSLocation] {
        _ = overrideManager.lastUpdated
        return visitedManager.getVisitedLocations().filter { !LocationOverrides.isHidden($0) }
    }

    private var hasFavoritesOrVisits: Bool {
        !favoriteLocations.isEmpty || !visitedLocations.isEmpty
    }

    private var allTabLocations: [POPOSLocation] {
        var byID: [UUID: POPOSLocation] = [:]
        for location in favoriteLocations {
            byID[location.id] = location
        }
        for location in visitedLocations {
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
        case .toVisit:
            locations = favoriteLocations.filter { !visitedManager.isVisited($0) }
        case .visitedOnly:
            locations = visitedLocations
        }
        let query = savedSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return locations.filter { query.isEmpty || $0.localizedName.localizedCaseInsensitiveContains(query) || $0.address.localizedCaseInsensitiveContains(query) }.withPhotosFirst()
    }

    var body: some View {
        NavigationStack {
            Group {
                if !hasFavoritesOrVisits {
                    favoritesEmptyNoItemsView
                } else if displayedFavoriteLocations.isEmpty {
                    favoritesEmptyFilterView
                } else if usesWideLayout {
                    favoritesGridView(locations: displayedFavoriteLocations)
                } else {
                    favoritesListView(locations: displayedFavoriteLocations)
                }
            }
            .navigationTitle("favorites.title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    NavigationLink {
                        SavedCollectionsView()
                    } label: {
                        Label("collections.title".localized, systemImage: "square.stack.3d.up")
                            .foregroundColor(.primary)
                    }
                    .accessibilityLabel(Text("collections.title".localized))
                }
            }
            .searchable(text: $savedSearchText)
            .safeAreaInset(edge: .top, spacing: 0) {
                if hasFavoritesOrVisits { savedFilters }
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

    private func count(for filter: FavoritesListFilter) -> Int {
        switch filter {
        case .all: return allTabLocations.count
        case .favoritesOnly: return favoriteLocations.count
        case .toVisit: return favoriteLocations.filter { !visitedManager.isVisited($0) }.count
        case .visitedOnly: return visitedLocations.count
        }
    }

    private var savedFilters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(FavoritesListFilter.allCases, id: \.self) { filter in
                    Button { favoritesListFilter = filter } label: {
                        HStack(spacing: 6) {
                            Text(filter.localizedTitle)
                            Text(count(for: filter), format: .number)
                                .monospacedDigit()
                                .opacity(0.7)
                        }
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(favoritesListFilter == filter ? Color.accentColor.opacity(0.14) : Color(.secondarySystemBackground), in: Capsule())
                        .foregroundStyle(favoritesListFilter == filter ? Color.accentColor : Color.primary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(favoritesListFilter == filter ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(.bar)
    }

    private var favoritesEmptyNoItemsView: some View {
        VStack(spacing: 24) {
            Image(systemName: "heart")
                .font(.system(size: 44, weight: .regular))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            VStack(spacing: 10) {
                Text("favorites.empty.title".localized)
                    .font(.title2.weight(.semibold))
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
                Label("button.browse_spaces".localized, systemImage: "square.grid.2x2")
                    .font(.headline)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
            }
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .buttonStyle(.bordered)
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
                savedSearchText = ""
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
