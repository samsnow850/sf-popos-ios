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

        let desired = desiredAlternateIconName()
        guard application.alternateIconName != desired else { return }

        application.setAlternateIconName(desired) { error in
            if let error {
                print("SeasonalAppIconManager: failed to set icon \(desired ?? "default"): \(error.localizedDescription)")
            }
        }
    }
}
