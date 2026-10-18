//
//  SeasonalAppIconManager.swift
//  SF POPOS
//
//  Switches the home-screen icon for seasonal themes (Halloween in October).
//

import POPOSShared
import UIKit

enum SeasonalAppIconManager {
    static let halloweenIconName = "HauntedIcon"

    /// `HauntedIcon` during October in San Francisco time; otherwise the default icon (`nil`).
    static func desiredAlternateIconName(at date: Date = Date()) -> String? {
        let month = POPOSHoursStatus.sanFranciscoCalendar.component(.month, from: date)
        return month == 10 ? halloweenIconName : nil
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
