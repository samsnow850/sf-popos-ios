//
//  FilterBottomSheet.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI

struct FilterBottomSheet: View {
    @Binding var sortOption: SortOption
    @Binding var areaFilter: AreaFilter
    @Binding var selectedAmenityFilters: Set<AmenityListFilterOption>
    @Binding var visitedFilter: VisitedFilter
    @Binding var photoFilter: PhotoFilter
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
                                        .foregroundStyle(.primary)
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
                                        .foregroundStyle(.primary)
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
                                    .foregroundStyle(Color.primary)
                                    .frame(width: 24)
                                Text(option.localizedTitle)
                                    .foregroundStyle(Color.primary)
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.primary)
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
                                        .foregroundStyle(.primary)
                                }
                            }
                        }
                    }
                }

                // Photos
                Section(
                    header: Text("filter.photos".localized),
                    footer: Text("filter.photos.hint".localized)
                ) {
                    ForEach(PhotoFilter.allCases, id: \.self) { filter in
                        Button(action: {
                            photoFilter = filter
                        }) {
                            HStack {
                                Text(filter.localizedTitle)
                                    .foregroundColor(.primary)
                                Spacer()
                                if photoFilter == filter {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.primary)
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
                                .foregroundColor(.primary)
                            Text("filter.show_open_now".localized)
                        }
                    }
                    .tint(Color("AccentColor"))

                    Toggle(isOn: $show24HoursOnly) {
                        HStack {
                            Image(systemName: "clock.badge.fill")
                                .foregroundColor(.primary)
                            Text("Open 24/7")
                        }
                    }
                    .tint(Color("AccentColor"))
                }
            }
            .modifier(SoftHeaderScrollEdgeModifier())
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
                            .foregroundColor(.primary)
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
                                        .foregroundStyle(.primary)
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
                                    .foregroundStyle(Color.primary)
                                    .frame(width: 24)
                                Text(option.localizedTitle)
                                    .foregroundStyle(Color.primary)
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.primary)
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
                    .tint(Color("AccentColor"))

                    Toggle(isOn: $hasAccessibilityFilter) {
                        HStack {
                            Image(systemName: "figure.roll")
                                .foregroundColor(.purple)
                            Text("detail.accessible".localized)
                        }
                    }
                    .tint(Color("AccentColor"))
                }

                // Open Now Section
                Section(header: Text("filter.availability_label".localized)) {
                    Toggle(isOn: $isOpenNowFilter) {
                        HStack {
                            Image(systemName: "clock.fill")
                                .foregroundColor(.primary)
                            Text("filter.open_now_label".localized)
                        }
                    }
                    .tint(Color("AccentColor"))
                }
            }
            .modifier(SoftHeaderScrollEdgeModifier())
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
                            .foregroundColor(.primary)
                    }
                    .accessibilityLabel(Text("button.done".localized))
                }
            }
        }
        .presentationDetents([.fraction(0.8), .large])
        .presentationDragIndicator(.visible)
    }
}
