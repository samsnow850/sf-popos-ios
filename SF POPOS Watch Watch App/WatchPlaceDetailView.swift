//
//  WatchPlaceDetailView.swift
//  SF POPOS Watch Watch App
//

import MapKit
import POPOSShared
import SwiftUI
import WatchKit

struct WatchPlaceDetailView: View {
    @EnvironmentObject private var store: WatchStore
    let place: POPOSLocation

    @State private var handoffMessage: String?

    private var coordinate: CLLocationCoordinate2D? {
        guard let lat = place.latitude, let lon = place.longitude else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    private var amenities: [AmenityListFilterOption] {
        AmenityListFilterOption.allCases.filter { matchesAmenityListFilter(place, $0) }
    }

    var body: some View {
        let status = store.status(for: place)
        return Group {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    WatchPhoto(place: place, showsPlaceholderText: true)
                        .frame(height: 96)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(alignment: .topLeading) {
                            HStack(spacing: 4) {
                                Circle().fill(.white).frame(width: 5, height: 5)
                                Text(status.label)
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(status.color.opacity(0.9), in: Capsule())
                            .padding(6)
                        }

                    Text(place.localizedName)
                        .font(.title3.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)

                    Text(status.summary)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(status.color)

                    infoLine(symbol: "mappin.and.ellipse", text: place.address.components(separatedBy: ",").first ?? place.address)
                    if let distance = store.distanceText(to: place) {
                        infoLine(symbol: "location.fill", text: distance)
                    }
                    if let rating = store.rating(for: place) {
                        HStack(spacing: 4) {
                            Image(systemName: "star.fill").foregroundStyle(.yellow)
                            Text(String(format: "%.1f", rating.rating)).fontWeight(.semibold)
                            Text("(\(rating.reviewCount))").foregroundStyle(.secondary)
                        }
                        .font(.footnote)
                    }

                    if !amenities.isEmpty {
                        FlowLayoutLabels(amenities: amenities)
                    }

                    Button {
                        openDirections()
                    } label: {
                        Label("button.directions".localized, systemImage: "figure.walk")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)
                    .disabled(coordinate == nil)

                    Button {
                        store.toggleFavorite(place)
                        WKInterfaceDevice.current().play(.click)
                    } label: {
                        Label(
                            store.isFavorite(place) ? "place.remove_saved".localized : "place.save".localized,
                            systemImage: store.isFavorite(place) ? "heart.fill" : "heart"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .tint(.pink)

                    NavigationLink {
                        WatchWeeklyHoursView(place: place)
                    } label: {
                        Label("watch.weekly_hours".localized, systemImage: "clock")
                            .frame(maxWidth: .infinity)
                    }

                    if coordinate != nil {
                        NavigationLink {
                            WatchMapPage(focus: place)
                        } label: {
                            Label("tab.map".localized, systemImage: "map")
                                .frame(maxWidth: .infinity)
                        }
                    }

                    Button {
                        WatchConnectivityManager.shared.sendLocationToPhone(place) { result in
                            handoffMessage = (result == .unavailable ? "watch.iphone.unavailable" : "watch.iphone.sent").localized
                            WKInterfaceDevice.current().play(result == .unavailable ? .failure : .success)
                        }
                    } label: {
                        Label("watch.show_on_iphone".localized, systemImage: "iphone")
                            .frame(maxWidth: .infinity)
                    }

                    if let handoffMessage {
                        Text(handoffMessage)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    if !place.localizedDescription.isEmpty {
                        Text(place.localizedDescription)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.top, 4)
                    }
                }
                .padding(.horizontal, 4)
            }
        }
        .navigationTitle(place.localizedName)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func infoLine(symbol: String, text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: symbol)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .frame(width: 14)
            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    /// Walking directions in Apple Maps (opens on the Watch).
    private func openDirections() {
        guard let coordinate else { return }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
        item.name = place.localizedName
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
    }
}

/// Amenity chips that wrap onto new lines.
private struct FlowLayoutLabels: View {
    let amenities: [AmenityListFilterOption]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { chips }
            VStack(alignment: .leading, spacing: 6) { chips }
        }
    }

    @ViewBuilder
    private var chips: some View {
        ForEach(amenities, id: \.self) { option in
            Label(option.localizedTitle, systemImage: option.systemImageName)
                .font(.system(size: 11, weight: .medium))
                .labelStyle(.titleAndIcon)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.14), in: Capsule())
                .fixedSize()
        }
    }
}

// MARK: - Weekly hours

struct WatchWeeklyHoursView: View {
    let place: POPOSLocation

    private var days: [POPOSDayHours?] {
        POPOSHoursStatus.dayValues(LocationOverrides.effectiveHours(for: place))
    }

    private var todayIndex: Int {
        POPOSHoursStatus.sanFranciscoCalendar.component(.weekday, from: Date()) - 1
    }

    private var dayNames: [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: LanguageManager.shared.effectiveLanguage)
        return calendar.weekdaySymbols
    }

    private func text(for day: POPOSDayHours?) -> String {
        switch day {
        case nil: return "—"
        case .closed?: return "status.closed".localized
        case .open24Hours?: return "status.open_24_7".localized
        case .timeRange(let open, let close)?:
            return "\(POPOSWeeklyHoursSchedule.formatMinutes(open)) – \(POPOSWeeklyHoursSchedule.formatMinutes(close))"
        }
    }

    var body: some View {
        List {
            ForEach(0..<7, id: \.self) { index in
                let order = (index + 1) % 7   // Monday first
                VStack(alignment: .leading, spacing: 2) {
                    Text(dayNames[order])
                        .font(.caption)
                        .foregroundStyle(order == todayIndex ? Color.accentColor : .secondary)
                    Text(text(for: days[order]))
                        .font(.footnote.weight(order == todayIndex ? .bold : .regular))
                }
                .listRowBackground(order == todayIndex ? Color.accentColor.opacity(0.18) : Color.clear)
            }
        }
        .navigationTitle("watch.weekly_hours".localized)
    }
}
