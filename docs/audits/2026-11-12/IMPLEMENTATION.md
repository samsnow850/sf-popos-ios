# Experience audit implementation

Implemented on `codex/experience-audit-fixes`. The original [audit](APP-EXPERIENCE-AUDIT.md) records the before state; this file records the changes.

## Changes

- Prominent monochrome buttons explicitly use a contrasting foreground. This includes offline download, search recovery, contribution/report actions, app updates, and retry actions.
- Reports explain that an issue is required, disable submission until one is selected, use native grouped issue switches and compact native Cancel/Submit navigation actions, and retain a readable “Sending report…” label during requests. Issue labels wrap and scale; the notes field can grow.
- Map pins expose their place names, hours, selection, and an interaction hint. Empty map results have a direct filter reset. Visiting Map no longer automatically requests location; the user can choose the location control.
- Both full filter sheets offer Reset filters and a top-right close control. The fixed result-count footer and Show spaces action were removed following review. Amenity matching explains that all selected amenities are required. Distance sorting explains its A–Z fallback and provides a location/settings action. Resetting filters preserves sorting.
- The Home catalog respects distance, A–Z, and area order across photographed and unphotographed places. Featured recommendations retain their photography preference.
- Featured names and summaries wrap. At accessibility text sizes, recommendations stack vertically and catalog identity/amenity rows adapt vertically.
- Access filtering requires an explicit positive entrance/route note or an explicit curated access tag. Generic “Direct”/“Indirect” values, negative notes, and generic mentions in descriptions no longer produce an unconditional positive match. Detail pages retain the original access notes and distinguish reported access from unconfirmed step-free access.
- Onboarding changes were reverted following review. The welcome, interests, location, notifications, plan-building, plan, account screen and its supporting copy, guest confirmation, and suggested-favorites prompt use the pre-audit implementation.
- New installations establish a release-note baseline without showing an “App updated” sheet. Actual upgrade notes have a top-right X close action.
- Direct authentication forms include Privacy Policy and Terms links. Technical setup errors use a recovery message rather than controller/configuration terminology.
- Surprise Me keeps a brief transition rather than a random multi-second wait, skips the wait under Reduce Motion, and suppresses its dice animation under Reduce Motion. Onboarding timing is unchanged.
- Favorites' exploration action now says “Browse spaces,” matching its destination.

## Verification

- Debug simulator builds succeeded.
- Shared package: **91 tests passed**, including access-evidence regression cases.
- Targeted UI coverage: immediate exploration without upgrade/account prompts; filter resets; report selection validation; named map pins; optional plan → detail → exploration; search recovery; featured-place navigation; Surprise Me. All eight passed.
- Both granted/denied location-permission return tests passed. Navigation/reporting rechecks after layout refinements also passed, including a final reporting check after button-style changes. In total, **10 distinct UI tests passed**.
- Manual checks include dark-mode offline button contrast and the largest accessibility text size. Updated captures are in [after](after/).
- The final build was installed and launched on iPad (A16); the portrait Home layout smoke check passed. The phone simulator was returned to light appearance and standard text size.
- `git diff --check` and English strings-file validation passed. Changes remain local and uncommitted.

## Updated screenshots

| State | Screenshot |
|---|---|
| Immediate exploration | [Welcome](after/welcome.jpg) |
| Filter reset without a bottom action | [Active filters](after/filters-active.jpg) |
| Report validation, disabled action | [No issue selected](after/report-no-selection.jpg) |
| Report action enabled | [Issue selected](after/report-ready.jpg) |
| Dark-mode download action | [Offline Mode](after/offline-dark.jpg) |
| Largest accessibility text | [Home](after/home-largest-text.jpg) |
| Tablet layout | [iPad Home](after/ipad-home.jpg) |

## Remaining boundaries

No production report, account creation, purchase, deployment, or backend change was performed. Signed-in cloud sync, completed offline downloads, real-device GPS, and a full spoken VoiceOver session still require release QA. Map clustering remains a separate design improvement; this pass fixes pin semantics and recovery controls. New copy has English strings and uses the app's existing English fallback in languages whose translations have not yet been added. Android and Watch interfaces were not changed.

## Review adjustments

- Replaced the App updated sheet's bottom Done button with a top-right X.
- Removed the fixed bottom action and count from both Home and Map filter sheets, retaining Reset filters.
- Updated the version 3.3 changelog and filter regression check to match.

- Refined reporting to use a native Form and navigation bar with a compact Submit action, replacing the custom issue card and oversized bottom button. The notes view is unchanged.

- Report Cancel now matches Suggest an Update's anchored discard menu when an issue is selected or notes contain text. Discard closes the report; Keep Editing preserves the draft. Clean reports close immediately via Cancel. Swipe-to-dismiss is disabled for the report sheet and its drag indicator is hidden. The notes field is unchanged.

- Restored the welcome screen to one Continue button leading into onboarding. Removed the direct-exploration shortcut and Find my first spaces action; updated release copy and the navigation regression check. Earlier welcome screenshots predate this correction.

- Fully restored onboarding from pre-audit commit `0c6cc3c`, including the original sign-in step after the plan, supporting text, notification step, plan-building timing, and confirmations. Removed tests and public release claims for the reverted onboarding changes. Older onboarding screenshots and test records above describe superseded drafts.
