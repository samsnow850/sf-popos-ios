//
//  FavoritesSyncManager.swift
//  SF POPOS
//
//  Created for syncing favorites and visited places with Firestore
//

import Foundation
import FirebaseFirestore
import FirebaseAuth

class FavoritesSyncManager: ObservableObject {
    static let shared = FavoritesSyncManager()
    
    private let db = Firestore.firestore()
    private let authManager = AuthManager.shared
    
    private init() {
        // Listen for auth state changes to sync when user logs in/out
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAuthStateChange),
            name: NSNotification.Name("AuthStateChanged"),
            object: nil
        )
    }
    
    @objc private func handleAuthStateChange() {
        if authManager.isAuthenticated {
            syncFavoritesToFirestore()
            syncVisitedToFirestore()
            loadFavoritesFromFirestore()
            loadVisitedFromFirestore()
        } else {
            // User logged out - data is already in UserDefaults
        }
    }
    
    // MARK: - Sync Favorites to Firestore
    func syncFavoritesToFirestore() {
        guard let user = Auth.auth().currentUser else { return }
        
        let favoriteIDs = FavoritesManager.shared.favoriteIDs
        let favoritesRef = db.collection("users").document(user.uid).collection("favorites")
        
        // Get current favorites from Firestore
        favoritesRef.getDocuments { snapshot, error in
            
            if let error = error {
                print("Error fetching favorites from Firestore: \(error.localizedDescription)")
                return
            }
            
            let firestoreIDs = Set(snapshot?.documents.compactMap { UUID(uuidString: $0.documentID) } ?? [])
            
            // Add new favorites to Firestore
            for favoriteID in favoriteIDs {
                if !firestoreIDs.contains(favoriteID) {
                    let favoriteData: [String: Any] = [
                        "locationID": favoriteID.uuidString,
                        "addedAt": Timestamp(date: Date())
                    ]
                    favoritesRef.document(favoriteID.uuidString).setData(favoriteData) { error in
                        if let error = error {
                            print("Error adding favorite to Firestore: \(error.localizedDescription)")
                        } else {
                            print("✅ Synced favorite \(favoriteID.uuidString) to Firestore")
                        }
                    }
                }
            }
            
            // Remove favorites from Firestore that are no longer in local favorites
            for firestoreID in firestoreIDs {
                if !favoriteIDs.contains(firestoreID) {
                    favoritesRef.document(firestoreID.uuidString).delete { error in
                        if let error = error {
                            print("Error removing favorite from Firestore: \(error.localizedDescription)")
                        } else {
                            print("✅ Removed favorite \(firestoreID.uuidString) from Firestore")
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Load Favorites from Firestore
    func loadFavoritesFromFirestore() {
        guard let user = Auth.auth().currentUser else { return }
        
        db.collection("users").document(user.uid).collection("favorites").getDocuments { snapshot, error in
            
            if let error = error {
                print("Error loading favorites from Firestore: \(error.localizedDescription)")
                return
            }
            
            guard let documents = snapshot?.documents else { return }
            
            let firestoreIDs = Set(documents.compactMap { doc -> UUID? in
                UUID(uuidString: doc.documentID)
            })
            
            // Merge with local favorites
            let localIDs = FavoritesManager.shared.favoriteIDs
            let mergedIDs = localIDs.union(firestoreIDs)
            
            // Update FavoritesManager with merged set (only add new ones, don't trigger sync)
            var updatedIDs = localIDs
            for id in mergedIDs {
                updatedIDs.insert(id)
            }
            FavoritesManager.shared.favoriteIDsSet = updatedIDs
            let idsArray = updatedIDs.map { $0.uuidString }
            UserDefaults.standard.set(idsArray, forKey: "favoriteLocationIDs")
            UserDefaults.standard.synchronize()
            
            if let appGroup = UserDefaults(suiteName: "group.com.sfpopos.app") {
                let namesArray = FavoritesManager.shared.getFavoriteLocations().map { $0.name }
                appGroup.set(idsArray, forKey: "favoriteLocationIDs")
                appGroup.set(namesArray, forKey: "favoriteLocationNames")
                appGroup.synchronize()
            }
            WatchConnectivityManager.shared.sendFavoritesIfReachable()
            
            print("✅ Loaded \(firestoreIDs.count) favorites from Firestore, merged with \(localIDs.count) local favorites")
        }
    }
    
    // MARK: - Sync Visited Places to Firestore
    func syncVisitedToFirestore() {
        guard let user = Auth.auth().currentUser else { return }
        
        // Get visited places from UserDefaults (you'll need to implement this in your app)
        let visitedKey = "visitedLocationIDs"
        guard let visitedArray = UserDefaults.standard.array(forKey: visitedKey) as? [String] else { return }
        
        let visitedIDs = Set(visitedArray.compactMap { UUID(uuidString: $0) })
        let visitedRef = db.collection("users").document(user.uid).collection("visited")
        
        // Get current visited from Firestore
        visitedRef.getDocuments { snapshot, error in
            
            if let error = error {
                print("Error fetching visited from Firestore: \(error.localizedDescription)")
                return
            }
            
            let firestoreIDs = Set(snapshot?.documents.compactMap { UUID(uuidString: $0.documentID) } ?? [])
            
            // Add new visited to Firestore
            for visitedID in visitedIDs {
                if !firestoreIDs.contains(visitedID) {
                    let visitedData: [String: Any] = [
                        "locationID": visitedID.uuidString,
                        "visitedAt": Timestamp(date: Date())
                    ]
                    visitedRef.document(visitedID.uuidString).setData(visitedData) { error in
                        if let error = error {
                            print("Error adding visited to Firestore: \(error.localizedDescription)")
                        } else {
                            print("✅ Synced visited \(visitedID.uuidString) to Firestore")
                        }
                    }
                }
            }
            
            // Remove visited from Firestore that are no longer in local visited
            for firestoreID in firestoreIDs {
                if !visitedIDs.contains(firestoreID) {
                    visitedRef.document(firestoreID.uuidString).delete { error in
                        if let error = error {
                            print("Error removing visited from Firestore: \(error.localizedDescription)")
                        } else {
                            print("✅ Removed visited \(firestoreID.uuidString) from Firestore")
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Load Visited Places from Firestore
    func loadVisitedFromFirestore() {
        guard let user = Auth.auth().currentUser else { return }
        
        db.collection("users").document(user.uid).collection("visited").getDocuments { snapshot, error in
            
            if let error = error {
                print("Error loading visited from Firestore: \(error.localizedDescription)")
                return
            }
            
            guard let documents = snapshot?.documents else { return }
            
            let firestoreIDs = Set(documents.compactMap { doc -> UUID? in
                UUID(uuidString: doc.documentID)
            })
            
            // Merge with local visited
            let visitedKey = "visitedLocationIDs"
            let localArray = UserDefaults.standard.array(forKey: visitedKey) as? [String] ?? []
            let localIDs = Set(localArray.compactMap { UUID(uuidString: $0) })
            let mergedIDs = localIDs.union(firestoreIDs)
            
            // Save merged set to UserDefaults
            let mergedArray = mergedIDs.map { $0.uuidString }
            UserDefaults.standard.set(mergedArray, forKey: visitedKey)
            UserDefaults.standard.synchronize()
            
            print("✅ Loaded \(firestoreIDs.count) visited from Firestore, merged with \(localIDs.count) local visited")
        }
    }
}
