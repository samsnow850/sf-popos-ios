import Foundation
import FirebaseAuth
import FirebaseFirestore

struct SavedPlaceCollection: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var locationIDs: Set<UUID>
    var createdAt: Date
    var updatedAt: Date
    var sortIndex: Int
}

@MainActor
final class SavedCollectionManager: ObservableObject {
    static let shared = SavedCollectionManager()
    @Published private(set) var collections: [SavedPlaceCollection] = []
    @Published private(set) var syncError: String?

    private let storageKey = "savedPlaceCollections.v1"
    private let db = Firestore.firestore()
    private var listener: ListenerRegistration?

    private init() { loadLocal() }

    @discardableResult
    func create(name: String) throws -> SavedPlaceCollection {
        let normalized = try validatedName(name, excluding: nil)
        let now = Date()
        let value = SavedPlaceCollection(id: UUID(), name: normalized, locationIDs: [], createdAt: now, updatedAt: now, sortIndex: collections.count)
        collections.append(value); persistAndSync(value); return value
    }

    func rename(id: UUID, name: String) throws {
        guard let index = collections.firstIndex(where: { $0.id == id }) else { return }
        collections[index].name = try validatedName(name, excluding: id)
        collections[index].updatedAt = Date(); persistAndSync(collections[index])
    }

    func delete(id: UUID) {
        collections.removeAll { $0.id == id }; saveLocal()
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let ref = db.collection("users").document(uid).collection("collections").document(id.uuidString)
        ref.collection("items").getDocuments { snapshot, _ in
            snapshot?.documents.forEach { $0.reference.delete() }
            ref.delete()
        }
    }

    func toggle(locationID: UUID, in collectionID: UUID) {
        guard let index = collections.firstIndex(where: { $0.id == collectionID }) else { return }
        let removed = collections[index].locationIDs.contains(locationID)
        if removed { collections[index].locationIDs.remove(locationID) }
        else { collections[index].locationIDs.insert(locationID) }
        collections[index].updatedAt = Date(); persistAndSync(collections[index])
        guard removed, let uid = Auth.auth().currentUser?.uid else { return }
        db.collection("users").document(uid).collection("collections").document(collectionID.uuidString)
            .collection("items").document(locationID.uuidString).delete()
    }

    func startSync() {
        listener?.remove(); listener = nil
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let ref = db.collection("users").document(uid).collection("collections")
        collections.forEach(sync)
        listener = ref.addSnapshotListener { [weak self] snapshot, error in
            guard let self else { return }
            if let error { Task { @MainActor in self.syncError = error.localizedDescription }; return }
            snapshot?.documents.forEach { document in
                guard let id = UUID(uuidString: document.documentID), let name = document.data()["name"] as? String else { return }
                document.reference.collection("items").getDocuments { items, _ in
                    let ids = Set(items?.documents.compactMap { UUID(uuidString: $0.documentID) } ?? [])
                    Task { @MainActor in self.mergeRemote(id: id, name: name, ids: ids, data: document.data()) }
                }
            }
        }
    }

    private func sync(_ value: SavedPlaceCollection) {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let ref = db.collection("users").document(uid).collection("collections").document(value.id.uuidString)
        ref.setData(["name": value.name, "createdAt": Timestamp(date: value.createdAt), "updatedAt": Timestamp(date: value.updatedAt), "sortIndex": value.sortIndex], merge: true)
        value.locationIDs.forEach { id in ref.collection("items").document(id.uuidString).setData(["locationId": id.uuidString, "addedAt": Timestamp(date: Date())], merge: true) }
    }

    private func mergeRemote(id: UUID, name: String, ids: Set<UUID>, data: [String: Any]) {
        if let index = collections.firstIndex(where: { $0.id == id }) {
            collections[index].locationIDs.formUnion(ids)
            if let updated = data["updatedAt"] as? Timestamp, updated.dateValue() > collections[index].updatedAt { collections[index].name = name; collections[index].updatedAt = updated.dateValue() }
        } else {
            collections.append(.init(id: id, name: name, locationIDs: ids, createdAt: (data["createdAt"] as? Timestamp)?.dateValue() ?? Date(), updatedAt: (data["updatedAt"] as? Timestamp)?.dateValue() ?? Date(), sortIndex: data["sortIndex"] as? Int ?? collections.count))
        }
        collections.sort { $0.sortIndex < $1.sortIndex }; saveLocal()
    }

    private func validatedName(_ raw: String, excluding id: UUID?) throws -> String {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...40).contains(name.count) else { throw CollectionError.invalidName }
        guard !collections.contains(where: { $0.id != id && $0.name.caseInsensitiveCompare(name) == .orderedSame }) else { throw CollectionError.duplicateName }
        return name
    }

    private func persistAndSync(_ value: SavedPlaceCollection) { saveLocal(); sync(value) }
    private func saveLocal() { if let data = try? JSONEncoder().encode(collections) { UserDefaults.standard.set(data, forKey: storageKey) } }
    private func loadLocal() { guard let data = UserDefaults.standard.data(forKey: storageKey), let values = try? JSONDecoder().decode([SavedPlaceCollection].self, from: data) else { return }; collections = values }
}

enum CollectionError: LocalizedError { case invalidName, duplicateName
    var errorDescription: String? { switch self { case .invalidName: "Collection names must be 1–40 characters."; case .duplicateName: "A collection with that name already exists." } }
}
