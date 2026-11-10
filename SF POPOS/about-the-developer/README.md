# About the Developer

Self-contained Snow Studios developer screen for **iOS 17+ / SwiftUI**.
The SF POPOS implementation is the source of truth. Copy this entire folder into
another iOS app target to reuse the same content, layout, assets, and interactions.
No Firebase, third-party packages, host localization extensions, or host browser helpers are required.

## Install

1. Copy `about-the-developer` inside the destination app source folder. In Xcode,
   add it as a group with target membership, not as an opaque blue resource folder.
   Xcode synchronized app folders (as in SF POPOS and NY POPS) discover it automatically.
2. Include `AboutTheDeveloperView.swift` in Compile Sources and
   `DeveloperAssets.xcassets` / `DeveloperProfile.xcstrings` in the app's resources.
   Markdown files are developer documentation; they need not ship in the bundle.
3. Present `AboutTheDeveloperView()` inside your existing `NavigationStack`, for example:

   ```swift
   NavigationLink("About the Developer") { AboutTheDeveloperView() }
   ```

Keep only one copy per target. The host may wrap this view to preserve app-specific
navigation behavior. SF uses `AboutMeView`; NY uses `AboutDeveloperView`.
The folder contents are identical in both apps. This is a copyable iOS feature,
not an Android implementation or a standalone Swift package.

## Files and editing

- `AboutTheDeveloperView.swift`: profile/app models, default content, complete SwiftUI
  layout, asset lookup, StoreKit overlay, in-app Safari, email action, animations.
- `DeveloperAssets.xcassets`: all six original images, including the two unused
  InspoTab and PocketPane logos. Asset names use `SnowDeveloper-` to avoid collisions.
- `DeveloperProfile.xcstrings`: all 13 existing SF English strings in a dedicated table;
  bio, badges, and app descriptions remain as displayed in the source app.
  The current SF screen has no translated entries for these keys; English is the fallback.
- `CONTENT.md`: current profile content, app links, and asset inventory.
- `LAYOUT.md`: layout and interaction details plus integration checks.

Edit `DeveloperProfile.default` for shared profile/app changes. Update the matching
content notes and copy the whole folder to other apps. Per-screen callers can pass
an alternate `DeveloperProfile` within the same target. Update age and app details
when they change; the screen does not fetch profile content from the network.
