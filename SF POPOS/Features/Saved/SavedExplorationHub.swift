import SwiftUI
import MapKit
import POPOSShared

struct SavedExplorationHub: View {
    private enum Destination: String, CaseIterable { case overview = "Overview", want = "Want to Visit", visited = "Visited", collections = "Collections" }
    @State private var destination: Destination = .overview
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
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { collections.startSync() }
        }
    }

    @ViewBuilder private var content: some View {
        switch destination {
        case .overview: overview
        case .want: locationList(favorites.getVisibleFavoriteLocations(), emptyTitle: "No places to visit yet")
        case .visited: locationList(visited.getVisitedLocations().filter { !LocationOverrides.isHidden($0) }, emptyTitle: "No visited places yet")
        case .collections: SavedCollectionsView()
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
            }.padding()
        }
    }

    private func overviewButton(_ title: String, count: Int, icon: String, destination value: Destination) -> some View {
        Button { destination = value } label: { HStack { Label(title, systemImage: icon); Spacer(); Text("\(count)").foregroundStyle(.secondary); Image(systemName: "chevron.right") }.padding().background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(.plain)
    }

    private func locationList(_ values: [POPOSLocation], emptyTitle: String) -> some View {
        Group { if values.isEmpty { ContentUnavailableView(emptyTitle, systemImage: "mappin.slash") } else { List(values) { value in NavigationLink(value.localizedName) { LocationDetailView(location: value) } } } }
    }
}

/// Manages custom collections: create, rename, delete, and open. Reached from the Favorites tab.
struct SavedCollectionsView: View {
    @ObservedObject private var manager = SavedCollectionManager.shared
    @State private var showCreate = false
    @State private var newName = ""
    @State private var renaming: SavedPlaceCollection?
    @State private var editedName = ""
    @State private var pendingDelete: SavedPlaceCollection?
    @State private var error: String?

