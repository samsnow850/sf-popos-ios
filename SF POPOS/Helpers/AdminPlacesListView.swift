//
//  AdminPlacesListView.swift
//  SF POPOS
//

import SwiftUI
import POPOSShared

struct AdminPlacesListView: View {
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    @State private var searchText = ""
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
        return filtered.sorted {
            $0.localizedName.localizedCaseInsensitiveCompare($1.localizedName) == .orderedAscending
        }
    }

    var body: some View {
        List {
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
        }
        .listStyle(.insetGrouped)
        .navigationTitle("admin.places.title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .hideTabBarWhenVisible()
        .searchable(text: $searchText, prompt: "admin.places.search".localized)
        .overlay {
            if places.isEmpty {
                ContentUnavailableView.search(text: searchText)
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
