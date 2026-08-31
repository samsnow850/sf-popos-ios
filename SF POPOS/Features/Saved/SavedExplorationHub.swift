import SwiftUI
import MapKit
import POPOSShared

struct SavedExplorationHub: View {
    private enum Destination: String, CaseIterable { case overview = "Overview", want = "Want to Visit", visited = "Visited", collections = "Collections" }
    @State private var destination: Destination = .overview
    @State private var showCreate = false
    @State private var collectionName = ""
    @State private var error: String?
    @State private var showPlanner = false
    @State private var selectedLocation: POPOSLocation?
    @StateObject private var locationManager = LocationManager()
    @ObservedObject private var favorites = FavoritesManager.shared
    @ObservedObject private var visited = VisitedManager.shared
    @ObservedObject private var collections = SavedCollectionManager.shared

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("Saved section", selection: $destination) { ForEach(Destination.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                    .pickerStyle(.segmented).padding(.horizontal)
                content
            }
            .navigationTitle("Saved")
            .toolbar { if destination == .collections { Button { showCreate = true } label: { Image(systemName: "plus") } } }
            .alert("New collection", isPresented: $showCreate) {
                TextField("Name", text: $collectionName)
                Button("Create") { do { _ = try collections.create(name: collectionName); collectionName = "" } catch { self.error = error.localizedDescription } }
                Button("Cancel", role: .cancel) { collectionName = "" }
            }
            .alert("Couldn’t update collections", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("OK", role: .cancel) { error = nil } } message: { Text(error ?? "") }
            .onAppear { collections.startSync() }
            .sheet(isPresented: $showPlanner) { TripPlannerView(locationManager: locationManager) { selectedLocation = $0 } }
            .sheet(item: $selectedLocation) { LocationDetailView(location: $0) }
        }
    }

    @ViewBuilder private var content: some View {
        switch destination {
        case .overview: overview
        case .want: locationList(favorites.getVisibleFavoriteLocations(), emptyTitle: "No places to visit yet")
        case .visited: locationList(visited.getVisitedLocations().filter { !LocationOverrides.isHidden($0) }, emptyTitle: "No visited places yet")
        case .collections: collectionList
        }
    }

    private var overview: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    Text("\(visited.visitedIDs.count) of \(LocationOverrides.publicCatalog().count) spaces explored").font(.title2.bold())
                    ProgressView(value: Double(visited.visitedIDs.count), total: Double(max(1, LocationOverrides.publicCatalog().count)))
                    Text("Keep exploring at your own pace.").font(.subheadline).foregroundStyle(.secondary)
                }.padding().background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
                overviewButton("Want to Visit", count: favorites.favoriteIDs.count, icon: "heart.fill", destination: .want)
                overviewButton("Visited", count: visited.visitedIDs.count, icon: "checkmark.circle.fill", destination: .visited)
                overviewButton("Collections", count: collections.collections.count, icon: "square.stack.3d.up.fill", destination: .collections)
                Button { showPlanner = true } label: { Label("Plan a walk", systemImage: "figure.walk").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
            }.padding()
        }
    }

    private func overviewButton(_ title: String, count: Int, icon: String, destination value: Destination) -> some View {
        Button { destination = value } label: { HStack { Label(title, systemImage: icon); Spacer(); Text("\(count)").foregroundStyle(.secondary); Image(systemName: "chevron.right") }.padding().background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(.plain)
    }

    private func locationList(_ values: [POPOSLocation], emptyTitle: String) -> some View {
        Group { if values.isEmpty { ContentUnavailableView(emptyTitle, systemImage: "mappin.slash") } else { List(values) { value in NavigationLink(value.localizedName) { LocationDetailView(location: value) } } } }
    }

    private var collectionList: some View {
        Group {
            if collections.collections.isEmpty { ContentUnavailableView("No custom collections", systemImage: "square.stack.3d.up", description: Text("Create lists such as Lunch, Rooftops, or Take friends.")) }
            else { List { ForEach(collections.collections) { value in NavigationLink { SavedCollectionDetail(collection: value) } label: { VStack(alignment: .leading) { Text(value.name); Text("\(value.locationIDs.count) places").font(.caption).foregroundStyle(.secondary) } } }.onDelete { offsets in offsets.map { collections.collections[$0].id }.forEach(collections.delete) } } }
        }
    }
}

