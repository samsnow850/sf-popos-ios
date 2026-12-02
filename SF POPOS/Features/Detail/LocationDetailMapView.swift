import MapKit
import SwiftUI

/// A close-up of one place using the same OpenFreeMap styles and pin artwork as the Map tab.
struct LocationDetailMapView: View {
    let locationID: UUID
    let latitude: Double
    let longitude: Double
    let name: String
    let isOpen: Bool

    @Environment(\.colorScheme) private var colorScheme
    @State private var command: POPOSMapCommand?

    var body: some View {
        let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        POPOSMapLibreView(
            pins: [POPOSMapPin(id: locationID, coordinate: coordinate, isOpen: isOpen, name: name)],
            selectedID: locationID,
            mapType: .standard,
            isDark: colorScheme == .dark,
            showsUserLocation: false,
            bottomInset: 0,
            initialRegion: MKCoordinateRegion(center: coordinate, latitudinalMeters: 750, longitudinalMeters: 750),
            command: command,
            onSelect: { _ in },
            onRegionChange: { _ in },
            detailZoom: 15.6
        )
        .id(coordinate.latitude.description + "," + coordinate.longitude.description)
        .accessibilityLabel(Text(name))
        .overlay(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                zoomButton("Zoom In", icon: "plus", delta: 1)
                Divider().frame(width: 24)
                zoomButton("Zoom Out", icon: "minus", delta: -1)
            }
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
            .padding(.trailing, 8)
            .padding(.bottom, 34)
        }
    }

    private func zoomButton(_ title: LocalizedStringKey, icon: String, delta: Double) -> some View {
        Button {
            command = POPOSMapCommand(kind: .zoomBy(delta))
        } label: {
            Label(title, systemImage: icon)
                .labelStyle(.iconOnly)
                .font(.subheadline.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
