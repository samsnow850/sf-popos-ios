//
//  AuthManager.swift
//  SF POPOS
//
//  Created for Firebase Authentication
//

import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage
import UIKit
import AuthenticationServices
import GoogleSignIn

/// Successful Firebase sign-in from Google or Apple (includes whether the Firebase account was just created).
struct AuthSignInSuccess {
    let user: User
    let isNewUser: Bool
}

struct UserProfile {
    let uid: String
    let email: String
    let name: String?
    let profilePictureURL: String?
    /// Linked auth providers as display labels (e.g. Apple, Google), from Firebase Auth and/or Firestore.
    let signUpMethods: [String]
    let createdAt: Date?
    /// Synced from Firestore `users/{uid}.role` (informational).
    let role: String?
}

class AuthManager: ObservableObject {
    static let shared = AuthManager()
    
    /// Matches Firestore rules: feedback admin tools for this Google account only.
    private static let adminEmail = "samuelerzhansnow@gmail.com"
    var isAdmin: Bool {
        user?.email?.lowercased() == Self.adminEmail.lowercased()
    }
    
    @Published var user: User?
    @Published var userProfile: UserProfile?
    @Published var isAuthenticated = false
    @Published var isLoading = false
    @Published var errorMessage: String?
    /// Set when the signed-in Firebase user no longer exists (e.g. deleted on another device).
    @Published var sessionInvalidationMessage: String?
    
    private let db = Firestore.firestore()
    private let storage = Storage.storage()

    /// Strong reference while Sign in with Apple UI is active.
    private var appleSignInCoordinator: AppleSignInCoordinator?
    
