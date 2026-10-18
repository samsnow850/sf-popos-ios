//
//  AdminPlacesListView.swift
//  SF POPOS
//

import SwiftUI
import POPOSShared

private enum AdminPlaceVisibility: String, CaseIterable { case all = "All places", visible = "Visible", hidden = "Hidden" }
private enum AdminPlaceStatus: String, CaseIterable { case all = "Any status", operating = "Operating", closed = "Permanently closed" }
private enum AdminPlacePhotos: String, CaseIterable { case all = "Any photos", shown = "Shown", hidden = "Hidden", missing = "Missing photos", review = "Under review" }
private enum AdminPlaceEdits: String, CaseIterable { case all = "Any edits", edited = "With overrides", bundled = "Bundled data only" }

struct AdminPlacesListView: View {
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    @ObservedObject private var imageMetadata = POPOSImageMetadataService.shared
    @State private var searchText = ""
    @State private var visibilityFilter: AdminPlaceVisibility = .all
    @State private var statusFilter: AdminPlaceStatus = .all
    @State private var photoFilter: AdminPlacePhotos = .all
    @State private var editsFilter: AdminPlaceEdits = .all
    @State private var typeFilter = ""

    private var hasFilters: Bool {
        visibilityFilter != .all || statusFilter != .all || photoFilter != .all || editsFilter != .all || !typeFilter.isEmpty
    }

    private var placeTypes: [String] {
        Array(Set(LocationOverrides.resolvedCatalog().compactMap(\.type).filter { !$0.isEmpty })).sorted()
    }

    private func clearFilters() {
        visibilityFilter = .all
        statusFilter = .all
        photoFilter = .all
        editsFilter = .all
        typeFilter = ""
    }

    private func matchesFilters(_ location: POPOSLocation) -> Bool {
        let override = LocationOverrides.override(for: location.name)
        let hidden = LocationOverrides.isHidden(location)
        let closed = LocationOverrides.isPermanentlyClosed(location)
        let hasPhotos = imageMetadata.catalog.imageSet(for: location)?.hasImages == true
            || location.hasBundledImage
        let photosHidden = LocationOverrides.shouldSuppressImages(for: location)
        switch visibilityFilter {
        case .all: break
        case .visible: if hidden { return false }
        case .hidden: if !hidden { return false }
        }
        switch statusFilter {
        case .all: break
        case .operating: if closed { return false }
        case .closed: if !closed { return false }
        }
        switch photoFilter {
        case .all: break
        case .shown: if !hasPhotos || photosHidden { return false }
        case .hidden: if !photosHidden { return false }
        case .missing: if hasPhotos { return false }
        case .review: if override?.photosUnderReview != true { return false }
        }
        switch editsFilter {
        case .all: break
        case .edited: if override == nil { return false }
        case .bundled: if override != nil { return false }
        }
        return typeFilter.isEmpty || location.type == typeFilter
    }

    @State private var pendingHideLocation: POPOSLocation?
    @State private var actionMessage: String?
    @State private var showActionAlert = false
    @State private var actionInProgress = false

    private var places: [POPOSLocation] {
        _ = overrideManager.lastUpdated
        let catalog = LocationOverrides.resolvedCatalog()
        let filtered: [POPOSLocation]
        if searchText.isEmpty {
            filtered = catalog
        } else {
            filtered = catalog.filter { location in
                location.localizedName.localizedCaseInsensitiveContains(searchText)
                    || location.name.localizedCaseInsensitiveContains(searchText)
                    || location.address.localizedCaseInsensitiveContains(searchText)
            }
        }
        return filtered.filter(matchesFilters).sorted {
            $0.localizedName.localizedCaseInsensitiveCompare($1.localizedName) == .orderedAscending
        }
    }

