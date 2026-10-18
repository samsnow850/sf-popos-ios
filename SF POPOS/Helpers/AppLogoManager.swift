//
//  AppLogoManager.swift
//  SF POPOS
//
//  Manages switching between the app icons (Default and Haunted Halloween) in Admin Debug.
//

import SwiftUI
import UIKit

@MainActor
final class AppLogoManager: ObservableObject {
    static let shared = AppLogoManager()

    enum AppIconChoice: String, CaseIterable, Identifiable {
        case defaultIcon = "Default"
        case hauntedIcon = "HauntedIcon"

        var id: String { rawValue }

        var alternateIconName: String? {
            switch self {
            case .defaultIcon: return nil
            case .hauntedIcon: return "HauntedIcon"
            }
        }

        var displayName: String {
            switch self {
            case .defaultIcon: return "Default"
            case .hauntedIcon: return "Haunted"
            }
        }

        var assetName: String {
            switch self {
            case .defaultIcon: return "DefaultAppIconPreview"
            case .hauntedIcon: return "HauntedAppIconPreview"
            }
        }
    }

    @Published private(set) var currentAlternateIcon: String?
    @Published private(set) var isManualOverrideActive: Bool = false
    @Published var statusMessage: String?

    private let manualEnabledKey = "debug_manual_icon_enabled"
    private let manualIconNameKey = "debug_manual_alternate_icon"

    private init() {
        refreshState()
    }

    func refreshState() {
        if UIApplication.shared.supportsAlternateIcons {
            self.currentAlternateIcon = UIApplication.shared.alternateIconName
        } else {
            self.currentAlternateIcon = nil
        }
        self.isManualOverrideActive = UserDefaults.standard.bool(forKey: manualEnabledKey)
    }

    var activeChoice: AppIconChoice {
        if currentAlternateIcon == "HauntedIcon" {
            return .hauntedIcon
        }
        return .defaultIcon
    }

    func selectIcon(_ choice: AppIconChoice) {
        guard UIApplication.shared.supportsAlternateIcons else {
            statusMessage = "Alternate icons not supported on this simulator/device."
            return
        }

        let targetName = choice.alternateIconName
        guard currentAlternateIcon != targetName else { return }

        UIApplication.shared.setAlternateIconName(targetName) { [weak self] error in
            DispatchQueue.main.async {
                if let error = error {
                    self?.statusMessage = "Error: \(error.localizedDescription)"
                } else {
                    self?.currentAlternateIcon = targetName
                    self?.isManualOverrideActive = true
                    UserDefaults.standard.set(true, forKey: self?.manualEnabledKey ?? "debug_manual_icon_enabled")
                    UserDefaults.standard.set(targetName, forKey: self?.manualIconNameKey ?? "debug_manual_alternate_icon")
                    self?.statusMessage = "Switched to \(choice.displayName)"
                }
            }
        }
    }

    func restoreSeasonalSchedule() {
        UserDefaults.standard.set(false, forKey: manualEnabledKey)
        UserDefaults.standard.removeObject(forKey: manualIconNameKey)
        self.isManualOverrideActive = false
        SeasonalAppIconManager.syncWithCurrentSeason()
        refreshState()
        statusMessage = "Restored automatic seasonal schedule."
    }
}
