# SF POPOS experience audit — November 12, 2026

Reviewed iOS `main` at `0c6cc3c`, using the supplied “12 Mistakes Make Your App Feel CHEAP” transcript as a checklist. No application code was changed.

## Assessment

SF POPOS already has a cohesive visual identity. Its photography, restrained colors, useful entrance instructions, persistent Directions action, and recoverable Search/Favorites empty states are strengths. The best next investment is reducing uncertainty and friction, especially in dark mode, reporting, filters, accessibility, and first use. A wholesale redesign is unnecessary.

Priority definitions: P1 = address before the next release; P2 = next focused improvement pass; P3 = polish or an experiment. These priorities describe user impact, not implementation complexity.

## Findings, in recommended order

### 1. P1 — Offline download button loses its visible label in dark mode

**Reproduced.** Settings → Offline Mode in dark appearance shows a solid white button with no readable icon or label. The runtime hierarchy still identifies it as “Download for Offline Use.” Repeated captures showed the same result. Someone cannot tell what the main action does without assistive technology or guessing.

Evidence: [dark-mode screenshot](screenshots/offline-dark.jpg). Source: `SF POPOS/Helpers/OfflinePhotosSettingsSection.swift:538–563`; the prominent button inherits tint while `AccentColor` becomes white in dark appearance. The screenshot establishes the defect; the precise foreground inheritance should be verified during the fix.

**Change:** explicitly pair the primary button fill with a contrasting foreground, including disabled/loading states. Check every prominent monochrome button in both themes, including search resets and download/update actions. Acceptance: icon and action text remain readable in light/dark, enabled/disabled, and loading states.

### 2. P1 — Report submission silently fails when no issue is selected

**Reproduced.** Open a place → Report an issue → leave all switches off → Submit report. The screen remains unchanged, with no explanation. The button looks enabled. `submitReport()` immediately returns at `guard hasSelectedIssue else { return }`.

Evidence: [report screenshot](screenshots/report-no-selection.jpg). Source: `SF POPOS/Helpers/LocationReportSheet.swift:155–177, 206–208`.

**Change:** add “Select at least one issue” helper text and either disable submission until valid or show an inline validation message and move focus to it. Preserve notes after any failure. Acceptance: every tap has an understandable outcome. No valid report was sent during this audit.

### 3. P1 — Map pins are indistinguishable in the accessibility hierarchy

**Runtime hierarchy confirmed.** Dozens of map buttons are exposed as “Map Pin.” A person navigating with VoiceOver cannot distinguish the destinations from these button names. The visual map also becomes a dense cluster of overlapping red pins at its initial scale.

Evidence: [map screenshot](screenshots/map.jpg). Source: `SF POPOS/Features/Map/MapView.swift:378–405`; the button has an image but no explicit place label. This was a semantic hierarchy review, not a complete spoken VoiceOver session.

**Change:** label each button with the place name and useful status; expose selection, and give a short hint such as “Select place.” Consider clustering or a nearby-results list for the crowded downtown view. Acceptance: destinations can be selected by meaningful names without relying on pin position.

### 4. P2 — First use delays exploration and repeatedly challenges skipping

**Reproduced.** With one interest selected, the flow was welcome → interests → location → notifications → animated preparation → plan → account → skip-account confirmation → add-suggestions-to-favorites prompt → Home. Home then displayed an “App updated” sheet on this fresh installation.

The individual screens are well presented; their accumulated demands are the problem. Notification permission arrives before someone has used the guide. “Continue Without an Account” leads to “Are you sure you don't want to create an account?” rather than directly honoring the choice. The four plan rows are informational rather than direct entry points into those places.

Evidence: [interests](screenshots/interests.jpg), [plan](screenshots/plan.jpg), [fresh-install release sheet](screenshots/first-launch-release-sheet.jpg). Source: `Features/Onboarding/OnboardingFlowView.swift:260–318`; `OnboardingSteps.swift:502–524`; `Helpers/WhatsNewSheet.swift:18–21` checks version mismatch without distinguishing a new install.

**Change:** provide a direct route into browsing; honor guest continuation in one tap. Ask for notifications after a relevant action, with a specific benefit. Make suggested places openable and offer saving on the plan itself. Reserve release notes for actual upgrades and give that sheet an explicit Done button. The welcome screen can retain its legal links and visual design.

