//
//  WatchRootView.swift
//  SF POPOS Watch Watch App
//
//  Vertical pages (scroll the Digital Crown between them): Open Now, Favorites, All Spaces, Map, Settings.
//

import CoreLocation
import POPOSShared
import SwiftUI

struct WatchRootView: View {
    @EnvironmentObject private var store: WatchStore
    @Environment(\.scenePhase) private var scenePhase
    /// 0 Open Now, 1 Favorites, 2 All Spaces, 3 Map, 4 Settings. `-watchPage N` picks the starting page (used for testing).
    @State private var page = UserDefaults.standard.integer(forKey: "watchPage")

    var body: some View {
        TabView(selection: $page) {
            WatchOpenNowPage().tag(0)
            WatchFavoritesPage().tag(1)
            WatchAllSpacesPage().tag(2)
            WatchMapPage().tag(3)
            WatchSettingsPage().tag(4)
        }
        .tabViewStyle(.verticalPage)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.refreshNow() }
        }
        .onAppear {
            // Needed for nearest-first sorting and distances.
            if store.locationManager.authorizationStatus == .notDetermined {
                store.locationManager.requestLocationPermission()
            } else {
                store.locationManager.requestLocation()
            }
        }
    }
}

// MARK: - Row

struct WatchPlaceRow: View {
    @EnvironmentObject private var store: WatchStore
    let place: POPOSLocation

    var body: some View {
        let status = store.status(for: place)
        HStack(spacing: 10) {
            WatchPhoto(place: place)
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(place.localizedName)
                    .font(.headline)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)

                HStack(spacing: 4) {
                    Circle().fill(status.color).frame(width: 6, height: 6)
                    Text(status.summary)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                if let distance = store.distanceText(to: place) {
                    Text(distance)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(place.localizedName), \(status.label), \(status.summary)")
    }
}

// MARK: - Open Now

struct WatchOpenNowPage: View {
    @EnvironmentObject private var store: WatchStore

    var body: some View {
        let open = store.openNow()
        NavigationStack {
            List {
                if open.isEmpty {
                    VStack(spacing: 6) {
                        Image(systemName: "moon.zzz")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text("watch.open_now.empty".localized)
                            .font(.footnote)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(open) { place in
                        NavigationLink(value: place) { WatchPlaceRow(place: place) }
                    }
                }
            }
            .navigationTitle("filter.open_now_label".localized)
            .navigationDestination(for: POPOSLocation.self) { WatchPlaceDetailView(place: $0) }
        }
    }
}

// MARK: - Favorites

struct WatchFavoritesPage: View {
    @EnvironmentObject private var store: WatchStore

    var body: some View {
        NavigationStack {
            List {
                let favorites = store.favoritePlaces
                if favorites.isEmpty {
                    VStack(spacing: 6) {
                        Image(systemName: "heart")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text("watch.favorites.empty".localized)
                            .font(.footnote)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(favorites) { place in
                        NavigationLink(value: place) { WatchPlaceRow(place: place) }
                    }
                }
            }
            .navigationTitle("tab.favorites".localized)
            .navigationDestination(for: POPOSLocation.self) { WatchPlaceDetailView(place: $0) }
        }
    }
}

// MARK: - All spaces (search + filters)

struct WatchAllSpacesPage: View {
    @EnvironmentObject private var store: WatchStore
    @State private var query = ""
    @State private var area: AreaFilter = .all
    @State private var amenity: AmenityListFilterOption?
    @State private var openOnly = false
    @State private var sort: SortOption = .distance

    private var results: [POPOSLocation] {
        var list = store.places
        if area != .all { list = list.filter { getAreaForLocation($0) == area } }
        if let amenity { list = list.filter { matchesAmenityListFilter($0, amenity) } }
        if openOnly { list = list.filter { store.status(for: $0).kind == .open } }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            list = list.filter {
                $0.localizedName.localizedCaseInsensitiveContains(trimmed)
                    || $0.address.localizedCaseInsensitiveContains(trimmed)
            }
        }
        switch sort {
        case .distance: return store.sortedByProximity(list)
        case .alphabetical, .area:
            return list.sorted { $0.localizedName.localizedCaseInsensitiveCompare($1.localizedName) == .orderedAscending }
        }
    }

    private var hasFilters: Bool { area != .all || amenity != nil || openOnly }

    var body: some View {
        NavigationStack {
            List {
                TextField("nav.search".localized, text: $query)
                    .submitLabel(.search)

                NavigationLink {
                    WatchFilterView(area: $area, amenity: $amenity, openOnly: $openOnly, sort: $sort)
                } label: {
                    Label("filter.title".localized, systemImage: hasFilters ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                }
                let list = results
                if list.isEmpty {
                    Text("home.no_locations".localized)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(list) { place in
                        NavigationLink(value: place) { WatchPlaceRow(place: place) }
                    }
                }
            }
            .navigationTitle("\("watch.all_spaces".localized) (\(results.count))")
            .navigationDestination(for: POPOSLocation.self) { WatchPlaceDetailView(place: $0) }
        }
    }
}

struct WatchFilterView: View {
    @Binding var area: AreaFilter
    @Binding var amenity: AmenityListFilterOption?
    @Binding var openOnly: Bool
    @Binding var sort: SortOption

    var body: some View {
        List {
            Toggle("filter.open_now_label".localized, isOn: $openOnly)

            Picker("filter.sort".localized, selection: $sort) {
                ForEach([SortOption.distance, .alphabetical], id: \.self) { Text($0.localizedTitle).tag($0) }
            }

            Picker("filter.area".localized, selection: $area) {
                ForEach(AreaFilter.allCases, id: \.self) { Text($0.localizedTitle).tag($0) }
            }

            Picker("filter.amenities".localized, selection: $amenity) {
                Text("filter.area.all".localized).tag(AmenityListFilterOption?.none)
                ForEach(AmenityListFilterOption.allCases, id: \.self) { option in
                    Label(option.localizedTitle, systemImage: option.systemImageName).tag(Optional(option))
                }
            }

            Button("button.clear_all_filters".localized, role: .destructive) {
                area = .all
                amenity = nil
                openOnly = false
                sort = .distance
            }
        }
        .navigationTitle("filter.title".localized)
    }
}