    var body: some View {
        List {
            Section {
                ForEach(places) { location in
                    NavigationLink(destination: AdminPlaceEditorView(locationName: location.name)) {
                        AdminPlaceRowView(location: location)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        let hidden = LocationOverrides.isHidden(location)
                        Button {
                            if hidden {
                                setHidden(false, for: location)
                            } else {
                                pendingHideLocation = location
                            }
                        } label: {
                            Label(
                                hidden ? "admin.places.show".localized : "admin.places.hide".localized,
                                systemImage: hidden ? "eye" : "eye.slash"
                            )
                        }
                        .tint(hidden ? .green : .orange)
                    }
                }
            } header: {
                Text("\(places.count) places")
                    .textCase(nil)
            } footer: {
                if hasFilters { Text("Filters are applied. Use the filter menu to change or clear them.") }
            }
        }
        .listStyle(.insetGrouped)
        .tint(.primary)
        .modifier(SoftHeaderScrollEdgeModifier())
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { filtersMenu }
        }
        .navigationTitle("admin.places.title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .hideTabBarWhenVisible()
        .toolbar(.hidden, for: .tabBar)
        .searchable(text: $searchText, prompt: "admin.places.search".localized)
        .overlay {
            if places.isEmpty {
                ContentUnavailableView {
                    Label("No matching places", systemImage: "line.3.horizontal.decrease.circle")
                } description: {
                    Text("Try another search or clear your filters.")
                } actions: {
                    Button("Clear search & filters") {
                        searchText = ""
                        clearFilters()
                    }
                }
            }
        }
        .disabled(actionInProgress)
        .neutralAlerts { host in
            host
                .confirmationDialog(
                    "admin.places.hide_confirm_title".localized,
                    isPresented: Binding(
                        get: { pendingHideLocation != nil },
                        set: { if !$0 { pendingHideLocation = nil } }
                    ),
                    titleVisibility: .visible
                ) {
                    Button("admin.places.hide".localized, role: .destructive) {
                        if let location = pendingHideLocation {
                            setHidden(true, for: location)
                        }
                        pendingHideLocation = nil
                    }
                    Button("button.cancel".localized, role: .cancel) {
                        pendingHideLocation = nil
                    }
                } message: {
                    Text("admin.places.hide_confirm_message".localized)
                }
                .alert(actionMessage ?? "", isPresented: $showActionAlert) {
                    Button("button.ok".localized, role: .cancel) { }
                }
        }
    }

    private var filtersMenu: some View {
        Menu {
            Menu {
                Picker("Visibility", selection: $visibilityFilter) {
                    ForEach(AdminPlaceVisibility.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.inline)
            } label: { Label("Visibility", systemImage: "eye") }
            Menu {
                Picker("Status", selection: $statusFilter) {
                    ForEach(AdminPlaceStatus.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.inline)
            } label: { Label("Status", systemImage: "building.2.crop.circle") }
            Menu {
                Picker("Photos", selection: $photoFilter) {
                    ForEach(AdminPlacePhotos.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.inline)
            } label: { Label("Photos", systemImage: "photo.stack") }
            Menu {
                Picker("Edits", selection: $editsFilter) {
                    ForEach(AdminPlaceEdits.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.inline)
            } label: { Label("Edits", systemImage: "slider.horizontal.3") }
            Menu {
                Picker("Place type", selection: $typeFilter) {
                    Text("All types").tag("")
                    ForEach(placeTypes, id: \.self) { Text($0).tag($0) }
                }.pickerStyle(.inline)
            } label: { Label("Place type", systemImage: "square.grid.2x2") }
            Divider()
            Button("Clear filters", systemImage: "arrow.counterclockwise") { clearFilters() }
                .disabled(!hasFilters)
        } label: {
            Label("Filters", systemImage: hasFilters ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                .foregroundStyle(Color.primary)
        }
        .tint(.primary)
        .accessibilityValue(hasFilters ? "Filters active" : "All places")
    }

    private func setHidden(_ hidden: Bool, for location: POPOSLocation) {
        actionInProgress = true
        overrideManager.applyOverride(locationName: location.name, hidden: hidden) { result in
            DispatchQueue.main.async {
                actionInProgress = false
                if case .failure(let error) = result {
                    actionMessage = error.localizedDescription
                    showActionAlert = true
                }
            }
        }
    }
}

private struct AdminPlaceRowView: View {
    let location: POPOSLocation
    @ObservedObject private var imageMetadata = POPOSImageMetadataService.shared

    var body: some View {
        HStack(spacing: 12) {
            thumbnail
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(location.localizedName)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(location.address)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if !badges.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(badges, id: \.self) { badge in
                            Text(badge)
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.secondary.opacity(0.15), in: Capsule())
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var thumbnail: some View {
        let request = POPOSImageRequest.card(for: location)
        return Group {
            if request.isEmpty {
                LocationImagePlaceholderView(iconSize: 20, showSubtitle: false)
            } else {
                POPOSPhotoView(
                    request: request,
                    placeholderIconSize: 20,
                    showsPlaceholderSubtitle: false
                )
            }
        }
    }

    private var badges: [String] {
        var result: [String] = []
        if LocationOverrides.isHidden(location) {
            result.append("admin.places.hidden".localized)
        }
        if LocationOverrides.isPermanentlyClosed(location) {
            result.append("admin.places.closed".localized)
        }
        if LocationOverrides.override(for: location.name)?.hasHoursOverride == true {
            result.append("admin.places.hours_edited".localized)
        }
        if LocationOverrides.shouldSuppressImages(for: location) {
            result.append("admin.places.photos_hidden".localized)
        }
        return result
    }
}