    var body: some View {
        Group {
            if manager.collections.isEmpty {
                ContentUnavailableView {
                    Label("collections.empty.title".localized, systemImage: "square.stack.3d.up")
                } description: {
                    Text("collections.empty.message".localized)
                } actions: {
                    Button("collections.new".localized) { startCreate() }
                        .buttonStyle(.bordered)
                }
            } else {
                List {
                    ForEach(manager.collections) { value in
                        NavigationLink {
                            SavedCollectionDetail(collection: value)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(value.name)
                                Text(value.locationIDs.count == 1 ? "collections.place_count.one".localized : "collections.place_count.other".localized(with: value.locationIDs.count))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button { pendingDelete = value } label: { Label("collections.delete".localized, systemImage: "trash") }
                                .tint(.red)
                            Button { startRename(value) } label: { Label("collections.rename".localized, systemImage: "pencil") }
                                .tint(.gray)
                        }
                        .contextMenu {
                            Button { startRename(value) } label: { Label("collections.rename".localized, systemImage: "pencil") }
                            Button(role: .destructive) { pendingDelete = value } label: { Label { Text("collections.delete".localized) } icon: { Image.redTrash } }
                        }
                    }
                }
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .navigationTitle("collections.title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { startCreate() } label: {
                    Image(systemName: "plus")
                        .foregroundColor(.primary)
                }
                .accessibilityLabel("collections.new".localized)
            }
        }
        .neutralAlerts { host in
            host
                .alert("collections.new".localized, isPresented: $showCreate) {
                    TextField("collections.name_placeholder".localized, text: $newName)
                    Button("collections.create".localized) { do { _ = try manager.create(name: newName) } catch { self.error = error.localizedDescription } }
                    Button("button.cancel".localized, role: .cancel) {}
                }
                .alert("collections.rename_title".localized, isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                    TextField("collections.name_placeholder".localized, text: $editedName)
                    Button("collections.save".localized) {
                        guard let value = renaming else { return }
                        do { try manager.rename(id: value.id, name: editedName) } catch { self.error = error.localizedDescription }
                    }
                    Button("button.cancel".localized, role: .cancel) {}
                }
                .alert("collections.delete_confirm_title".localized(with: pendingDelete?.name ?? ""), isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }), presenting: pendingDelete) { value in
                    Button("collections.delete_collection".localized, role: .destructive) { manager.delete(id: value.id) }
                    Button("button.cancel".localized, role: .cancel) {}
                } message: { _ in
                    Text("collections.delete_message".localized)
                }
                .alert("collections.update_error".localized, isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                    Button("button.ok".localized, role: .cancel) {}
                } message: { Text(error ?? "") }
        }
        .onAppear { manager.startSync() }
    }

    private func startCreate() {
        newName = ""
        showCreate = true
    }

    private func startRename(_ value: SavedPlaceCollection) {
        editedName = value.name
        renaming = value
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
    private var coordinates: [(location: POPOSLocation, coordinate: CLLocationCoordinate2D)] {
        locations.compactMap { value in
            guard let lat = value.latitude, let lon = value.longitude else { return nil }
            return (value, CLLocationCoordinate2D(latitude: lat, longitude: lon))
        }
    }

    /// Region that fits every place in the collection, with some padding.
    private var cameraPosition: MapCameraPosition {
        let points = coordinates.map(\.coordinate)
        guard let first = points.first else { return .automatic }
        guard points.count > 1 else {
            return .region(MKCoordinateRegion(center: first, span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)))
        }
        let rect = points.dropFirst().reduce(MKMapRect(origin: MKMapPoint(first), size: MKMapSize(width: 0, height: 0))) { rect, point in
            rect.union(MKMapRect(origin: MKMapPoint(point), size: MKMapSize(width: 0, height: 0)))
        }
        var region = MKCoordinateRegion(rect)
        region.span.latitudeDelta = max(region.span.latitudeDelta * 1.4, 0.005)
        region.span.longitudeDelta = max(region.span.longitudeDelta * 1.4, 0.005)
        return .region(region)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Kept outside the List: a Map inside a list row often renders blank.
            if !coordinates.isEmpty {
                Map(initialPosition: cameraPosition) {
                    ForEach(coordinates, id: \.location.id) { item in
                        Marker(item.location.localizedName, coordinate: item.coordinate)
                    }
                }
                .frame(height: 240)
                // Map content draws into the safe area by default; clip it so the nav bar doesn't cover it.
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .id(coordinates.map(\.location.id))
            }
            collectionList
        }
        .navigationTitle(current.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Menu {
                Button { editedName = current.name; showRename = true } label: { Label("collections.rename".localized, systemImage: "pencil") }
                Button(role: .destructive) { showDelete = true } label: { Label { Text("collections.delete_collection".localized) } icon: { Image.redTrash } }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .foregroundColor(.primary)
            }
            .tint(.primary)
            .accessibilityLabel("collections.options".localized)
        }
        .neutralAlerts { host in
            host
                .alert("collections.rename_title".localized, isPresented: $showRename) { TextField("collections.name_placeholder".localized, text: $editedName); Button("collections.save".localized) { do { try manager.rename(id: current.id, name: editedName) } catch { self.error = error.localizedDescription } }; Button("button.cancel".localized, role: .cancel) {} }
                .alert("collections.delete_confirm_title".localized(with: current.name), isPresented: $showDelete) { Button("collections.delete_collection".localized, role: .destructive) { manager.delete(id: current.id); dismiss() }; Button("button.cancel".localized, role: .cancel) {} } message: { Text("collections.delete_message".localized) }
                .alert("collections.update_error".localized, isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("button.ok".localized, role: .cancel) {} } message: { Text(error ?? "") }
        }
    }

    private var collectionList: some View {
        List {
            if locations.isEmpty {
                Text("collections.detail_empty".localized)
                    .foregroundStyle(.secondary)
            }
            ForEach(locations) { value in
                NavigationLink(value.localizedName) { LocationDetailView(location: value) }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button { manager.toggle(locationID: value.id, in: current.id) } label: { Label("collections.remove".localized, systemImage: "minus.circle") }
                            .tint(.red)
                    }
            }
        }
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
        case 0: return "collections.add_to".localized
        case 1: return containing[0].name
        default: return "collections.in_count".localized(with: containing.count)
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
            Button { newName = ""; showCreate = true } label: { Label { Text("collections.new_ellipsis".localized).foregroundStyle(Color.primary) } icon: { Image(systemName: "folder.badge.plus").foregroundStyle(Color.primary) } }
        } label: {
            Label {
                Text(title).foregroundStyle(Color.primary)
            } icon: {
                Image(systemName: containing.isEmpty ? "square.stack.3d.up" : "square.stack.3d.up.fill")
                    .foregroundStyle(Color.primary)
            }
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(containing.isEmpty ? Color(.systemBackground) : Color.accentColor.opacity(0.12))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(containing.isEmpty ? Color(.systemGray4) : Color.accentColor.opacity(0.45), lineWidth: 1)
                )
        }
        .tint(.primary)
        .accessibilityIdentifier("add-to-collection-button")
        .neutralAlerts { host in
            host
                .alert("collections.new".localized, isPresented: $showCreate) {
                    TextField("collections.name_placeholder".localized, text: $newName)
                    Button("collections.create".localized) { create() }
                    Button("button.cancel".localized, role: .cancel) { newName = "" }
                } message: {
                    Text("collections.new_alert_message".localized(with: location.localizedName))
                }
                .alert("collections.create_error".localized, isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                    Button("button.ok".localized, role: .cancel) { error = nil }
                } message: { Text(error ?? "") }
        }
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

private extension Image {
    /// Menus render SF Symbols monochrome and ignore SwiftUI colors, so bake the red into the image.
    static var redTrash: Image {
        let symbol = UIImage(systemName: "trash")?.withTintColor(.systemRed, renderingMode: .alwaysOriginal)
        return symbol.map { Image(uiImage: $0) } ?? Image(systemName: "trash")
    }
}
