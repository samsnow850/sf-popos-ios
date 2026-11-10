# Layout and behavior

Matches the SF POPOS developer screen: native grouped background; inline navigation
bar title; centered scrolling column capped at 520 points; 20-point horizontal inset;
16-point top and 40-point bottom inset; 32-point section spacing.

1. Hero: 136-point circular portrait, 4-point surface ring, soft blue shadow;
   centered 28-point bold greeting, 15-point biography, three vertical capsule badges.
2. My Apps: 22-point title and 13-point subtitle; three rounded cards, each with a
   70-point app icon, app name, two-line description, and blue Get capsule.
3. Let’s Connect: rounded light/dark blue gradient banner with three mountain
   silhouettes; Contact and Website capsule actions.
4. Studio footer: small globe and snowstudios.app link.

Existing SF fixed type sizes, blue accent, light/dark surfaces, and reveal animations
are retained. Missing images have system-symbol fallbacks. The tab bar is hidden
while this destination is visible; host adapters can add their own tab management.
There is no loading state because the content and artwork are bundled locally.

## Actions

- Entire app card and Get button: haptic feedback and StoreKit app overlay.
  Selecting another app dismisses/replaces the previous overlay.
- Website and footer: SafariServices sheet with a close button, large detent,
  hidden drag indicator, and page sizing on iOS 18+.
- Contact: opens Mail when a mailto handler is available; otherwise opens the studio site.

## Integration checks

Build the destination app for iOS Simulator. Confirm the compiled app includes
DeveloperProfile.strings and the SnowDeveloper image assets. Open Settings → About
the Developer, scroll through every section in light/dark appearance, and check
portrait, app icons, navigation back, each Get overlay, Website, footer, and Contact.
Test Mail on a device with a mail handler. Build success alone does not establish
live App Store availability or email delivery. Recheck narrow widths and larger
accessibility text if changing the retained layout.
