import SwiftUI
import POPOSShared
import CoreLocation
import MapKit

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

struct TripPlannerView: View {
    @ObservedObject var locationManager: LocationManager
    let onViewDetails: (POPOSLocation) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var duration: POPOSTripDuration = .sixty
    @State private var environment: POPOSDiscoveryEnvironment = .any
    @State private var fallbackLocation: POPOSLocation?
    @State private var plan: POPOSTripPlan?
    @State private var attempted = false
    @State private var planNotice: String?

    private var start: POPOSDiscoveryCoordinate? {
        if let fallbackLocation, let lat = fallbackLocation.latitude, let lon = fallbackLocation.longitude { return .init(latitude: lat, longitude: lon) }
        if let coordinate = locationManager.location?.coordinate { return .init(latitude: coordinate.latitude, longitude: coordinate.longitude) }
        return nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("I have") { Picker("Duration", selection: $duration) { ForEach(POPOSTripDuration.allCases, id: \.self) { Text("\($0.rawValue) minutes").tag($0) } }.pickerStyle(.segmented) }
                Section("Preference") { Picker("Environment", selection: $environment) { Text("Any").tag(POPOSDiscoveryEnvironment.any); Text("Indoor").tag(POPOSDiscoveryEnvironment.indoor); Text("Outdoor").tag(POPOSDiscoveryEnvironment.outdoor); Text("Accessible").tag(POPOSDiscoveryEnvironment.accessible) } }
                Section("Starting point") {
                    Picker("Start", selection: $fallbackLocation) {
                        if locationManager.location != nil { Text("Current location").tag(nil as POPOSLocation?) }
                        else { Text("Choose a place").tag(nil as POPOSLocation?) }
                        ForEach(LocationOverrides.publicCatalog().filter { $0.latitude != nil && $0.longitude != nil }) { Text($0.localizedName).tag($0 as POPOSLocation?) }
                    }
                }
                Section { Button("Create my walk") { generate() }.disabled(start == nil).frame(maxWidth: .infinity) }
                if let planNotice { Section { Label(planNotice, systemImage: "location.circle") } }
                if attempted && plan == nil { Section { ContentUnavailableView("No route fits these options", systemImage: "clock.badge.xmark", description: Text("Try a longer duration, another starting place, or Any preference.")) } }
                if let plan { plannerMap(plan); planSection(plan) }
            }
            .navigationTitle("Plan a walk")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
        }
        .accessibilityIdentifier("trip-planner-sheet")
    }

    private func planSection(_ value: POPOSTripPlan) -> some View {
        Section("Your \(value.totalMinutes)-minute outing") {
            ForEach(Array(value.stops.enumerated()), id: \.element.id) { index, stop in
                VStack(alignment: .leading, spacing: 8) { Text("\(index + 1). \(stop.location.localizedName)").font(.headline); Text("About \(stop.walkingMinutes) min walk · \(stop.visitMinutes) min visit").font(.caption).foregroundStyle(.secondary); Text(stop.reasons.filter { !$0.hasPrefix("About") }.prefix(2).joined(separator: " · ")).font(.caption2).foregroundStyle(.secondary); HStack { Button("View stop") { dismiss(); onViewDetails(stop.location) }; Button(index + 1 < value.stops.count ? "Directions to next" : "Directions") { POPOSDirectionsHelper.openAppleMaps(for: index + 1 < value.stops.count ? value.stops[index + 1].location : stop.location) } } }
                .swipeActions { Button(role: .destructive) { plan = POPOSTripPlanner.removing(stop.id, from: value) } label: { Label("Remove", systemImage: "trash") } }
            }
            Button { value.stops.first.map { POPOSDirectionsHelper.openAppleMaps(for: $0.location) } } label: { Label("Start directions", systemImage: "figure.walk") }
            Button("Regenerate") { generate() }
        }
    }

    private func plannerMap(_ value: POPOSTripPlan) -> some View {
        Section("Approximate route") {
            Map {
                ForEach(Array(value.stops.enumerated()), id: \.element.id) { index, stop in
                    if let lat = stop.location.latitude, let lon = stop.location.longitude { Marker("\(index + 1). \(stop.location.localizedName)", coordinate: .init(latitude: lat, longitude: lon)) }
                }
                let points = [start].compactMap { $0 }.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) } + value.stops.compactMap { stop in guard let lat = stop.location.latitude, let lon = stop.location.longitude else { return nil }; return CLLocationCoordinate2D(latitude: lat, longitude: lon) }
                MapPolyline(coordinates: points).stroke(.blue.opacity(0.65), style: StrokeStyle(lineWidth: 3, dash: [6, 5]))
            }.frame(height: 240)
            Text("Straight connectors are estimates, not street-level routes.").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func generate() {
        attempted = true
        planNotice = nil
        guard let start else { return }
        let locations = LocationOverrides.publicCatalog()
        plan = POPOSTripPlanner.generate(locations: locations, start: start, duration: duration, visitedIDs: VisitedManager.shared.visitedIDs, environment: environment)

        guard plan == nil, fallbackLocation == nil, locationManager.location != nil else { return }
        let possibleStarts = locations.filter { $0.latitude != nil && $0.longitude != nil }.sorted {
            (POPOSDiscoveryEngine.walkingMinutes(from: start, to: $0) ?? .max) < (POPOSDiscoveryEngine.walkingMinutes(from: start, to: $1) ?? .max)
        }
        for candidate in possibleStarts {
            guard let latitude = candidate.latitude, let longitude = candidate.longitude else { continue }
            let candidateStart = POPOSDiscoveryCoordinate(latitude: latitude, longitude: longitude)
            if let candidatePlan = POPOSTripPlanner.generate(locations: locations, start: candidateStart, duration: duration, visitedIDs: VisitedManager.shared.visitedIDs, environment: environment) {
                fallbackLocation = candidate
                plan = candidatePlan
                planNotice = "Your current location is outside this walk’s time limit, so the route starts at \(candidate.localizedName)."
                break
            }
        }
    }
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

