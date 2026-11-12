import SwiftUI
import POPOSShared

struct SmartSurpriseSheet: View {
    @ObservedObject var locationManager: LocationManager
    let onViewDetails: (POPOSLocation) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var category: POPOSDiscoveryCategory?
    @State private var result: POPOSRecommendation?
    @State private var shown: Set<UUID> = []
    @State private var noResultMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if let result { resultView(result) }
                else { categoryList }
            }
            .navigationTitle("Surprise Me")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.large])
        .accessibilityIdentifier("smart-surprise-sheet")
    }

    private var categoryList: some View {
        List {
            if let noResultMessage { Text(noResultMessage).foregroundStyle(.secondary) }
            ForEach(POPOSDiscoveryCategory.allCases, id: \.self) { item in
                Button { choose(item) } label: {
                    Label(categoryTitle(item), systemImage: categoryIcon(item))
                        .font(.headline).padding(.vertical, 8)
                }
            }
        }
    }

    private func resultView(_ value: POPOSRecommendation) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                let request = POPOSImageRequest.card(for: value.location)
                Group { if request.isEmpty { LocationImagePlaceholderView() } else { POPOSPhotoView(request: request) } }
                    .frame(height: 240).clipped().clipShape(RoundedRectangle(cornerRadius: 18))
                Text(value.location.localizedName).font(.largeTitle.bold())
                Text(value.reasons.joined(separator: " · ")).foregroundStyle(.secondary)
                VerificationLabel(location: value.location)
                Button { POPOSDirectionsHelper.openAppleMaps(for: value.location) } label: { Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond.fill").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
                .foregroundStyle(Color(uiColor: .systemBackground))
                Button { dismiss(); onViewDetails(value.location) } label: { Text("View details").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
                Button("Try another") { if let category { choose(category) } }.frame(maxWidth: .infinity)
            }.padding()
        }
    }

    private func choose(_ item: POPOSDiscoveryCategory) {
        category = item
        let location = locationManager.location.map { POPOSDiscoveryCoordinate(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude) }
        let values = POPOSDiscoveryEngine.recommendations(locations: LocationOverrides.publicCatalog(), context: .init(coordinate: location, visitedIDs: VisitedManager.shared.visitedIDs, category: item, excludingIDs: shown), limit: 1)
        result = values.first
        noResultMessage = result == nil ? "No open place matches right now. Try again during normal business hours." : nil
        if let id = result?.id { shown.insert(id) }
    }

    private func categoryTitle(_ value: POPOSDiscoveryCategory) -> String { switch value { case .nearMe: "Near me"; case .openNow: "Open now"; case .somewhereNew: "Somewhere new"; case .rooftop: "Rooftop"; case .quietLunch: "Quiet lunch spot"; case .accessible: "Accessible"; case .indoorEscape: "Indoor escape" } }
    private func categoryIcon(_ value: POPOSDiscoveryCategory) -> String { switch value { case .nearMe: "location.fill"; case .openNow: "clock.fill"; case .somewhereNew: "sparkles"; case .rooftop: "building.2.crop.circle"; case .quietLunch: "fork.knife"; case .accessible: "figure.roll"; case .indoorEscape: "house.fill" } }
}

struct VerificationLabel: View {
    let location: POPOSLocation
    var body: some View {
        if let value = LocationOverrides.override(for: location.name), let date = value.lastVerifiedAt {
            Label(text(date: date, source: value.verificationSource), systemImage: "checkmark.seal.fill").font(.caption).foregroundStyle(.secondary)
        }
    }
    private func text(date: Date, source: POPOSVerificationSource?) -> String {
        let days = max(0, Calendar.current.dateComponents([.day], from: date, to: Date()).day ?? 0)
        let age = days == 0 ? "today" : days == 1 ? "yesterday" : "\(days) days ago"
        return source == .communityReport ? "Reported open \(age)" : "Verified \(age)"
    }
}