    private init() {
        // Listen for authentication state changes
        _ = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            DispatchQueue.main.async {
                self?.user = user
                self?.isAuthenticated = user != nil
                if user != nil {
                    self?.fetchUserProfile()
                    if let uid = user?.uid {
                        Task { @MainActor in
                            InAppNotificationManager.shared.startListening(for: uid)
                        }
                    }
                    // Sync favorites and visited when user logs in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        FavoritesSyncManager.shared.loadFavoritesFromFirestore()
                        FavoritesSyncManager.shared.loadVisitedFromFirestore()
                    }
                } else {
                    self?.userProfile = nil
                    Task { @MainActor in
                        InAppNotificationManager.shared.stopListening()
                    }
                }
                // Notify of auth state change
                NotificationCenter.default.post(name: NSNotification.Name("AuthStateChanged"), object: nil)
            }
        }
        
        // Set initial state
        self.user = Auth.auth().currentUser
        self.isAuthenticated = user != nil
        if user != nil {
            fetchUserProfile()
            if let uid = user?.uid {
                Task { @MainActor in
                    InAppNotificationManager.shared.startListening(for: uid)
                }
            }
        }
    }
    
    // MARK: - Provider helpers
    func hasEmailPasswordProvider() -> Bool {
        user?.providerData.contains { $0.providerID == EmailAuthProviderID } ?? false
    }

    func hasGoogleProvider() -> Bool {
        user?.providerData.contains { $0.providerID == GoogleAuthProviderID } ?? false
    }

    func hasAppleProvider() -> Bool {
        user?.providerData.contains { $0.providerID == "apple.com" } ?? false
    }

    /// Firebase `providerID` values linked to this account, in display order.
    var orderedLinkedProviderIDs: [String] {
        guard let providers = user?.providerData, !providers.isEmpty else { return [] }
        let ids = Set(providers.map(\.providerID))
        let priority = [GoogleAuthProviderID, "apple.com", EmailAuthProviderID]
        var result: [String] = []
        for providerID in priority where ids.contains(providerID) {
            result.append(providerID)
        }
        for id in ids.subtracting(priority).sorted() {
            result.append(id)
        }
        return result
    }

    static func displayTitle(forFirebaseProviderID providerID: String) -> String {
        switch providerID {
        case GoogleAuthProviderID:
            return "Google"
        case "apple.com":
            return "Apple"
        case EmailAuthProviderID:
            return "account.delete_account.email_provider".localized
        default:
            return providerID
        }
    }

    /// Refreshes Firebase Auth so provider changes made on another device are reflected here.
    func refreshCurrentUser(completion: ((Result<Void, Error>) -> Void)? = nil) {
        guard let currentUser = Auth.auth().currentUser else {
            completion?(.success(()))
            return
        }

        currentUser.reload { [weak self] error in
            DispatchQueue.main.async {
                if let error {
                    completion?(.failure(error))
                    return
                }
                guard let refreshedUser = Auth.auth().currentUser else {
                    completion?(.success(()))
                    return
                }
                self?.user = refreshedUser
                self?.syncSignUpMethodsToFirestore(user: refreshedUser)
                completion?(.success(()))
            }
        }
    }

    /// Links Google to the current Firebase user instead of signing into a different account.
    func linkGoogleAccount(
        presentingViewController: UIViewController,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let currentUser = Auth.auth().currentUser else {
            let error = NSError(
                domain: "AuthManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "auth.error.no_user".localized]
            )
            completion(.failure(error))
            return
        }
        guard let clientID = FirebaseApp.app()?.options.clientID else {
            let error = NSError(
                domain: "AuthManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "auth.error.unavailable".localized]
            )
            completion(.failure(error))
            return
        }

        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        GIDSignIn.sharedInstance.signIn(withPresenting: presentingViewController) { [weak self] result, error in
            if let error {
                DispatchQueue.main.async { completion(.failure(error)) }
                return
            }
            guard let googleUser = result?.user,
                  let idToken = googleUser.idToken?.tokenString else {
                let error = NSError(
                    domain: "AuthManager",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "auth.error.unavailable".localized]
                )
                DispatchQueue.main.async { completion(.failure(error)) }
                return
            }

            let credential = GoogleAuthProvider.credential(
                withIDToken: idToken,
                accessToken: googleUser.accessToken.tokenString
            )
            currentUser.link(with: credential) { authResult, error in
                DispatchQueue.main.async {
                    if let error {
                        self?.errorMessage = self?.localizeAuthError(error) ?? error.localizedDescription
                        completion(.failure(error))
                        return
                    }
                    guard let linkedUser = authResult?.user else {
                        completion(.failure(NSError(
                            domain: "AuthManager",
                            code: -1,
                            userInfo: [NSLocalizedDescriptionKey: "auth.error.failed_sign_in_google".localized]
                        )))
                        return
                    }
                    self?.publishProviderChange(linkedUser)
                    completion(.success(()))
                }
            }
        }
    }

    /// Links Apple to the current Firebase user instead of signing into a different account.
    func linkAppleAccount(
        presentingViewController: UIViewController,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let currentUser = Auth.auth().currentUser else {
            let error = NSError(
                domain: "AuthManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "auth.error.no_user".localized]
            )
            completion(.failure(error))
            return
        }

        let coordinator = AppleSignInCoordinator { [weak self] result in
            guard let self else { return }
            switch result {
            case .failure(let error):
                DispatchQueue.main.async {
                    self.appleSignInCoordinator = nil
                    completion(.failure(error))
                }
            case .success(let appleResult):
                let credential = OAuthProvider.credential(
                    providerID: .apple,
                    idToken: appleResult.idToken,
                    rawNonce: appleResult.rawNonce
                )
                currentUser.link(with: credential) { [weak self] authResult, error in
                    DispatchQueue.main.async {
                        guard let self else { return }
                        self.appleSignInCoordinator = nil
                        if let error {
                            self.errorMessage = self.localizeAuthError(error) ?? error.localizedDescription
                            completion(.failure(error))
                            return
                        }
                        guard let linkedUser = authResult?.user else {
                            completion(.failure(NSError(
                                domain: "AuthManager",
                                code: -1,
                                userInfo: [NSLocalizedDescriptionKey: "auth.error.failed_sign_in_apple".localized]
                            )))
                            return
                        }
                        self.publishProviderChange(linkedUser)
                        completion(.success(()))
                    }
                }
            }
        }
        appleSignInCoordinator = coordinator
        coordinator.start(from: presentingViewController)
    }

    /// Adds email/password sign-in to the current Firebase user without creating a second account.
    func linkEmailPassword(
        email: String,
        password: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let currentUser = Auth.auth().currentUser else {
            let error = NSError(
                domain: "AuthManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "auth.error.no_user".localized]
            )
            completion(.failure(error))
            return
        }

        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedEmail.isEmpty else {
            let error = NSError(
                domain: "AuthManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "auth.error.invalid_email".localized]
            )
            completion(.failure(error))
            return
        }
        guard password.count >= 6 else {
            let error = NSError(
                domain: "AuthManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "auth.error.password_length".localized]
            )
            completion(.failure(error))
            return
        }

        let credential = EmailAuthProvider.credential(withEmail: trimmedEmail, password: password)
        currentUser.link(with: credential) { [weak self] authResult, error in
            DispatchQueue.main.async {
                if let error {
                    self?.errorMessage = self?.localizeAuthError(error) ?? error.localizedDescription
                    completion(.failure(error))
                    return
                }
                guard let linkedUser = authResult?.user else {
                    let error = NSError(
                        domain: "AuthManager",
                        code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "account.email_password.error.link_failed".localized]
                    )
                    self?.errorMessage = error.localizedDescription
                    completion(.failure(error))
                    return
                }
                self?.publishProviderChange(linkedUser)
                completion(.success(()))
            }
        }
    }

    /// Removes a provider while always retaining at least one usable sign-in method.
    func unlinkProvider(_ providerID: String, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let currentUser = Auth.auth().currentUser else {
            completion(.failure(NSError(
                domain: "AuthManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "auth.error.no_user".localized]
            )))
            return
        }
        let linkedIDs = Set(currentUser.providerData.map(\.providerID)).subtracting(["firebase"])
        guard linkedIDs.count > 1 else {
            completion(.failure(NSError(
                domain: "AuthManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Connect another sign-in method before disconnecting this account."]
            )))
            return
        }

        currentUser.unlink(fromProvider: providerID) { [weak self] updatedUser, error in
            DispatchQueue.main.async {
                if let error {
                    self?.errorMessage = self?.localizeAuthError(error) ?? error.localizedDescription
                    completion(.failure(error))
                    return
                }
                guard let updatedUser else {
                    completion(.failure(NSError(
                        domain: "AuthManager",
                        code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "Unable to update connected accounts."]
                    )))
                    return
                }
                self?.publishProviderChange(updatedUser)
                completion(.success(()))
            }
        }
    }

    private func publishProviderChange(_ updatedUser: User) {
        user = updatedUser
        syncSignUpMethodsToFirestore(user: updatedUser)
        fetchUserProfile()
    }

    /// Re-authenticates with the chosen linked provider, then deletes the account.
    func deleteAccountAfterReauth(
        providerID: String,
        password: String? = nil,
        presentingViewController: UIViewController?,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        reauthenticateForDelete(
            providerID: providerID,
            password: password,
            presentingViewController: presentingViewController
        ) { [weak self] reauthResult in
            switch reauthResult {
            case .failure(let error):
                completion(.failure(error))
            case .success:
                self?.deleteAccount(completion: completion)
            }
        }
    }

    private func reauthenticateForDelete(
        providerID: String,
        password: String?,
        presentingViewController: UIViewController?,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        switch providerID {
        case GoogleAuthProviderID:
            guard let presenter = presentingViewController else {
                let error = NSError(
                    domain: "AuthManager",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "auth.error.no_user".localized]
                )
                completion(.failure(error))
                return
            }
            reauthenticateWithGoogle(presentingViewController: presenter, completion: completion)
        case "apple.com":
            guard let presenter = presentingViewController else {
                let error = NSError(
                    domain: "AuthManager",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "auth.error.no_user".localized]
                )
                completion(.failure(error))
                return
            }
            reauthenticateWithApple(presentingViewController: presenter, completion: completion)
        case EmailAuthProviderID:
            guard let email = user?.email, let password, !password.isEmpty else {
                let error = NSError(
                    domain: "AuthManager",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "account.delete_account.enter_password".localized]
                )
                completion(.failure(error))
                return
            }
            reauthenticateWithEmailPassword(email: email, password: password, completion: completion)
        default:
            let error = NSError(
                domain: "AuthManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "account.delete_account.unsupported_provider".localized]
            )
            completion(.failure(error))
        }
    }

    // MARK: - Session validation
    /// Returns `true` when the user was signed out because the account no longer exists.
    func validateSignedInAccount(completion: @escaping (Bool) -> Void) {
        guard let user = Auth.auth().currentUser else {
            completion(false)
            return
        }

        user.reload { [weak self] error in
            guard let self else { return }
            if let error = error as NSError?, self.isAccountNotFoundError(error) {
                DispatchQueue.main.async {
                    self.signOutDueToInvalidSession()
                    completion(true)
                }
                return
            }

            user.getIDTokenForcingRefresh(true) { _, tokenError in
                DispatchQueue.main.async {
                    if let tokenError = tokenError as NSError?, self.isAccountNotFoundError(tokenError) {
                        self.signOutDueToInvalidSession()
                        completion(true)
                    } else {
                        completion(false)
                    }
                }
            }
        }
    }

    private func isAccountNotFoundError(_ error: NSError) -> Bool {
        if error.domain == "FIRAuthErrorDomain" || error.domain.contains("AuthError") {
            switch error.code {
            case 17011, 17021, 17005: // user not found, invalid user token, user disabled
                return true
            default:
                break
            }
        }
        let message = error.localizedDescription.lowercased()
        return message.contains("user-not-found")
            || message.contains("no user record")
            || message.contains("invalid-user-token")
            || message.contains("user disabled")
    }

    private func signOutDueToInvalidSession() {
        sessionInvalidationMessage = "auth.error.account_not_found".localized
        GIDSignIn.sharedInstance.signOut()
        do {
            try Auth.auth().signOut()
        } catch {
            print("Error signing out invalid session: \(error.localizedDescription)")
        }
        user = nil
        isAuthenticated = false
        userProfile = nil
        NotificationCenter.default.post(name: NSNotification.Name("AuthStateChanged"), object: nil)
    }

    func clearSessionInvalidationMessage() {
        sessionInvalidationMessage = nil
    }

    // MARK: - Re-authentication
    func reauthenticateWithEmailPassword(
        email: String,
        password: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let user = user else {
            let error = NSError(
                domain: "AuthManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "auth.error.no_user".localized]
            )
            completion(.failure(error))
            return
        }

        let credential = EmailAuthProvider.credential(withEmail: email, password: password)
        user.reauthenticate(with: credential) { [weak self] _, error in
            DispatchQueue.main.async {
                if let error {
                    self?.errorMessage = self?.localizeAuthError(error) ?? error.localizedDescription
                    completion(.failure(error))
                } else {
                    completion(.success(()))
                }
            }
        }
    }

    func reauthenticateWithGoogle(
        presentingViewController: UIViewController,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let user = user else {
            let error = NSError(
                domain: "AuthManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "auth.error.no_user".localized]
            )
            completion(.failure(error))
            return
        }

        guard let clientID = FirebaseApp.app()?.options.clientID else {
            let error = NSError(
                domain: "AuthManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "auth.error.unavailable".localized]
            )
            completion(.failure(error))
            return
        }

        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        GIDSignIn.sharedInstance.signIn(withPresenting: presentingViewController) { [weak self] result, error in
            DispatchQueue.main.async {
                if let error {
                    completion(.failure(error))
                    return
                }
                guard let gidUser = result?.user,
                      let idToken = gidUser.idToken?.tokenString else {
                    let error = NSError(
                        domain: "AuthManager",
                        code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "auth.error.unavailable".localized]
                    )
                    completion(.failure(error))
                    return
                }
                let credential = GoogleAuthProvider.credential(
                    withIDToken: idToken,
                    accessToken: gidUser.accessToken.tokenString
                )
                user.reauthenticate(with: credential) { _, error in
                    DispatchQueue.main.async {
                        if let error {
                            self?.errorMessage = self?.localizeAuthError(error) ?? error.localizedDescription
                            completion(.failure(error))
                        } else {
                            completion(.success(()))
                        }
                    }
                }
            }
        }
    }

    func reauthenticateWithApple(
        presentingViewController: UIViewController,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let user = user else {
            let error = NSError(
                domain: "AuthManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "auth.error.no_user".localized]
            )
            completion(.failure(error))
            return
        }

        let coordinator = AppleSignInCoordinator { [weak self] result in
            guard let self else { return }
            switch result {
            case .failure(let error):
                DispatchQueue.main.async {
                    self.appleSignInCoordinator = nil
                    completion(.failure(error))
                }
            case .success(let appleResult):
                let credential = OAuthProvider.credential(
                    providerID: .apple,
                    idToken: appleResult.idToken,
                    rawNonce: appleResult.rawNonce
                )
                user.reauthenticate(with: credential) { [weak self] _, error in
                    DispatchQueue.main.async {
                        guard let self else { return }
                        self.appleSignInCoordinator = nil
                        if let error {
                            self.errorMessage = self.localizeAuthError(error) ?? error.localizedDescription
                            completion(.failure(error))
                        } else {
                            completion(.success(()))
                        }
                    }
                }
            }
        }
        appleSignInCoordinator = coordinator
        coordinator.start(from: presentingViewController)
    }

    // MARK: - Sign Out
    func signOut() {
        Task { @MainActor in
            await PushNotificationManager.shared.prepareForSignOut()
            completeSignOut()
        }
    }

    private func completeSignOut() {
        do {
            // Sync favorites and visited before signing out
            if isAuthenticated {
                FavoritesSyncManager.shared.syncFavoritesToFirestore()
                FavoritesSyncManager.shared.syncVisitedToFirestore()
            }
            try Auth.auth().signOut()
            user = nil
            isAuthenticated = false
            userProfile = nil
            errorMessage = nil
            NotificationCenter.default.post(name: NSNotification.Name("AuthStateChanged"), object: nil)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    // MARK: - Sign-in providers (Firebase Auth)
    private static func signUpMethodLabels(from user: User) -> [String] {
        var labels: [String] = []
        for info in user.providerData {
            let providerID = info.providerID
            if providerID == "firebase" { continue }
            let label: String
            switch providerID {
            case "google.com":
                label = "Google"
            case "apple.com":
                label = "Apple"
            case "password":
                label = "Email"
            default:
                label = providerID
                    .replacingOccurrences(of: ".com", with: "")
                    .capitalized
            }
            if !labels.contains(label) {
                labels.append(label)
            }
        }
        return labels.sorted()
    }

    /// Reads `signUpMethods` array or legacy `signUpMethod` string from Firestore user doc data.
    static func signUpMethodsFromFirestore(_ data: [String: Any]?) -> [String] {
        guard let data else { return [] }
        if let arr = data["signUpMethods"] as? [String], !arr.isEmpty {
            return arr
        }
        if let s = data["signUpMethod"] as? String, !s.isEmpty {
            return s.split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        }
        return []
    }

    private func resolvedSignUpMethods(for user: User, firestoreData: [String: Any]?) -> [String] {
        let fromAuth = Self.signUpMethodLabels(from: user)
        if !fromAuth.isEmpty { return fromAuth }
        let fromDoc = Self.signUpMethodsFromFirestore(firestoreData)
        if !fromDoc.isEmpty { return fromDoc }
        return ["Google"]
    }

    /// Keeps Firestore `signUpMethods` / `signUpMethod` in sync with linked Firebase Auth providers.
    func syncSignUpMethodsToFirestore(user: User) {
        let labels = Self.signUpMethodLabels(from: user)
        guard !labels.isEmpty else { return }

        db.collection("users").document(user.uid).getDocument { [weak self] document, _ in
            guard let self, let document, document.exists else { return }
            let data = document.data() ?? [:]
            var updates: [String: Any] = [
                "signUpMethods": labels,
                "signUpMethod": labels.joined(separator: ", ")
            ]
            if data["profilePictureURL"] == nil,
               data["profilePictureRemoved"] as? Bool != true,
               let photoURL = user.photoURL?.absoluteString {
                updates["profilePictureURL"] = photoURL
            }
            self.db.collection("users").document(user.uid).updateData(updates) { error in
                if let error = error {
                    print("Error syncing sign-up methods: \(error.localizedDescription)")
                } else {
                    self.fetchUserProfile()
                }
            }
        }
    }

    // MARK: - Create User Document
    func createUserDocument(user: User, name: String?) {
        let labels = Self.signUpMethodLabels(from: user)
        let defaultMethod = labels.isEmpty ? "Email" : labels.joined(separator: ", ")
        let methodsArray = labels.isEmpty ? ["Email"] : labels

        var userData: [String: Any] = [
            "uid": user.uid,
            "email": user.email ?? "",
            "createdAt": Timestamp(date: Date()),
            "lastLogin": Timestamp(date: Date()),
            "signUpMethod": defaultMethod,
            "signUpMethods": methodsArray,
            "role": "user"
        ]
        
        if let name = name, !name.trimmingCharacters(in: .whitespaces).isEmpty {
            userData["name"] = name.trimmingCharacters(in: .whitespaces)
        }
        
        // Use Google profile picture from Firebase Auth when available
        if let photoURL = user.photoURL?.absoluteString {
            userData["profilePictureURL"] = photoURL
        }
        
        db.collection("users").document(user.uid).setData(userData) { error in
            if let error = error {
                print("Error creating user document: \(error.localizedDescription)")
                self.errorMessage = String(format: "auth.error.failed_create_profile".localized, error.localizedDescription)
            } else {
                print("User document created successfully")
            }
        }
    }
    
    // MARK: - Fetch User Profile
    func fetchUserProfile() {
        guard let user = user else { return }
        
        db.collection("users").document(user.uid).getDocument { [weak self] document, error in
            DispatchQueue.main.async {
                if let error = error {
                    print("Error fetching user profile: \(error.localizedDescription)")
                    let methods = self?.resolvedSignUpMethods(for: user, firestoreData: nil) ?? ["Google"]
                    self?.userProfile = UserProfile(
                        uid: user.uid,
                        email: user.email ?? "",
                        name: nil,
                        profilePictureURL: nil,
                        signUpMethods: methods,
                        createdAt: nil,
                        role: nil
                    )
                    return
                }
                
                if let document = document, document.exists {
                    let data = document.data() ?? [:]
                    let name = data["name"] as? String
                    let profilePictureURL = data["profilePictureURL"] as? String
                    let methods = self?.resolvedSignUpMethods(for: user, firestoreData: data) ?? ["Google"]
                    let createdAt = (data["createdAt"] as? Timestamp)?.dateValue()
                    let role = data["role"] as? String
                    
                    self?.userProfile = UserProfile(
                        uid: user.uid,
                        email: user.email ?? "",
                        name: name,
                        profilePictureURL: profilePictureURL,
                        signUpMethods: methods,
                        createdAt: createdAt,
                        role: role
                    )
                } else {
                    let methods = self?.resolvedSignUpMethods(for: user, firestoreData: nil) ?? ["Google"]
                    self?.userProfile = UserProfile(
                        uid: user.uid,
                        email: user.email ?? "",
                        name: nil,
                        profilePictureURL: nil,
                        signUpMethods: methods,
                        createdAt: nil,
                        role: nil
                    )
                }
            }
        }
    }
    
    // MARK: - Update Name
    func updateName(_ name: String, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let user = user else {
            let error = NSError(domain: "AuthManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "auth.error.no_user".localized])
            completion(.failure(error))
            return
        }
        
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let updateData: [String: Any] = ["name": trimmedName.isEmpty ? NSNull() : trimmedName]
        
        print("🔄 Updating name to Firestore: '\(trimmedName)' for user: \(user.uid)")
        db.collection("users").document(user.uid).updateData(updateData) { [weak self] error in
            DispatchQueue.main.async {
                if let error = error {
                    print("❌ Error updating name: \(error.localizedDescription)")
                    print("❌ Error code: \((error as NSError).code)")
                    print("❌ Error domain: \((error as NSError).domain)")
                    self?.errorMessage = String(format: "auth.error.failed_update_name".localized, error.localizedDescription)
                    completion(.failure(error))
                } else {
                    print("✅ Name updated successfully in Firestore")
                    // Update local profile immediately
                    if let profile = self?.userProfile {
                        self?.userProfile = UserProfile(
                            uid: profile.uid,
                            email: profile.email,
                            name: trimmedName.isEmpty ? nil : trimmedName,
                            profilePictureURL: profile.profilePictureURL,
                            signUpMethods: profile.signUpMethods,
                            createdAt: profile.createdAt,
                            role: profile.role
                        )
                        print("✅ Local profile updated: name = '\(self?.userProfile?.name ?? "nil")'")
                    }
                    // Also fetch from Firestore to ensure consistency
                    self?.fetchUserProfile()
                    completion(.success(()))
                }
            }
        }
    }
    
    // MARK: - Email / password

    func signInWithEmailPassword(email: String, password: String, completion: @escaping (Result<AuthSignInSuccess, Error>) -> Void) {
        isLoading = true
        errorMessage = nil
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)

        Auth.auth().signIn(withEmail: trimmedEmail, password: password) { [weak self] authResult, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isLoading = false
                if let error = error {
                    self.errorMessage = self.localizeAuthError(error) ?? error.localizedDescription
                    completion(.failure(error))
                    return
                }
                guard let firebaseUser = authResult?.user else {
                    let err = NSError(
                        domain: "AuthManager",
                        code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "auth.error.failed_sign_in".localized]
                    )
                    self.errorMessage = err.localizedDescription
                    completion(.failure(err))
                    return
                }

                self.user = firebaseUser
                self.isAuthenticated = true

                self.db.collection("users").document(firebaseUser.uid).getDocument { snap, _ in
                    DispatchQueue.main.async {
                        if snap?.exists == true {
                            self.syncSignUpMethodsToFirestore(user: firebaseUser)
                            self.updateLastLogin()
                        } else {
                            self.createUserDocument(user: firebaseUser, name: firebaseUser.displayName)
                        }
                        self.fetchUserProfile()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            FavoritesSyncManager.shared.loadFavoritesFromFirestore()
                            FavoritesSyncManager.shared.loadVisitedFromFirestore()
                        }
                        NotificationCenter.default.post(name: NSNotification.Name("AuthStateChanged"), object: nil)
                        completion(.success(AuthSignInSuccess(user: firebaseUser, isNewUser: false)))
                    }
                }
            }
        }
    }

    /// Creates the Firebase Auth user, sets display name, and creates the Firestore profile (with `name`).
    func registerWithEmail(displayName: String, email: String, password: String, completion: @escaping (Result<AuthSignInSuccess, Error>) -> Void) {
        isLoading = true
        errorMessage = nil
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)

        Auth.auth().createUser(withEmail: trimmedEmail, password: password) { [weak self] authResult, error in
            guard let self else { return }
            DispatchQueue.main.async {
                if let error = error {
                    self.isLoading = false
                    self.errorMessage = self.localizeAuthError(error) ?? error.localizedDescription
                    completion(.failure(error))
                    return
                }
                guard let firebaseUser = authResult?.user else {
                    self.isLoading = false
                    let err = NSError(
                        domain: "AuthManager",
                        code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "auth.error.failed_create_user".localized]
                    )
                    self.errorMessage = err.localizedDescription
                    completion(.failure(err))
                    return
                }

                let isNewUser = authResult?.additionalUserInfo?.isNewUser ?? true
                let change = firebaseUser.createProfileChangeRequest()
                change.displayName = trimmedName.isEmpty ? nil : trimmedName
                change.commitChanges { commitError in
                    DispatchQueue.main.async {
                        self.isLoading = false
                        if let commitError = commitError {
                            self.errorMessage = self.localizeAuthError(commitError) ?? commitError.localizedDescription
                            completion(.failure(commitError))
                            return
                        }

                        self.createUserDocument(user: firebaseUser, name: trimmedName.isEmpty ? nil : trimmedName)
                        self.user = firebaseUser
                        self.isAuthenticated = true
                        self.fetchUserProfile()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            FavoritesSyncManager.shared.loadFavoritesFromFirestore()
                            FavoritesSyncManager.shared.loadVisitedFromFirestore()
                        }
                        NotificationCenter.default.post(name: NSNotification.Name("AuthStateChanged"), object: nil)
                        completion(.success(AuthSignInSuccess(user: firebaseUser, isNewUser: isNewUser)))
                    }
                }
            }
        }
    }

    func sendPasswordReset(email: String, completion: @escaping (Result<Void, Error>) -> Void) {
        errorMessage = nil
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            let err = NSError(
                domain: "AuthManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "auth.error.invalid_email".localized]
            )
            errorMessage = err.localizedDescription
            completion(.failure(err))
            return
        }

        Auth.auth().sendPasswordReset(withEmail: trimmed) { [weak self] error in
            DispatchQueue.main.async {
                if let error = error {
                    self?.errorMessage = self?.localizeAuthError(error) ?? error.localizedDescription
                    completion(.failure(error))
                } else {
                    completion(.success(()))
                }
            }
        }
    }

    // MARK: - Sign In with Google
    func signInWithGoogle(presentingViewController: UIViewController, completion: @escaping (Result<AuthSignInSuccess, Error>) -> Void) {
        isLoading = true
        errorMessage = nil
        
        guard let clientID = FirebaseApp.app()?.options.clientID else {
            let error = NSError(domain: "AuthManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "auth.error.unavailable".localized])
            errorMessage = error.localizedDescription
            isLoading = false
            completion(.failure(error))
            return
        }
        
        let config = GIDConfiguration(clientID: clientID)
        GIDSignIn.sharedInstance.configuration = config
        
        GIDSignIn.sharedInstance.signIn(withPresenting: presentingViewController) { [weak self] result, error in
            DispatchQueue.main.async {
                self?.isLoading = false
                
                if let error = error {
                    // Check if user cancelled the sign-in flow
                    let nsError = error as NSError
                    // Google Sign-In cancellation error code is -5 (kGIDSignInErrorCodeCanceled)
                    // Check both possible error domains
                    if (nsError.domain == "com.google.GIDSignIn" || nsError.domain.contains("GIDSignIn")) && nsError.code == -5 {
                        // User cancelled - show cancellation message
                        self?.errorMessage = "auth.error.sign_in_cancelled".localized
                        self?.isLoading = false
                        completion(.failure(error))
                        return
                    }
                    // For other errors, try to localize common Firebase/Google errors
                    if let localizedError = self?.localizeAuthError(error) {
                        self?.errorMessage = localizedError
                    } else {
                        // Use Firebase's localized error description if available
                        self?.errorMessage = error.localizedDescription
                    }
                    completion(.failure(error))
                    return
                }
                
                guard let user = result?.user,
                      let idToken = user.idToken?.tokenString else {
                    let error = NSError(domain: "AuthManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "auth.error.unavailable".localized])
                    self?.errorMessage = error.localizedDescription
                    completion(.failure(error))
                    return
                }
                
                let credential = GoogleAuthProvider.credential(withIDToken: idToken,
                                                             accessToken: user.accessToken.tokenString)
                
                // Sign in to Firebase with Google credential
                Auth.auth().signIn(with: credential) { [weak self] authResult, error in
                    DispatchQueue.main.async {
                if let error = error {
                    self?.errorMessage = self?.localizeAuthError(error) ?? error.localizedDescription
                    completion(.failure(error))
                    return
                }
                
                guard let firebaseUser = authResult?.user else {
                    let error = NSError(domain: "AuthManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "auth.error.failed_sign_in_google".localized])
                    self?.errorMessage = error.localizedDescription
                    completion(.failure(error))
                    return
                }
                        
                        // Check if this is a new user (first time signing in)
                        let isNewUser = authResult?.additionalUserInfo?.isNewUser ?? false
                        
                        if isNewUser {
                            // Create user document for new users (sign-up method will be "Google" from getSignUpMethod)
                            let name = firebaseUser.displayName
                            self?.createUserDocument(user: firebaseUser, name: name)
                        } else {
                            self?.syncSignUpMethodsToFirestore(user: firebaseUser)
                        }
                        
                        self?.user = firebaseUser
                        self?.isAuthenticated = true
                        self?.fetchUserProfile()
                        // Sync favorites and visited when user signs in
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            FavoritesSyncManager.shared.loadFavoritesFromFirestore()
                            FavoritesSyncManager.shared.loadVisitedFromFirestore()
                        }
                        NotificationCenter.default.post(name: NSNotification.Name("AuthStateChanged"), object: nil)
                        completion(.success(AuthSignInSuccess(user: firebaseUser, isNewUser: isNewUser)))
                    }
                }
            }
        }
    }

    // MARK: - Sign In with Apple
    func signInWithApple(presentingViewController: UIViewController, completion: @escaping (Result<AuthSignInSuccess, Error>) -> Void) {
        isLoading = true
        errorMessage = nil

        let coordinator = AppleSignInCoordinator { [weak self] result in
            guard let self else { return }
            switch result {
            case .failure(let error):
                DispatchQueue.main.async {
                    self.appleSignInCoordinator = nil
                    self.isLoading = false
                    if let localized = self.localizeAuthError(error) {
                        self.errorMessage = localized
                    } else {
                        self.errorMessage = error.localizedDescription
                    }
                    completion(.failure(error))
                }
            case .success(let appleResult):
                let credential = OAuthProvider.credential(
                    providerID: .apple,
                    idToken: appleResult.idToken,
                    rawNonce: appleResult.rawNonce
                )
                Auth.auth().signIn(with: credential) { [weak self] authResult, error in
                    DispatchQueue.main.async {
                        self?.appleSignInCoordinator = nil
                        self?.isLoading = false
                        if let error = error {
                            self?.errorMessage = self?.localizeAuthError(error) ?? error.localizedDescription
                            completion(.failure(error))
                            return
                        }
                        guard let firebaseUser = authResult?.user else {
                            let err = NSError(
                                domain: "AuthManager",
                                code: -1,
                                userInfo: [NSLocalizedDescriptionKey: "auth.error.failed_sign_in_apple".localized]
                            )
                            self?.errorMessage = err.localizedDescription
                            completion(.failure(err))
                            return
                        }
                        let isNewUser = authResult?.additionalUserInfo?.isNewUser ?? false
                        let appleDisplayName = Self.formattedName(from: appleResult.fullName)
                        if isNewUser {
                            let name = appleDisplayName ?? firebaseUser.displayName
                            self?.createUserDocument(user: firebaseUser, name: name)
                        } else {
                            self?.syncSignUpMethodsToFirestore(user: firebaseUser)
                            if let appleDisplayName, !appleDisplayName.isEmpty {
                                self?.backfillNameIfEmpty(user: firebaseUser, name: appleDisplayName)
                            }
                        }
                        self?.user = firebaseUser
                        self?.isAuthenticated = true
                        self?.fetchUserProfile()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            FavoritesSyncManager.shared.loadFavoritesFromFirestore()
                            FavoritesSyncManager.shared.loadVisitedFromFirestore()
                        }
                        NotificationCenter.default.post(name: NSNotification.Name("AuthStateChanged"), object: nil)
                        completion(.success(AuthSignInSuccess(user: firebaseUser, isNewUser: isNewUser)))
                    }
                }
            }
        }
        appleSignInCoordinator = coordinator
        coordinator.start(from: presentingViewController)
    }

    private static func formattedName(from components: PersonNameComponents?) -> String? {
        guard let components else { return nil }
        let formatter = PersonNameComponentsFormatter()
        let s = formatter.string(from: components).trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? nil : s
    }

    /// Apple only sends full name on first sign-in; merge into Firestore if the profile has no name yet.
    private func backfillNameIfEmpty(user: User, name: String) {
        db.collection("users").document(user.uid).getDocument { [weak self] document, _ in
            guard let self, let document, document.exists else { return }
            let existing = document.data()?["name"] as? String
            if existing != nil, !(existing?.isEmpty ?? true) { return }
            self.db.collection("users").document(user.uid).updateData(["name": name]) { _ in
                self.fetchUserProfile()
            }
        }
    }

    // MARK: - Update Last Login
    func updateLastLogin() {
        guard let user = user else { return }
        
        db.collection("users").document(user.uid).updateData([
            "lastLogin": Timestamp(date: Date())
        ]) { error in
            if let error = error {
                print("Error updating last login: \(error.localizedDescription)")
            }
        }
    }
    
    // MARK: - Upload Profile Picture
    func uploadProfilePicture(image: UIImage, completion: @escaping (Result<String, Error>) -> Void) {
        guard let user = user else {
            let error = NSError(domain: "AuthManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "No user signed in"])
            completion(.failure(error))
            return
        }
        
        guard let imageData = image.jpegData(compressionQuality: 0.5) else {
            let error = NSError(domain: "AuthManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "auth.error.failed_convert_image".localized])
            completion(.failure(error))
            return
        }
        
        let imageRef = storage.reference().child("profilePictures/\(user.uid)")
        
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        
        imageRef.putData(imageData, metadata: metadata) { [weak self] metadata, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            imageRef.downloadURL { url, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }
                
                guard let downloadURL = url?.absoluteString else {
                    let error = NSError(domain: "AuthManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "auth.error.failed_get_url".localized])
                    completion(.failure(error))
                    return
                }
                
                // Update Firestore with the profile picture URL
                self?.db.collection("users").document(user.uid).updateData([
                    "profilePictureURL": downloadURL,
                    "profilePictureRemoved": FieldValue.delete()
                ]) { error in
                    if let error = error {
                        completion(.failure(error))
                    } else {
                        // Update local profile
                        if let profile = self?.userProfile {
                            self?.userProfile = UserProfile(
                                uid: profile.uid,
                                email: profile.email,
                                name: profile.name,
                                profilePictureURL: downloadURL,
                                signUpMethods: profile.signUpMethods,
                                createdAt: profile.createdAt,
                                role: profile.role
                            )
                        }
                        completion(.success(downloadURL))
                    }
                }
            }
        }
    }
    
    // MARK: - Localize Auth Errors
    private func localizeAuthError(_ error: Error) -> String? {
        let nsError = error as NSError
        let errorCode = nsError.code
        let errorDomain = nsError.domain
        
        // Handle Google Sign-In cancellation (error code -5)
        if (errorDomain == "com.google.GIDSignIn" || errorDomain.contains("GIDSignIn")) && errorCode == -5 {
            return "auth.error.sign_in_cancelled".localized
        }

        if errorDomain == "AppleSignIn", errorCode == ASAuthorizationError.Code.canceled.rawValue {
            return "auth.error.sign_in_cancelled".localized
        }
        
        // Handle Firebase Auth errors
        if errorDomain == "FIRAuthErrorDomain" || errorDomain.contains("AuthError") {
            switch errorCode {
            case 17020: // ERROR_USER_DISABLED
                return "auth.error.user_disabled".localized
            case 17007: // ERROR_EMAIL_ALREADY_IN_USE
                return "auth.error.email_in_use".localized
            case 17015: // ERROR_PROVIDER_ALREADY_LINKED
                return "account.email_password.error.already_connected".localized
            case 17025: // ERROR_CREDENTIAL_ALREADY_IN_USE
                return "account.email_password.error.email_in_use".localized
            case 17008: // ERROR_INVALID_EMAIL
                return "auth.error.invalid_email".localized
            case 17009: // ERROR_WRONG_PASSWORD
                return "auth.error.wrong_password".localized
            case 17011: // ERROR_USER_NOT_FOUND
                return "auth.error.user_not_found".localized
            case 17014: // ERROR_REQUIRES_RECENT_LOGIN
                return "auth.error.requires_recent_login".localized
            case 17026: // ERROR_WEAK_PASSWORD
                return "auth.error.weak_password".localized
            case 17005: // ERROR_INVALID_EMAIL
                return "auth.error.invalid_email".localized
            case 17010: // ERROR_NETWORK_ERROR
                return "auth.error.network_error".localized
            default:
                // Try to use Firebase's localized description, which should already be localized
                return nil // Use default localizedDescription
            }
        }
        
        // For other errors, return nil to use the default localizedDescription
        return nil
    }
    
    // MARK: - Delete Profile Picture

    private static func isFirebaseHostedProfilePictureURL(_ urlString: String?) -> Bool {
        guard let urlString else { return false }
        return urlString.contains("firebasestorage.googleapis.com")
            && urlString.contains("profilePictures")
    }

    private static func isStorageObjectNotFoundError(_ error: Error) -> Bool {
        let nsError = error as NSError
        return nsError.domain == StorageErrorDomain
            && nsError.code == StorageErrorCode.objectNotFound.rawValue
    }

    func deleteProfilePicture(completion: @escaping (Result<Void, Error>) -> Void) {
        guard let user = user else {
            let error = NSError(domain: "AuthManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "auth.error.no_user".localized])
            completion(.failure(error))
            return
        }

        let clearFirestoreProfilePicture = { [weak self] in
            self?.db.collection("users").document(user.uid).updateData([
                "profilePictureURL": FieldValue.delete(),
                "profilePictureRemoved": true
            ]) { error in
                if let error = error {
                    completion(.failure(error))
                } else if let profile = self?.userProfile {
                    self?.userProfile = UserProfile(
                        uid: profile.uid,
                        email: profile.email,
                        name: profile.name,
                        profilePictureURL: nil,
                        signUpMethods: profile.signUpMethods,
                        createdAt: profile.createdAt,
                        role: profile.role
                    )
                    completion(.success(()))
                } else {
                    completion(.success(()))
                }
            }
        }

        let profilePictureURL = userProfile?.profilePictureURL
        guard Self.isFirebaseHostedProfilePictureURL(profilePictureURL) else {
            clearFirestoreProfilePicture()
            return
        }

        let imageRef = storage.reference().child("profilePictures/\(user.uid)")
        imageRef.delete { error in
            if let error, !Self.isStorageObjectNotFoundError(error) {
                completion(.failure(error))
                return
            }
            clearFirestoreProfilePicture()
        }
    }
    
    // MARK: - Delete Account
    func deleteAccount(completion: @escaping (Result<Void, Error>) -> Void) {
        guard let user = user else {
            let error = NSError(domain: "AuthManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "auth.error.no_user".localized])
            completion(.failure(error))
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        // The deleteMyAccount Cloud Function removes the user's Firestore/Storage data and then the
        // Auth user. It only accepts a sign-in from the last few minutes, which the reauthentication
        // in deleteAccountAfterReauth just provided.
        Self.callDeleteMyAccountFunction(for: user) { [weak self] error in
            DispatchQueue.main.async {
                self?.isLoading = false

                if let error = error {
                    self?.errorMessage = self?.localizeAuthError(error) ?? error.localizedDescription
                    completion(.failure(error))
                    return
                }

                // The Auth user is already gone server-side; clear the local session.
                try? Auth.auth().signOut()

                // Sign out from Google so the app is in a clean signed-out state
                GIDSignIn.sharedInstance.signOut()
                
                // Clear local state
                self?.user = nil
                self?.isAuthenticated = false
                self?.userProfile = nil
                self?.errorMessage = nil
                
                // Notify of auth state change
                NotificationCenter.default.post(name: NSNotification.Name("AuthStateChanged"), object: nil)
                
                completion(.success(()))
            }
        }
    }

    /// Calls the `deleteMyAccount` callable over HTTPS with a freshly minted ID token (the function
    /// checks that the sign-in is only minutes old). Uses the plain callable protocol rather than the
    /// FirebaseFunctions SDK so the app does not need another Firebase package.
    private static func callDeleteMyAccountFunction(for user: User, completion: @escaping (Error?) -> Void) {
        func fail(_ message: String, code: Int = -1) {
            completion(NSError(domain: "AuthManager", code: code, userInfo: [NSLocalizedDescriptionKey: message]))
        }

        guard let projectID = FirebaseApp.app()?.options.projectID,
              let url = URL(string: "https://us-central1-\(projectID).cloudfunctions.net/deleteMyAccount") else {
            fail("auth.error.network_error".localized)
            return
        }

        user.getIDTokenForcingRefresh(true) { idToken, tokenError in
            if let tokenError {
                completion(tokenError)
                return
            }
            guard let idToken else {
                fail("auth.error.network_error".localized)
                return
            }

            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = 120
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(idToken)", forHTTPHeaderField: "Authorization")
            request.httpBody = try? JSONSerialization.data(withJSONObject: ["data": [String: Any]()])

            URLSession.shared.dataTask(with: request) { data, response, networkError in
                if let networkError {
                    completion(networkError)
                    return
                }
                guard let http = response as? HTTPURLResponse else {
                    fail("auth.error.network_error".localized)
                    return
                }
                guard (200..<300).contains(http.statusCode) else {
                    // Callable errors arrive as {"error": {"message": ..., "status": ...}}.
                    let body = data.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
                    let errorBody = body?["error"] as? [String: Any]
                    let status = errorBody?["status"] as? String
                    if status == "UNAUTHENTICATED" || status == "FAILED_PRECONDITION" {
                        // The sign-in was too old (or not one we accept): ask the user to sign in again.
                        fail("auth.error.requires_recent_login".localized, code: http.statusCode)
                        return
                    }
                    let message = errorBody?["message"] as? String
                    fail(message ?? "auth.error.network_error".localized, code: http.statusCode)
                    return
                }
                completion(nil)
            }.resume()
        }
    }
}
