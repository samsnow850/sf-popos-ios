//
//  WatchMapPage.swift
//  SF POPOS Watch Watch App
//
//  Map of every space: green pins are open, red are closed.
//

import MapKit
import POPOSShared
import SwiftUI

struct WatchMapPage: View {
    @EnvironmentObject private var store: WatchStore
    var focus: POPOSLocation?

    @State private var selected: POPOSLocation?

    /// A fixed starting camera (binding the position to state makes the Map re-publish in a loop on watchOS).
    private var initialPosition: MapCameraPosition {
        if let focus, let coordinate = coordinate(focus) {
            return .region(MKCoordinateRegion(center: coordinate, span: MKCoordinateSpan(latitudeDelta: 0.004, longitudeDelta: 0.004)))
        }
        return .region(MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 37.7905, longitude: -122.3995),
            span: MKCoordinateSpan(latitudeDelta: 0.018, longitudeDelta: 0.018)
        ))
    }

    private func coordinate(_ place: POPOSLocation) -> CLLocationCoordinate2D? {
        guard let lat = place.latitude, let lon = place.longitude else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    var body: some View {
        if focus == nil {
            NavigationStack { map.navigationTitle("tab.map".localized) }
        } else {
            map
        }
    }

    private var map: some View {
        Map(initialPosition: initialPosition) {
            UserAnnotation()
            ForEach(focus.map { [$0] } ?? store.places) { place in
                if let coordinate = coordinate(place) {
                    let status = store.status(for: place)
                    Annotation(place.localizedName, coordinate: coordinate, anchor: .bottom) {
                        Button {
                            selected = place
                        } label: {
                            Image(systemName: "mappin.circle.fill")
                                .font(.system(size: place == selected ? 26 : 20))
                                .foregroundStyle(.white, status.color)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .mapStyle(.standard(elevation: .flat))
        .navigationDestination(item: $selected) { WatchPlaceDetailView(place: $0) }
    }
}
