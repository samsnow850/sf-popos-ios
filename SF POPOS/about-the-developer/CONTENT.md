# Content reference

The executable source of truth is `DeveloperProfile.default` in
`AboutTheDeveloperView.swift`; the dedicated string catalog holds UI translations.
This document records the SF POPOS content copied on 2026-10-23 without inventing
new profile details or app listings.

- Name: Sam. Greeting: Hi, I'm Sam.
- Bio: I’m 18 and currently studying Computer Science & Engineering at the University
  of Nevada, Reno. I was born in Petropavl, Kazakhstan, grew up in San Francisco,
  and build apps through Snow Studios. I love creating useful, simple products
  that people actually enjoy using.
- Badges: 🎓 University of Nevada, Reno; </> Computer Science & Engineering; 📱 Mobile Apps.
- Contact: support@snowstudios.app (subject: Hello Sam).
- Website: https://snowstudios.app/

| App | Description | App Store ID |
| --- | --- | --- |
| SF POPOS | Discover San Francisco’s public open spaces. | 6749281919 |
| NY POPS | Explore public open spaces in New York. | 6760239983 |
| Shelf Track | Simple inventory and item tracking. | 6761561265 |

Each Get button uses its row's App Store ID in a StoreKit overlay. Full App Store
URLs remain in the app models for callers; the website footer opens the studio site.

## Original image inventory

All original image bytes are retained inside their corresponding imagesets:
`samuel_snow.jpg`, `sf-popos-icon.png`, `nypops-logo.png`, `shelftrack-logo.png`,
`inspotab-logo.png`, `pocketpane-logo.png`.
The last two logos are preserved for reuse but are not listed as apps in the SF screen.
