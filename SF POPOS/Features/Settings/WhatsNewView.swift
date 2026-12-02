//
//  WhatsNewView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import FirebaseAnalytics
import SwiftUI

struct WhatsNewView: View {
    var body: some View {
        List {
            Section {
                ChangelogVersionView(
                    version: "v3.7",
                    date: WhatsNewPresentation.releaseDate,
                    newFeatures: [WhatsNewPresentation.feature],
                    introduction: WhatsNewPresentation.introduction,
                    featureHeading: WhatsNewPresentation.featureHeading,
                    closing: WhatsNewPresentation.closing
                )
            } header: {
                Text("v3.7")
            }

            // v3.6
            Section {
                ChangelogVersionView(
                    version: "v3.6",
                    date: "December 1, 2026",
                    newFeatures: [
                        "Apple Watch app is back, redesigned from the ground up",
                        "Apple Watch complications and Smart Stack widgets for Open Now and Saved Spaces",
                        "Apple Watch shows live hours, closures, and ratings synced from your iPhone",
                        "Apple Watch Open Now page sorted by distance, with a map and walking directions"
                    ],
                    uiImprovements: [
                        "Redesigned sign in and sign up with a San Francisco photo background",
                        "Redesigned About POPOS to explain what POPOS are and how to use the app",
                        "Native Reset Password screen",
                        "Delete Account now lives in Settings under a new Reset section"
                    ],
                    technicalImprovements: [
                        "Rebuilt natively for iPhone and iPad for a faster, more reliable experience",
                        "The Apple Watch app is about 90% smaller and now supports all 16 app languages",
                        "Contact Us now opens the SF POPOS contact page"
                    ],
                    bugFixes: [
                        "Minor bug fixes and performance improvements"
                    ],
                    removed: [
                        "Leave Feedback",
                        "Occasional reminders setting"
                    ]
                )
            } header: {
                Text("v3.6")
            }

            // v3.5
            Section {
                ChangelogVersionView(
                    version: "v3.5",
                    date: "December 1, 2026",
                    newFeatures: [
                        "Reviews now appear on place info cards",
                        "Websites now appear on place info cards"
                    ],
                    uiImprovements: [
                        "Redesigned place info cards for a cleaner, easier-to-read layout",
                        "The bottom navigation bar now stays full size when you scroll",
                        "\"Photo Coming Soon\" placeholders now match your theme in dark mode",
                        "\"About the Developer\" now focuses on Shelf Track"
                    ],
                    technicalImprovements: [
                        "Rebuilt with Expo 58 for a faster, more consistent experience on iPhone and Android",
                        "Updated links to the new SF POPOS website pages for privacy, terms, and contact"
                    ],
                    bugFixes: [
                        "Minor bug fixes and performance improvements"
                    ],
                    removed: [
                        "Apple Watch support",
                        "Collections",
                        "Surprise Me",
                        "Support SF POPOS"
                    ]
                )
            } header: {
                Text("v3.5")
            }

            // v3.4
            Section {
                ChangelogVersionView(
                    version: "v3.4",
                    date: "November 12, 2026",
                    newFeatures: [
                        "Updated About the Developer with live updates from Snow Studios",
                        "Added post-update check-in feedback",
                        "Added feedback page support"
                    ],
                    uiImprovements: [
                        "Polished Let's Connect actions with Email and Website shortcuts",
                        "Added robust fallbacks to prevent raw technical keys"
                    ],
                    bugFixes: [
                        "Fixed check-in submission permissions and security rules",
                        "Fixed button labels and icons across light and dark appearances"
                    ]
                )
            } header: {
                Text("v3.4")
            }

            // v3.3
            Section {
                ChangelogVersionView(
                    version: "v3.3",
                    date: "November 12, 2026",
                    newFeatures: [
                        "Updated About the Developer",
                        "Post-update check-in feedback"
                    ],
                    uiImprovements: [
                        "Native controls for reporting issues",
                        "Discard confirmation protects unfinished reports",
                        "Improved layouts for larger text",
                        "Clearer access details and account screens"
                    ],
                    bugFixes: [
                        "Fixed sorting and filter reset behavior",
                        "Fixed dark mode and disabled button contrast",
                        "Improved map accessibility and permission handling"
                    ]
                )
            } header: {
                Text("v3.3")
            }

            // v3.2
            Section {
                ChangelogVersionView(
                    version: "v3.2",
                    date: "November 9, 2026",
                    newFeatures: [
                        "Support for iPhone Duo",
                        "Updated homepage",
                        "Updated favorites"
                    ]
                )
            } header: {
                Text("v3.2")
            }

            // v3.1
            Section {
                ChangelogVersionView(
                    version: "v3.1",
                    date: "October 23, 2026",
                    newFeatures: [
                        "Added a dedicated About the Developer page",
                        "Added a dedicated About the App page"
                    ]
                )
            } header: {
                Text("v3.1")
            }

            // v3.0
            Section {
                ChangelogVersionView(
                    version: "v3.0",
                    date: "October 20, 2026",
                    newFeatures: [
                        "Compact headers across all pages for a cleaner view",
                        "Suggest updates to place descriptions, hours, or amenities without needing photos",
                        "Direct support for both Apple Mail and Gmail in Contact Us",
                        "Seasonal app icon support with classic and Halloween styles"
                    ],
                    uiImprovements: [
                        "Restored classic native blue accent and toggle styling across the app",
                        "Refined Favorites dropdown with icons for All, Favorites, and Visited",
                        "Cleaner button styling on onboarding and alerts",
                        "Updated map detail controls and close buttons",
                        "Hidden bottom navigation bar on notifications page"
                    ],
                    bugFixes: [
                        "Fixed directions button styling from map detail view",
                        "Fixed discard changes confirmation in suggest an update",
                        "Removed legacy feedback section",
                        "Fixed icon tinting and dark mode contrast across dialogs",
                        "General performance and reliability improvements"
                    ]
                )
            } header: {
                Text("v3.0")
            }

            // v2.9
            Section {
                ChangelogVersionView(
                    version: "v2.9",
                    date: "October 12, 2026",
                    bugFixes: [
                        "Fixed dark mode buttons"
                    ]
                )
            } header: {
                Text("v2.9")
            }

            // v2.8
            Section {
                ChangelogVersionView(
                    version: "v2.8",
                    date: "October 12, 2026",
                    newFeatures: [
                        "Device storage and download notifications in Offline Mode",
                        "Recenter the map to show all locations"
                    ],
                    uiImprovements: [
                        "Cleaner offline downloads while you explore the app",
                        "Softer headers and a refreshed black-and-white appearance",
                        "Smoother place details and simpler account controls"
                    ],
                    bugFixes: [
                        "Fixed collection and account confirmation layouts",
                        "Minor bug fixes and improvements"
                    ]
                )
            } header: {
                Text("v2.8")
            }

            // v2.7
            Section {
                ChangelogVersionView(
                    version: "v2.7",
                    date: "October 6, 2026",
                    newFeatures: [
                        "Clearer open/closed status",
                        "“Getting inside” directions on place details when entrance or access notes are available",
                        "Tap photos on a place to view them full screen"
                    ],
                    uiImprovements: [
                        "Places with photos show up first in Home, Search, and Favorites",
                        "Reset search and filters from the Search empty state",
                        "Cleaner Settings links and license browsing"
                    ],
                    bugFixes: [
                        "Fixed account deletion"
                    ]
                )
            } header: {
                Text("v2.7")
            }

            // v2.6
            Section {
                ChangelogVersionView(
                    version: "v2.6",
                    date: "October 2, 2026",
                    newFeatures: [
                        "Home greetings that change with the time of day",
                        "Contact Us quick action when you long-press the app",
                        "Contact Us now opens in-app email"
                    ],
                    uiImprovements: [
                        "Updated onboarding flow",
                        "Redesigned About Me and About POPOS pages",
                        "Updated Favorites empty state",
                        "Liquid Glass buttons on the map",
                        "New Settings icons and cleaner alerts"
                    ],
                    bugFixes: [
                        "Minor bug fixes"
                    ]
                )
            } header: {
                Text("v2.6")
            }

            // v2.5
            Section {
                ChangelogVersionView(
                    version: "v2.5",
                    date: "September 17, 2026",
                    newFeatures: [
                        "Send a place from your Apple Watch to your iPhone",
                        "Filter by photos on Apple Watch",
                        "Create, rename, and delete collections from the Favorites tab",
                        "Email support directly from the FAQ and Settings",
                        "Updated FAQ with new questions and answers"
                    ],
                    uiImprovements: [
                        "Redesigned the place details page with a cleaner layout and updated fonts",
                        "Amenities now show as simple tags that are easier to scan",
                        "Favorite, Visited and Collections buttons have a fresh new look",
                        "Improved collection maps and layouts",
                        "Cleaner buttons in alerts and menus",
                        "Simplified photo filters and black checkmarks in Filters",
                        "Removed duplicate amenity tags",
                        "Sign-in buttons now use consistent wording"
                    ],
                    bugFixes: [
                        "Fixed the map not loading in collections",
                        "Fixed place descriptions showing in English for some locations in other languages",
                        "Fixed Collections not being translated",
                        "Fixed some amenity tags not being translated",
                        "Fixed the Apple sign-in button not being translated in some languages",
                        "Fixed duplicate and outdated Apple Watch prompts",
                        "Minor bug fixes"
                    ]
                )
            } header: {
                Text("v2.5")
            }

            // v2.4
            Section {
                ChangelogVersionView(
                    version: "v2.4",
                    date: "September 14, 2026",
                    newFeatures: [
                        "Added support for iOS 27",
                        "Added support for iOS 17"
                    ],
                    bugFixes: [
                        "Fixed a bug where some icons accidentally had accent color support"
                    ]
                )
            } header: {
                Text("v2.4")
            }

            // v2.3
            Section {
                ChangelogVersionView(
                    version: "v2.3",
                    date: "September 1, 2026",
                    newFeatures: [
                        "Filter the list to places with or without photos",
                        "Live Google ratings and reviews on supported locations — tap the star badge to see real ratings and review snippets"
                    ],
                    uiImprovements: [
                        "Redesigned filters — full-screen overlay with pill sort chips, amenity grid, and clearer open/closed options",
                        "Create a new collection from the Saved + menu",
                        "Report an issue sheet opens fully expanded with sticky action buttons"
                    ],
                    bugFixes: [
                        "Improved reliability when loading live Google ratings",
                        "Minor bug fixes and improvements"
                    ]
                )
            } header: {
                Text("v2.3")
            }

            // v2.2
            Section {
                ChangelogVersionView(
                    version: "v2.2",
                    date: "September 1, 2026",
                    newFeatures: [
                        "New Home Screen and Lock Screen widgets for open POPOS and your saved spaces",
                        "Quick filters for Open Now and popular amenities in Home and Search",
                        "Connect or disconnect email and password sign-in alongside Google and Apple"
                    ],
                    uiImprovements: [
                        "Redesigned location details with clearer hours, ratings, address, and access information",
                        "Updated location cards to highlight useful amenities",
                        "Simplified Favorites with clearer actions and empty states",
                        "Redesigned Offline Guide downloads with section selection, size estimates, and confirmation before downloading",
                        "Added Black as an accent color option"
                    ],
                    technicalImprovements: [
                        "Expanded and improved translations across supported languages",
                        "Improved offline downloads and saved-space widget updates"
                    ],
                    bugFixes: [
                        "Fixed minor localization issues",
                        "Minor bug fixes and improvements"
                    ]
                )
            } header: {
                Text("v2.2")
            }

            // v2.1
            Section {
                ChangelogVersionView(
                    version: "v2.1",
                    date: "August 16, 2026",
                    newFeatures: [
                        "Admin Manage Places: list every POPOS and hide or show any location for everyone without an app update",
                        "Edit place details live — name, address, description, type, amenities, hours, and map coordinates",
                        "Add, replace, or remove photos from Admin, with changes pushing to all users"
                    ],
                    technicalImprovements: [
                        "Live location updates sync from Firebase so small catalog changes reach everyone on the next open"
                    ]
                )
            } header: {
                Text("v2.1")
            }

            // v2.0
            Section {
                ChangelogVersionView(
                    version: "v2.0",
                    date: "August 5, 2026",
                    uiImprovements: [
                        "Refreshed Google and Apple login buttons",
                        "Redesigned the Account page with a cleaner, consistent layout",
                        "Added Connected Accounts for email, Google, and Apple",
                        "Added options to connect or disconnect Google and Apple accounts",
                        "Updated website, contact, and legal links"
                    ],
                    bugFixes: [
                        "Improved profile photo action icons and styling",
                        "Minor bug fixes and improvements"
                    ]
                )
            } header: {
                Text("v2.0")
            }

            // v1.9
            Section {
                ChangelogVersionView(
                    version: "v1.9",
                    date: "July 31, 2026",
                    newFeatures: [
                        "Much smaller app download — photos load as you browse",
                        "Optional offline photos from Settings"
                    ]
                )
            } header: {
                Text("v1.9")
            }

            // v1.8.2
            Section {
                ChangelogVersionView(
                    version: "v1.8.2",
                    date: "July 28, 2026",
                    uiImprovements: [
                        "Redesigned onboarding with cards you can flick around",
                        "Onboarding slides now bounce as you move between them",
                        "Location and notification access are requested at the end of onboarding",
                        "Redesigned Surprise Me loading experience"
                    ],
                    bugFixes: [
                        "Crocker Galleria is open again"
                    ]
                )
            } header: {
                Text("v1.8.2")
            }

            // v1.8.1
            Section {
                ChangelogVersionView(
                    version: "v1.8.1",
                    date: "June 14, 2026",
                    newFeatures: [
                        "Report an issue with a place"
                    ],
                    uiImprovements: [
                        "Account has its own page",
                        "Updated delete account flow",
                        "Favorites: All, Favorites, and Visited"
                    ],
                    technicalImprovements: [
                        "iOS 17+ support"
                    ]
                )
            } header: {
                Text("v1.8.1")
            }

            // v1.8.0
            Section {
                ChangelogVersionView(
                    version: "v1.8.0",
                    date: "May 7, 2026",
                    newFeatures: [
                        "Added 28 new POPOS locations",
                        "Tab Bar Haptics setting"
                    ],
                    uiImprovements: [
                        "Updated Account page and delete account flow",
                        "Favorites filter: All, Favorites, and Visited",
                        "Home tab re-tap scrolls to the top",
                        "Login and Sign Up polish in Dark mode",
                        "Location detail title appears in the nav bar on scroll"
                    ],
                    bugFixes: [
                        "Apple Watch: new locations and Settings improvements",
                        "Minor bug fixes and improvements"
                    ]
                )
            } header: {
                Text("v1.8.0")
            }

            // v1.7.1
            Section {
                ChangelogVersionView(
                    version: "v1.7.1",
                    date: "April 28, 2026",
                    uiImprovements: [
                        "Updated Settings page UI",
                        "Updated Account page",
                        "Updated profile picture support",
                        "Updated legal pages"
                    ],
                    bugFixes: [
                        "Minor bug fixes and improvements"
                    ]
                )
            } header: {
                Text("v1.7.1")
            }

            // v1.7.0
            Section {
                ChangelogVersionView(
                    version: "v1.7.0",
                    date: "March 21, 2026",
                    newFeatures: [
                        "Sort and filter locations by amenities"
                    ],
                    uiImprovements: [
                        "Updated amenity icons",
                        "Share button moved to the top right for a cleaner experience"
                    ],
                    bugFixes: [
                        "Minor bug fixes and improvements"
                    ]
                )
            } header: {
                Text("v1.7.0")
            }
            
            // v1.6.9
            Section {
                ChangelogVersionView(
                    version: "v1.6.9",
                    date: "February 20, 2026",
                    newFeatures: [
                        "Added support for tinted app icon",
                        "New onboarding background video"
                    ],
                    uiImprovements: [
                        "Navigation bar minimizes on scroll"
                    ],
                    bugFixes: [
                        "Fixed issues in several languages",
                        "Other minor bug fixes and improvements"
                    ]
                )
            } header: {
                Text("v1.6.9")
            }
            
            // v1.6.8
            Section {
                ChangelogVersionView(
                    version: "v1.6.8",
                    date: "December 23, 2025",
                    newFeatures: [
                        "Added support for multiple languages, including English, Spanish, Chinese (Simplified), Japanese, Filipino, Korean, French, Kazakh, Cantonese, Hebrew, and German, with more coming soon",
                        "You can now filter locations directly on the map for faster discovery",
                        "Added a new POPOS location: Daggett Park",
                        "Filters are smarter and now automatically exclude closed locations",
                        "New filter option for places that are open 24/7",
                        "Updated app shortcuts for quicker access to key features",
                        "Improved the Surprise Me loading experience",
                        "Push notifications have been refreshed and improved"
                    ],
                    uiImprovements: [
                        "Images are now larger on tablets, making locations easier to view",
                        "Fixed an issue on tablets where search results appeared too large",
                        "Cleaned up and improved in-app links",
                        "Updated the About page with clearer and more up-to-date information"
                    ],
                    technicalImprovements: [
                        "Fixed minor bugs and made general performance improvements",
                        "When deleting the app, you can now leave feedback to help shape future updates"
                    ],
                    removed: [
                        "Removed App Clip"
                    ]
                )
            } header: {
                Text("v1.6.8")
            }
            
            // v1.6.7
            Section {
                ChangelogVersionView(
                    version: "v1.6.7",
                    date: "December 15, 2025",
                    newFeatures: [
                        "Added Google/added account so you can log into your accounts and save all of your data to your account",
                        "New search page"
                    ],
                    uiImprovements: [
                        "Remove the header from the map page",
                        "Bottom navbar now shows on all pages except for the popos overlays"
                    ],
                    bugFixes: [
                        "Minor bugs and fixes"
                    ]
                )
            } header: {
                Text("v1.6.7")
            }
            
            // v1.6.6
            Section {
                ChangelogVersionView(
                    version: "v1.6.6",
                    date: "December 18, 2025",
                    newFeatures: [
                        "Added a new toggle to choose how your links open inside the app"
                    ],
                    uiImprovements: [
                        "Updated Home page UI",
                        "Updated settings page UI"
                    ],
                    bugFixes: [
                        "Minor bugs and fixes"
                    ]
                )
            } header: {
                Text("v1.6.6")
            }
            
            // v1.6.5
            Section {
                ChangelogVersionView(
                    version: "v1.6.5",
                    date: "December 11, 2025",
                    technicalImprovements: [
                        "Added iOS 26 support"
                    ],
                    bugFixes: [
                        "Fixed a bunch of minor bugs and improvements"
                    ]
                )
            } header: {
                Text("v1.6.5")
            }
            
            // v1.6.4
            Section {
                ChangelogVersionView(
                    version: "v1.6.4",
                    date: "November 25, 2025",
                    newFeatures: [
                        "Now available on your Apple Watch!"
                    ],
                    technicalImprovements: [
                        "Switched to natively built on iOS"
                    ],
                    bugFixes: [
                        "Fixed a bunch of minor bugs and improvements",
                        "Fixed an issue where users couldn't find their current location on the map"
                    ]
                )
            } header: {
                Text("v1.6.4")
            }
            
            // v1.6.3
            Section {
                ChangelogVersionView(
                    version: "v1.6.3",
                    date: "November 14, 2024",
                    bugFixes: [
                        "Minor fixes and improvements"
                    ]
                )
            } header: {
                Text("v1.6.3")
            }
            
            // v1.6.2
            Section {
                ChangelogVersionView(
                    version: "v1.6.2",
                    date: "November 13, 2024",
                    newFeatures: [
                        "Added an \"X\" close button to the recommended-permissions overlay during onboarding, plus haptic feedback"
                    ],
                    uiImprovements: [
                        "Updated onboarding text to: \"Welcome to San Francisco's privately owned public open spaces.\"",
                        "Updated iOS 26 icons",
                        "Updated the homepage UI",
                        "Updated the Visited Places overlay"
                    ],
                    bugFixes: [
                        "Fixed incorrect information shown during onboarding",
                        "Reduced excess padding on the Map page"
                    ],
                    removed: [
                        "Removed Shortcuts"
                    ]
                )
            } header: {
                Text("v1.6.2")
            }
            
            // v1.6.1
            Section {
                ChangelogVersionView(
                    version: "v1.6.1",
                    date: "September 27, 2025",
                    bugFixes: [
                        "Fix an issue where, when you mark a place as visited, it wouldn't save"
                    ]
                )
            } header: {
                Text("v1.6.1")
            }
            
            // v1.6
            Section {
                ChangelogVersionView(
                    version: "v1.6",
                    date: "September 26, 2025",
                    newFeatures: [
                        "Added legal links to the profile page",
                        "Added weather integration",
                        "Added loading messages",
                        "Added pull to reload",
                        "Added copy to clipboard",
                        "Added FAQ",
                        "Added IOS 26 support",
                        "Added android 16 support",
                        "Added interactive map in POPOS detail modal",
                        "Added surprise me button",
                        "Added Visted Places"
                    ],
                    uiImprovements: [
                        "Updated POPOS Detail UI",
                        "Updated a few links",
                        "Updated edge-to-edge",
                        "Updated map",
                        "Updated icons",
                        "Updated homepage UI",
                        "Updated sharing"
                    ],
                    bugFixes: [
                        "Fixed an issue with the \"Rate Us\"",
                        "Fixed search bar issue"
                    ],
                    removed: [
                        "Removed \"Recent Searches\"",
                        "Removed Search Bar from Favorites",
                        "Removed the User's name added to the loading screen"
                    ]
                )
            } header: {
                Text("v1.6")
            }
            
            // v1.5
            Section {
                ChangelogVersionView(
                    version: "v1.5",
                    date: "September 5, 2025",
                    newFeatures: [
                        "POPOS Cards now display distance",
                        "Reset data functionality",
                        "Developer mode",
                        "User's name added to loading screen",
                        "Enhanced themes",
                        "Updated notifications"
                    ],
                    uiImprovements: [
                        "Updated profile page",
                        "Updated settings page UI",
                        "Updated filters"
                    ],
                    bugFixes: [
                        "Fixed welcome message on the homepage from loading each time"
                    ],
                    removed: [
                        "543 Howard (Office building is for lease and no longer open)"
                    ]
                )
            } header: {
                Text("v1.5")
            }
            
            // v1.4
            Section {
                ChangelogVersionView(
                    version: "v1.4",
                    date: "August 30, 2025",
                    newFeatures: [
                        "Added comprehensive push notification support",
                        "Added helpful etiquette reminders for POPOS visitors",
                        "Enhanced app responsiveness and performance"
                    ],
                    uiImprovements: [
                        "Updated logo",
                        "Updated user interface and layout",
                        "Updated spacing and organization throughout the app"
                    ],
                    technicalImprovements: [
                        "Integrated expo-notifications",
                        "Improved app loading times"
                    ],
                    bugFixes: [
                        "Fixed map crashes on Android devices",
                        "Resolved various platform-specific issues"
                    ]
                )
            } header: {
                Text("v1.4")
            }
            
            // v1.3
            Section {
                ChangelogVersionView(
                    version: "v1.3",
                    date: "August 23, 2025",
                    newFeatures: [
                        "Completely redesigned onboarding with minimal white background, typewriter effect, and smooth animations",
                        "Added location permission request with auto-trigger",
                        "Replaced dots with elegant animated progress bar",
                        "Added confetti animation when completing onboarding",
                        "Added subtle haptic feedback for all button interactions throughout onboarding"
                    ],
                    uiImprovements: [
                        "Improved button fade-in and slide-up animations",
                        "Added intelligent back/forward navigation",
                        "Fixed padding and spacing issues on profile page",
                        "Improved padding and margins on favorites page",
                        "Updated app logo",
                        "Added 4-screen onboarding flow with location permission integration",
                        "Updated light/dark theme support throughout onboarding"
                    ],
                    technicalImprovements: [
                        "Improved animation performance with proper cleanup, ref management, and native driver usage",
                        "Fixed hooks usage patterns to prevent \"Rendered more hooks\" errors",
                        "Added proper cleanup for all animations, timeouts, and intervals to prevent memory leaks",
                        "Implemented smart screen tracking to prevent animation conflicts during navigation"
                    ],
                    bugFixes: [
                        "Fixed glitchy behavior when quickly navigating between onboarding screens",
                        "Resolved issues with buttons appearing on wrong screens or showing duplicate options",
                        "Fixed animation cleanup that was causing performance issues and visual glitches",
                        "Resolved Android and iOS specific issues"
                    ]
                )
            } header: {
                Text("v1.3")
            }
            
            // v1.2
            Section {
                ChangelogVersionView(
                    version: "v1.2",
                    date: "August 16, 2025",
                    newFeatures: [
                        "Added Lottie animations to the onboarding",
                        "Added reset onboarding experience button",
                        "Added tablet support"
                    ],
                    uiImprovements: [
                        "Moved \"Report Issue\" to \"Contribute to SF POPOS\" section",
                        "Added a dedicated \"Tutorial & Onboarding\" section",
                        "Removed Quick Actions",
                        "Fixed transitions"
                    ],
                    technicalImprovements: [
                        "Integrated multiple Lottie animations",
                        "Updated profile sections with better grouping",
                        "Updated onboarding with relevant animations"
                    ],
                    bugFixes: [
                        "Fixed map animation not fitting properly in circular container",
                        "Resolved profile page layout issues and improved user flow",
                        "Fixed duplicate text problems (\"Open Open\", \"Closed Closed\") and improved hours status accuracy",
                        "Added proper \"Unknown\" status display for places with unclear or unavailable hours information"
                    ]
                )
            } header: {
                Text("v1.2")
            }
            
            // v1.1.0
            Section {
                ChangelogVersionView(
                    version: "v1.1.0",
                    date: "August 12, 2025",
                    newFeatures: [
                        "Added new onboarding screen highlighting that the app is completely free",
                        "Added new section in profile to submit new POPOS locations via Google Forms"
                    ],
                    uiImprovements: [
                        "Updated filtering system with 5 core features",
                        "Removed the \"App Overview\" section from profile page",
                        "Removed glow effect from search bar on favorites page",
                        "Removed checkmark icons from amenities in POPOS detail overlays",
                        "Fixed text cutoff issue for \"Wednesday\" in POPOS schedule overlays"
                    ],
                    technicalImprovements: [
                        "Resolved missing icon mappings and type exports for improved reliability",
                        "Removed invalid onError prop and improved map error handling",
                        "Updated \"Report an Issue\" functionality to open in-app web view instead of external browser",
                        "Added \"Reset Tutorial\" functionality to properly reset onboarding state",
                        "Removed duplicate filters",
                        "Removed beta branding, welcome pop-ups, and \"thank you to our beta testers\" messages"
                    ],
                    bugFixes: [
                        "Fixed all TypeScript compilation errors",
                        "Fixed text being cut off in weekly schedule display",
                        "Fixed and issue where bottem navbar wasnt updating when switching themes"
                    ]
                )
            } header: {
                Text("v1.1.0")
            }
            
            // v1.0.0
            Section {
                ChangelogVersionView(
                    version: "v1.0.0",
                    date: "Initial Release",
                    newFeatures: [
                        "Discover San Francisco's POPOS locations",
                        "Interactive map with location details",
                        "Favorites system for saving preferred locations",
                        "Search and filtering capabilities",
                        "Dark/Light theme support"
                    ]
                )
            } header: {
                Text("v1.0.0")
            }
        }
        .hideTabBarWhenVisible()
        .analyticsScreen(name: "changelog", class: "WhatsNewView")
        .navigationTitle("nav.changelog".localized)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// Changelog Version Component
struct ChangelogVersionView: View {
    let version: String
    let date: String
    var newFeatures: [String] = []
    var uiImprovements: [String] = []
    var technicalImprovements: [String] = []
    var bugFixes: [String] = []
    var removed: [String] = []
    var introduction: String? = nil
    var featureHeading: String? = nil
    var closing: String? = nil
    
    // Helper to localize changelog items
    private func localizeChangelogItem(_ item: String, version: String, category: String, index: Int) -> String {
        // Create a key from the version, category, and index
        let key = "changelog.\(version.replacingOccurrences(of: ".", with: "_")).\(category).\(index)"
        // Use LanguageManager to get the correct bundle for localization
        let bundle = LanguageManager.shared.bundle
        let localized = NSLocalizedString(key, bundle: bundle, comment: "")
        // If no translation found, return original
        if localized == key {
            return item
        }
        return localized
    }
    
    // Helper to localize dates
    private func localizeDate(_ dateString: String) -> String {
        if dateString == "Initial Release" {
            return "changelog.date.initial_release".localized
        }
        // Convert date string to localization key
        let key = "changelog.date.\(dateString.lowercased().replacingOccurrences(of: ", ", with: "_").replacingOccurrences(of: " ", with: "_"))"
        let bundle = LanguageManager.shared.bundle
        let localized = NSLocalizedString(key, bundle: bundle, comment: "")
        // If no translation found, return original
        if localized == key {
            return dateString
        }
        return localized
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Date
            Text(localizeDate(date))
                .font(.subheadline)
                .foregroundColor(.secondary)
                .padding(.bottom, 4)

            if let introduction {
                Text(introduction)
                    .font(.subheadline)
            }

            // Added
            if !newFeatures.isEmpty {
                ChangelogSection(
                    title: featureHeading ?? "changelog.section.added".localized,
                    items: newFeatures.enumerated().map { index, item in
                        localizeChangelogItem(item, version: version, category: "new_features", index: index + 1)
                    }
                )
            }
            
            // Improved
            if !uiImprovements.isEmpty || !technicalImprovements.isEmpty {
                ChangelogSection(
                    title: "changelog.section.improved".localized,
                    items: uiImprovements.enumerated().map { index, item in
                        localizeChangelogItem(item, version: version, category: "ui_improvements", index: index + 1)
                    } + technicalImprovements.enumerated().map { index, item in
                        localizeChangelogItem(item, version: version, category: "technical", index: index + 1)
                    }
                )
            }

            // Fixed
            if !bugFixes.isEmpty {
                ChangelogSection(
                    title: "changelog.section.fixed".localized,
                    items: bugFixes.enumerated().map { index, item in
                        localizeChangelogItem(item, version: version, category: "bug_fixes", index: index + 1)
                    }
                )
            }
            
            // Removed
            if !removed.isEmpty {
                ChangelogSection(
                    title: "changelog.section.removed".localized,
                    items: removed.enumerated().map { index, item in
                        localizeChangelogItem(item, version: version, category: "removed", index: index + 1)
                    }
                )
            }

            if let closing {
                Text(closing)
                    .font(.subheadline)
            }
        }
        .padding(.vertical, 4)
    }
}

// Changelog Section Component
struct ChangelogSection: View {
    let title: String
    let items: [String]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
                .padding(.top, 8)

            ForEach(items, id: \.self) { item in
                HStack(alignment: .top, spacing: 8) {
                    Text("•")
                        .foregroundColor(.secondary)
                        .font(.caption)
                    Text(item)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.leading, 4)
            }
        }
    }
}
