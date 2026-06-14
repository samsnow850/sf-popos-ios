//
//  VersionUpdateManager.swift
//  SF POPOS
//
//  Presents the post-update What's New sheet once per app version.
//

import SwiftUI

@MainActor
class VersionUpdateManager: ObservableObject {
    static let shared = VersionUpdateManager()

    @Published var showWhatsNewPopup = false

    private init() {}

    func checkAndShowPopupIfNeeded() {
        showWhatsNewPopup = WhatsNewPresentation.shouldShow
    }

    func showPopup() {
        showWhatsNewPopup = true
    }

    func markPopupAsShown() {
        WhatsNewPresentation.markShown()
        showWhatsNewPopup = false
    }

    func resetPopupState() {
        WhatsNewPresentation.resetForTesting()
        showWhatsNewPopup = false
    }
}