Measure whether the change improves time to first place detail and guest completion; the audit does not establish actual abandonment rates.

### 5. P2 — Filter controls lack an in-sheet reset and useful completion action

**Confirmed in UI/source.** Home has “Clear All Filters” in the results header, so filters are not globally impossible to reset. However, neither the Home nor Map filter sheet has a Reset action. Users selecting several options must dismiss the sheet to see Home results; there is no matching one-tap reset in the Map sheet. Map's zero-result state only shows a message.

Evidence: [filter sheet](screenshots/filters.jpg). Source: `Features/Filters/FilterBottomSheet.swift:169–191, 284–299`; `Features/Map/MapView.swift:300–306`.

**Change:** add Reset in both sheets, an active-filter count/summary, and a clear “Show N spaces” completion action. Add “Clear filters” directly to an empty map. Explain that multiple amenities require all selected amenities. Keep a clear distinction between resetting filters and changing sort order.

### 6. P2 — Photo preference overrides the user's selected sort

**Source-confirmed.** Home sorts by distance, name, or area and then calls `withPhotosFirst()`. That helper partitions the entire list into places with photos followed by places without photos. A farther photographed place can precede a nearer unphotographed place; A–Z is only alphabetical within each group. Metadata arriving later can also change the grouping.

Source: `SF POPOS/ContentView.swift:101–127`; `SF POPOS/Helpers/POPOSPhotoView.swift:16–30`. No real GPS distance-order test was performed.

**Change:** respect the explicit selected sort. If photo-first ordering is desired, make it a named browse option rather than an invisible override. When location is unavailable, show the actual fallback (“A–Z · Location off”) and an actionable way to enable location. Acceptance: a photo-free A sorts before a photographed Z when A–Z is selected, and distance order remains numerical regardless of photos.

### 7. P2 — Important text truncates, including at default size

**Reproduced.** The report form truncates “Photos are not related to this place” at the default text size. At the largest accessibility text size, a featured place becomes “101 Cali...” and the discovery subtitle is cut off. The fixed 250-point featured-card width and one-line name limit are a poor fit for large type. Report labels use a fixed 14.5-point font and one-line limit.

Evidence: [report](screenshots/report-no-selection.jpg), [largest text size](screenshots/home-largest-text.jpg). Source: `Helpers/LocationReportSheet.swift:238–268`; `Features/Home/LocationRowView.swift:214–229`; `ContentView.swift:204`.

**Change:** wrap issue labels, use scalable text styles, and switch featured cards to wider or vertical layouts at accessibility sizes. Give place identity and access constraints priority over decorative imagery. Verify long names, long translations, and larger text; do not merely shrink all text to fit.

### 8. P2 — “Accessible” implies more certainty than the data supports

**Source-confirmed modeling concern; not field-verified.** Detail displays “Accessible” whenever the accessibility string is nonempty. The accessibility filter similarly accepts any nonempty string and even generic mentions of “accessible,” “accessibility,” or “wheelchair” in descriptions. Bundled values include “Direct” and “Indirect,” which alone do not establish a step-free route, elevator availability, or wheelchair suitability.

Source: `Features/Detail/LocationDetailView.swift:650–652`; `POPOSShared/Sources/POPOSShared/POPOSFilters.swift:351–360`; bundled examples in `LocationDataManager.swift:61–88`.

**Change:** preserve actual access notes and distinguish confirmed step-free access, access with conditions, and unknown. Only include a place in a specifically wheelchair-accessible filter when supported by explicit structured evidence. Avoid converting missing or ambiguous details into a positive badge. Verify the underlying records separately.

### 9. P2 — Direct account entry lacks nearby legal links

**Source review.** Welcome and onboarding account screens provide Privacy Policy and Terms links. The separate authentication form used from Settings does not include those links in `AuthFlowViews.swift`, despite providing a Sign Up mode. Users can reach account creation without coming directly from the onboarding disclosure screen.

**Change:** place concise privacy/terms links alongside account creation in every entry path, with clear copy about what account creation does. This is a trust/consistency finding, not a legal-compliance determination.

### 10. P3 — Artificial waiting and system-facing copy dilute otherwise useful feedback

**Source-confirmed.** Surprise Me adds a random 2.2–3.5 second delay before presenting an already local random choice. Onboarding preparation includes staged pauses before the actual ranking. Several authentication fallbacks expose implementation language such as “Unable to find root view controller” and “No client ID found in Firebase configuration.”

