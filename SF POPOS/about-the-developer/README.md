# About the Developer (Snow Studios Universal Component)

Self-contained Snow Studios developer screen for **iOS 17+ / SwiftUI**.
Connects directly to the live Snow Studios read-only publication endpoint:
`https://snowstudios.app/api/public/developer-profile`

This component is designed to be copied directly into any Snow Studios iOS app project (SF POPOS, NY POPS, Shelf Track, InspoTab, PocketPane, Piste, Corner Clash).

## Catalog ID & Self-Exclusion Configuration

In each app where you drop this component, open `AboutTheDeveloperView.swift` and update `DeveloperAppConfiguration`:

```swift
public enum DeveloperAppConfiguration {
    /// Set this to your app's catalog ID in Snow Studios:
    /// - SF POPOS:     "sf_popos"     (slug: "sf-popos")
    /// - NY POPS:      "ny_pops"      (slug: "ny-pops")
    /// - Shelf Track:  "shelf_track"  (slug: "shelf-track")
    /// - InspoTab:     "inspotab"     (slug: "inspotab")
    /// - PocketPane:   "pocketpane"   (slug: "pocketpane")
    /// - Piste:        "piste"        (slug: "piste")
    /// - Corner Clash: "corner_clash" (slug: "corner-clash")
    public static let currentAppCatalogID = "sf_popos"
    public static let currentAppSlug = "sf-popos"
}
```

When displaying the "My Apps" catalog, the host app excludes itself automatically so users discover your other apps.

## Features & Implementation

1. **Remote Feed & Offline Caching**:
   - Fetches live publication from `https://snowstudios.app/api/public/developer-profile`.
   - Caches to `UserDefaults` under key `"SnowStudiosDeveloperProfileCacheKey"`.
   - Bundles initial snapshot `DeveloperProfile.json` for immediate first-launch display without network lag.
   - Preserves cached content on network failures, timeouts, or unsupported schema versions. Screen never blanks.
   - Throttles automatic background refreshes (30-second window) and deduplicates in-flight requests.
   - Automatically refreshes quietly on app resume / scene active and provides pull-to-refresh (`.refreshable`).

2. **StoreKit SKOverlay**:
   - Apps supporting iOS with a numeric `appStoreID` display a "GET" button that presents the native iOS `SKOverlay` bottom sheet.
   - macOS-only apps (like PocketPane) never trigger an iOS `SKOverlay` and instead open their website or store link in in-app Safari.
   - Chrome extensions (like InspoTab) open their web URL in in-app Safari.
   - Apps with no valid links do not render active download buttons.

3. **Lucide Icon Mapping**:
   - Feed icon identifiers (`apple`, `play`, `instagram`, `github`, `linkedin`, `twitter`, `youtube`, `mail`, `globe`, etc.) are mapped gracefully to SF Symbols with a stable `link` fallback.

4. **Security & Links**:
   - Strictly enforces safe `https` external URLs in `SFSafariViewController`.
   - Contact email opens the system email composer (`mailto:support@snowstudios.app?subject=Hello%20Sam`).
   - Read-only public feed only; requires no API keys, tokens, or auth configuration.

5. **Accessibility & Design System**:
   - Matches iOS human interface guidelines, supporting Dynamic Type, light/dark appearances, and small screen form factors (iPhone SE to iPad).

## How to Install in Another App Project

1. Copy the `about-the-developer/` folder into the app's Xcode group.
2. Ensure `DeveloperProfile.json`, `DeveloperAssets.xcassets`, and `DeveloperProfile.xcstrings` are added to the app target resources.
3. Update `DeveloperAppConfiguration.currentAppCatalogID` and `currentAppSlug` for that app.
4. Add a `NavigationLink` in Settings or About area:
   ```swift
   NavigationLink(destination: AboutTheDeveloperView()) {
       Label("About the Developer", systemImage: "person.crop.circle")
   }
   ```
