//
//  VersionUpdateManager.swift
//  SF POPOS
//
//  Created for managing version update popups
//

import SwiftUI

@MainActor
class VersionUpdateManager: ObservableObject {
    static let shared = VersionUpdateManager()

    private let whatsNewPopupShownKey = "whatsNewPopupShown_1_7_0"
    private let targetVersion = "1.7.0"

    @Published var showWhatsNewPopup = false

    private init() {
        checkAndShowPopupIfNeeded()
    }

    /// Show the “what’s new” sheet once for users on this version or newer.
    func checkAndShowPopupIfNeeded() {
        if UserDefaults.standard.bool(forKey: whatsNewPopupShownKey) {
            return
        }

        guard let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String else {
            return
        }

        if currentVersion.compare(targetVersion, options: .numeric) != .orderedAscending {
            showWhatsNewPopup = true
        }
    }

    /// Manually trigger the popup (for testing)
    func showPopup() {
        showWhatsNewPopup = true
    }

    /// Mark popup as shown
    func markPopupAsShown() {
        UserDefaults.standard.set(true, forKey: whatsNewPopupShownKey)
        showWhatsNewPopup = false
    }

    /// Reset popup state (for testing)
    func resetPopupState() {
        UserDefaults.standard.removeObject(forKey: whatsNewPopupShownKey)
        showWhatsNewPopup = false
    }
}
