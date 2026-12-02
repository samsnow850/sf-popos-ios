//
//  POPOSAppShortcuts.swift
//  SF POPOS
//
//  App Shortcut phrases so Siri / Shortcuts can discover place actions
//  even before Siri AI tool macros are enabled on Xcode 27.3+.
//

import AppIntents

@available(iOS 18.0, *)
struct POPOSAppShortcuts: AppShortcutsProvider {
    static var shortcutTileColor: ShortcutTileColor { .blue }

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: FindOpenPOPOSIntent(),
            phrases: [
                "Find open POPOS in \(.applicationName)",
                "Find open places in \(.applicationName)",
                "Open POPOS near me in \(.applicationName)",
                "Find a POPOS near me in \(.applicationName)"
            ],
            shortTitle: "Find Open POPOS",
            systemImageName: "leaf.fill"
        )

        AppShortcut(
            intent: ListFavoritePOPOSIntent(),
            phrases: [
                "Show my favorite POPOS in \(.applicationName)",
                "My favorite POPOS in \(.applicationName)",
                "Show saved POPOS in \(.applicationName)"
            ],
            shortTitle: "Favorite POPOS",
            systemImageName: "heart.fill"
        )

        AppShortcut(
            intent: GetPOPOSInfoIntent(),
            phrases: [
                "Is \(\.$place) open in \(.applicationName)",
                "Get info about \(\.$place) in \(.applicationName)",
                "Hours for \(\.$place) in \(.applicationName)"
            ],
            shortTitle: "POPOS Info",
            systemImageName: "info.circle.fill"
        )
    }
}