Source: `ContentView.swift:514–532`; `OnboardingSteps.swift:293–309`; `Helpers/AuthFlowViews.swift:467, 477`; `en.lproj/Localizable.strings:230, 236`.

**Change:** keep brief celebratory motion if it adds character, but let completion follow actual work and respect reduced motion. Replace system-facing errors with a plain recovery action and retain technical details in logs. Keep an action label visible during reporting/auth requests, for example “Sending report…” rather than only a spinner.

## Check against the supplied 12 mistakes

| Article criterion | Audit result |
|---|---|
| Legal copy | Links exist in onboarding; direct authentication needs consistent links. |
| Empty-state exits | Search reset and Favorites exploration work; Map needs a direct reset. |
| Helper text | Offline estimates/Wi-Fi explanation and entrance notes are good; report selection and filter matching need guidance. |
| Success states | Favorites/visited update their visible state; source includes report/contribution success alerts. Backend submissions were not exercised. |
| Specific errors | Email/password validation exists; some auth fallbacks remain technical. |
| Loading communication | Photos have shimmer/retry; request actions can retain descriptive labels; avoid artificial delays. |
| Remember known information | Password reset is initialized with the existing email in source. Cross-device restoration was not tested. |
| Consistent icons | Overall system-symbol styling is cohesive. Map semantics need work more urgently than an icon redesign. |
| Clear action copy | Directions and Submit report are clear. Guest continuation should honor its own label; Favorites' “near you” action actually switches to Home. |
| Permission timing | Location is optional in onboarding; notifications precede exploration. Visiting Map after “Not Now” triggered the location prompt automatically. |
| Easy filter reset | Home results and Search offer resets; neither full filter sheet does, and the empty Map lacks one. |
| Preserve important text | Detail title/entrance notes wrap well; report rows and large-type featured cards truncate. |

## Preserve these strengths

- [Detail](screenshots/detail.jpg): full place name, address, entrance instructions, state feedback, persistent Directions action.
- [Favorites empty state](screenshots/favorites-empty.jpg): explains saving and provides an exploration route.
- [Search](screenshots/search-empty.jpg): clear no-results state with a working “Reset search and filters” action; tapping it restored results and cleared the query.
- Photography, monochrome controls, and small green/red state accents establish a consistent identity.
- [iPad Home](screenshots/ipad-home.jpg) uses the extra width productively with a two-column catalog rather than merely stretching the phone list.
- Offline screen explains scope, estimated size, storage use, and Wi-Fi behavior; preserve those explanations while repairing its CTA.

## Suggested delivery sequence

1. Fix dark button contrast, report validation, and meaningful map accessibility labels.
2. Repair text wrapping and accessibility layouts; align accessibility claims with explicit data.
3. Add filter resets/counts and respect selected sorting.
4. Simplify onboarding, defer notification requests, and suppress release notes on first installation.
5. Standardize legal links, errors, and request feedback across entry points; then evaluate lighter visual refinements.

## Verification and limits

- Debug simulator build succeeded; launched the actual app on iPhone 17e / iOS 27.2.
- Manually traversed guest onboarding with a rooftop interest, skipping location/notifications/account; visited Home, filters, detail, report, Map, Favorites, Search, Settings, Offline Mode, and direct auth entry.
- Checked light and dark appearance plus the largest accessibility text size on iPhone; restored the phone simulator's light appearance and standard large text afterward.
- Launched the same build on iPad (A16) / iOS 27.2 and visually reviewed portrait Home. This was a layout smoke check, not full tablet flow coverage. The iPad used the debug onboarding-skip argument.
- `swift test --package-path POPOSShared`: **90 tests passed, 0 failures**. Existing test-fixture warnings concern `NSLock.lock/unlock` from async contexts and future Swift 6 language mode.
- Source references supplement runtime evidence; source-only findings are labeled above. Existing UI tests were inspected but not run as a suite.
- No authenticated account, live report submission, purchase/tip transaction, offline download completion, real loss of connectivity, physical-device GPS, full VoiceOver session, iPhone Duo, Watch, or Android audit was performed. No production data was intentionally changed. No general performance or backend reliability conclusion follows from this review.
- Screenshots and this report are the only repository additions. Image dimensions were optimized by the capture tool; screenshots remain evidence of layout and visible states, not pixel-density measurements.
