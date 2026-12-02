//
//  SeasonalAppIconManager.swift
//  SF POPOS
//
//  Switches the Home Screen icon for Halloween and Christmas.
//

import POPOSShared
import UIKit

enum SeasonalAppIconManager {
    static let halloweenIconName = "HauntedIcon"
    static let christmasIconName = "ChristmasIcon"

    /// Halloween in October and Christmas in December, using San Francisco time.
    static func desiredAlternateIconName(at date: Date = Date()) -> String? {
        let month = POPOSHoursStatus.sanFranciscoCalendar.component(.month, from: date)
        switch month {
        case 10: return halloweenIconName
        case 12: return christmasIconName
        default: return nil
        }
    }

    /// Applies the seasonal icon when it differs from the current alternate icon.
    @MainActor
    static func syncWithCurrentSeason() {
        // Avoid the system “icon changed” alert during UI tests.
        if ProcessInfo.processInfo.arguments.contains("-ui-testing") { return }

        let application = UIApplication.shared
        guard application.supportsAlternateIcons else { return }

        // Respect manual local override set in Admin Debug on this device.
        if UserDefaults.standard.bool(forKey: "debug_manual_icon_enabled") {
            let manual = UserDefaults.standard.string(forKey: "debug_manual_alternate_icon")
            let target = (manual?.isEmpty == false) ? manual : nil
            guard application.alternateIconName != target else { return }
            application.setAlternateIconName(target) { _ in }
            return
        }

        let desired = desiredAlternateIconName()
        guard application.alternateIconName != desired else { return }

        application.setAlternateIconName(desired) { error in
            if let error {
                print("SeasonalAppIconManager: failed to set icon \(desired ?? "default"): \(error.localizedDescription)")
            }
        }
    }
}