private struct SavedCollectionDetail: View {
    let collection: SavedPlaceCollection
    @ObservedObject private var manager = SavedCollectionManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var showRename = false
    @State private var showDelete = false
    @State private var editedName = ""
    @State private var error: String?
    private var current: SavedPlaceCollection { manager.collections.first(where: { $0.id == collection.id }) ?? collection }
    private var locations: [POPOSLocation] { LocationOverrides.publicCatalog().filter { current.locationIDs.contains($0.id) } }
    var body: some View {
        List {
            if !locations.isEmpty {
                Map { ForEach(locations) { value in if let lat = value.latitude, let lon = value.longitude { Marker(value.localizedName, coordinate: .init(latitude: lat, longitude: lon)) } } }.frame(height: 240).listRowInsets(EdgeInsets())
            }
            ForEach(locations) { value in NavigationLink(value.localizedName) { LocationDetailView(location: value) } }
        }
        .navigationTitle(current.name)
        .toolbar { Menu { Button("Rename") { editedName = current.name; showRename = true }; Button("Delete collection", role: .destructive) { showDelete = true } } label: { Image(systemName: "ellipsis.circle") } }
        .alert("Rename collection", isPresented: $showRename) { TextField("Name", text: $editedName); Button("Save") { do { try manager.rename(id: current.id, name: editedName) } catch { self.error = error.localizedDescription } }; Button("Cancel", role: .cancel) {} }
        .confirmationDialog("Delete \(current.name)?", isPresented: $showDelete, titleVisibility: .visible) { Button("Delete collection", role: .destructive) { manager.delete(id: current.id); dismiss() }; Button("Cancel", role: .cancel) {} } message: { Text("The collection will be deleted. Favorites, visits, and places are not affected.") }
        .alert("Couldn’t update collection", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("OK", role: .cancel) {} } message: { Text(error ?? "") }
    }
}

struct AddToCollectionMenu: View {
    let location: POPOSLocation
    @ObservedObject private var manager = SavedCollectionManager.shared
    @State private var showCreate = false
    @State private var newName = ""
    @State private var error: String?

    private var containing: [SavedPlaceCollection] { manager.collections.filter { $0.locationIDs.contains(location.id) } }

    private var title: String {
        switch containing.count {
        case 0: return "Add to collection"
        case 1: return containing[0].name
        default: return "In \(containing.count) collections"
        }
    }

    var body: some View {
        Menu {
            ForEach(manager.collections) { value in
                Button { manager.toggle(locationID: location.id, in: value.id) } label: {
                    Label(value.name, systemImage: value.locationIDs.contains(location.id) ? "checkmark" : "plus")
                }
            }
            if !manager.collections.isEmpty { Divider() }
            Button { newName = ""; showCreate = true } label: { Label("New collection…", systemImage: "folder.badge.plus") }
        } label: {
            Label(title, systemImage: containing.isEmpty ? "square.stack.3d.up" : "square.stack.3d.up.fill")
                .font(.subheadline)
                .fontWeight(.medium)
                .lineLimit(1)
                .foregroundColor(containing.isEmpty ? .accentColor : .white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(containing.isEmpty ? Color(.systemGray6) : Color.accentColor)
                .cornerRadius(10)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(containing.isEmpty ? Color(.systemGray4) : Color.clear, lineWidth: 0.5)
                )
        }
        .accessibilityIdentifier("add-to-collection-button")
        .alert("New collection", isPresented: $showCreate) {
            TextField("Name", text: $newName)
            Button("Create") { create() }
            Button("Cancel", role: .cancel) { newName = "" }
        } message: {
            Text("\(location.localizedName) will be added to this collection.")
        }
        .alert("Couldn’t create collection", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
        .onAppear { manager.startSync() }
    }

    private func create() {
        do {
            let value = try manager.create(name: newName)
            manager.toggle(locationID: location.id, in: value.id)
            newName = ""
        } catch {
            self.error = error.localizedDescription
        }
    }
}
