import FirebaseCore
import FirebaseAuth
import FirebaseFunctions
import FirebaseMessaging
import UIKit
import UserNotifications

/// Public announcements sent through Firebase Console. No account is required.
/// Never use this public topic for personal or privileged information.
final class PushNotificationManager: NSObject, MessagingDelegate {
    static let shared = PushNotificationManager()
    static let updatesTopic = "sf_popos_updates"

    // Firebase Installation ID registered with FCM. Never log the identifier.
    private(set) var registeredInstallationID: String?
    private var syncing = false
    private var needsSync = false
    private var pendingActivity = false
    private var authListener: AuthStateDidChangeListenerHandle?
    private var signingOut = false
    static let remindersPreference = "occasionalPushRemindersEnabled"
    private static let installationKey = "pushInstallationId"
    private var installationId: String {
        if let value = UserDefaults.standard.string(forKey: Self.installationKey) { return value }
        let value = UUID().uuidString
        UserDefaults.standard.set(value, forKey: Self.installationKey)
        return value
    }

    func configure() {
        Messaging.messaging().delegate = self
        authListener = Auth.auth().addStateDidChangeListener { [weak self] _, _ in
            self?.syncAuthorization(active: true)
        }
        syncAuthorization(active: true)
    }

    /// Called at launch, on permission changes, and whenever the app becomes active.
    /// Serializes operations so a permission change cannot leave an old subscription behind.
    func syncAuthorization(active: Bool = false) {
        DispatchQueue.main.async {
            guard FirebaseApp.app() != nil else { return }
            self.pendingActivity = self.pendingActivity || active
            self.needsSync = true
            self.performSyncIfNeeded()
        }
    }

    private func performSyncIfNeeded() {
        guard !syncing, needsSync, !signingOut else { return }
        syncing = true
        needsSync = false
        let active = pendingActivity
        pendingActivity = false
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                let permitted = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
                let enabled = UserDefaults.standard.object(forKey: "notificationsEnabled") as? Bool ?? true
                let allowed = permitted && enabled
                let messaging = Messaging.messaging()
                messaging.isAutoInitEnabled = allowed
                if allowed {
                    if !UIApplication.shared.isRegisteredForRemoteNotifications {
                        UIApplication.shared.registerForRemoteNotifications()
                    }
                    // Wait for APNs before registering the installation with FCM.
                    guard messaging.apnsToken != nil else {
                        self.pendingActivity = self.pendingActivity || active
                        self.finishSync(error: nil)
                        return
                    }
                    messaging.register { error in
                        DispatchQueue.main.async {
                            guard error == nil, self.registeredInstallationID != nil else {
                                self.finishSync(error: error)
                                return
                            }
                            messaging.subscribe(toTopic: Self.updatesTopic) { error in
                                self.syncDevice(enabled: true, active: active) { self.finishSync(error: error) }
                            }
                        }
                    }
                } else {
                    self.registeredInstallationID = nil
                    messaging.unregister { error in
                        self.syncDevice(enabled: false, active: active) {
                            self.finishSync(error: error)
                        }
                    }
                }
            }
        }
    }

    private func syncDevice(enabled: Bool, active: Bool, completion: @escaping () -> Void) {
        guard Auth.auth().currentUser != nil else { completion(); return }
        let payload: [String: Any] = [
            "installationId": installationId, "enabled": enabled,
            "token": registeredInstallationID ?? "", "platform": "ios",
            "timeZone": TimeZone.current.identifier,
            "remindersEnabled": UserDefaults.standard.object(forKey: Self.remindersPreference) as? Bool ?? true,
            "active": active
        ]
        Functions.functions().httpsCallable("syncPushDevice").call(payload) { _, error in
            if error != nil { print("Personal push registration will retry on the next app activation.") }
            completion()
        }
    }

    /// Remove the old account's device binding while its authentication is still valid.
    @MainActor func prepareForSignOut() async {
        signingOut = true
        defer { signingOut = false }
        // Let any already-running registration complete before removing its binding.
        while syncing { try? await Task.sleep(for: .milliseconds(50)) }
        if Auth.auth().currentUser != nil {
            _ = try? await Functions.functions().httpsCallable("syncPushDevice").call([
                "installationId": installationId, "enabled": false, "token": "", "platform": "ios",
                "timeZone": TimeZone.current.identifier, "remindersEnabled": false, "active": false
            ])
        }
        registeredInstallationID = nil
        let messaging = Messaging.messaging()
        messaging.isAutoInitEnabled = false
        try? await messaging.unregister()
        PushNotificationRouter.shared.clear()
    }

    private func finishSync(error: Error?) {
        DispatchQueue.main.async {
            if error != nil {
                // Retry on the next foreground, permission, or token event.
                print("Firebase push registration failed; will retry when the app becomes active.")
            }
            self.syncing = false
            self.performSyncIfNeeded()
        }
    }

    func messaging(_ messaging: Messaging, didReceiveRegistration installationID: String?) {
        guard let installationID, !installationID.isEmpty else { return }
        DispatchQueue.main.async {
            guard messaging.isAutoInitEnabled,
                  self.registeredInstallationID != installationID else { return }
            self.registeredInstallationID = installationID
            // Manual registration can also emit this callback for the same ID.
            // Only a changed ID should request another device sync.
            self.needsSync = true
            self.performSyncIfNeeded()
        }
    }
}
