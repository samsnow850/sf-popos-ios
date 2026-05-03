//
//  SignInBrandImage.swift
//  SF POPOS
//

import UIKit

/// Loads branded OAuth button artwork from `SF POPOS/assets` (and asset catalog fallbacks).
enum SignInBrandImage {
    /// Black “Sign in with Apple” (and legacy names) for light surfaces or dark photo backdrops.
    private static let appleDarkStyleBaseNames: [String] = [
        "appleid_button",
        "continue_with_apple",
        "sign_in_with_apple",
        "continue_with_apple_light"
    ]

    /// White / light-outline style for dark UI (e.g. dark mode sheet).
    private static let appleLightStyleBaseNames: [String] = [
        "appleid_button_white",
        "appleid_button"
    ]

    /// White capsule-style Google button for dark backdrops (onboarding photo, dark surfaces).
    private static let googleLightStyleNames: [String] = [
        "light_login_with_google",
        "ios_light_rd_SU",
        "continue_with_google_light"
    ]

    /// Dark-style Google button for light surfaces (settings sheet in light mode).
    private static let googleDarkStyleNames: [String] = [
        "dark_login_with_google",
        "continue_with_google_dark"
    ]

    // MARK: - Public

    /// Onboarding hero and other **dark** backdrops (always the light/white Google artwork).
    static func loadGoogleButtonOnDarkBackdrop() -> UIImage? {
        firstImage(named: googleLightStyleNames)
    }

    /// Apple button on **dark** photo backdrops (black Apple button).
    static func loadAppleButtonOnDarkBackdrop() -> UIImage? {
        firstImage(named: appleDarkStyleBaseNames)
    }

    /// Google button for a surface that follows the system **sheet** / app chrome (`true` = SwiftUI dark mode).
    static func loadGoogleButtonForSheet(colorSchemeIsDark: Bool) -> UIImage? {
        let primary = colorSchemeIsDark ? googleLightStyleNames : googleDarkStyleNames
        if let img = firstImage(named: primary) { return img }
        let fallback = colorSchemeIsDark ? googleDarkStyleNames : googleLightStyleNames
        return firstImage(named: fallback)
    }

    /// Apple button for sheet chrome (`true` = dark mode → prefer white-outline asset).
    static func loadAppleButtonForSheet(colorSchemeIsDark: Bool) -> UIImage? {
        let primary = colorSchemeIsDark ? appleLightStyleBaseNames : appleDarkStyleBaseNames
        if let img = firstImage(named: primary) { return img }
        let fallback = colorSchemeIsDark ? appleDarkStyleBaseNames : appleLightStyleBaseNames
        return firstImage(named: fallback)
    }

    // MARK: - Loading

    private static func firstImage(named bases: [String]) -> UIImage? {
        for base in bases {
            if let img = loadPNG(named: base) { return img }
        }
        return nil
    }

    /// Tries base name then @2x / @3x / @4x so `appleid_button` resolves to `appleid_button@4x.png`.
    private static func retinaNameVariants(_ base: String) -> [String] {
        if base.contains("@2x") || base.contains("@3x") || base.contains("@4x") {
            return [base]
        }
        return [base, "\(base)@2x", "\(base)@3x", "\(base)@4x"]
    }

    /// Tries `SF POPOS Images` first (folder reference / bundle copy), then `assets`, then bundle root, then asset catalog.
    static func loadPNG(named name: String) -> UIImage? {
        let directories: [String?] = ["SF POPOS Images", "assets", nil]
        for directory in directories {
            for variant in retinaNameVariants(name) {
                if let directory {
                    if let path = Bundle.main.path(forResource: variant, ofType: "png", inDirectory: directory),
                       let img = UIImage(contentsOfFile: path) {
                        return img
                    }
                    if let url = Bundle.main.url(forResource: variant, withExtension: "png", subdirectory: directory),
                       let data = try? Data(contentsOf: url),
                       let img = UIImage(data: data) {
                        return img
                    }
                } else {
                    if let path = Bundle.main.path(forResource: variant, ofType: "png"),
                       let img = UIImage(contentsOfFile: path) {
                        return img
                    }
                    if let url = Bundle.main.url(forResource: variant, withExtension: "png"),
                       let data = try? Data(contentsOf: url),
                       let img = UIImage(data: data) {
                        return img
                    }
                }
            }
        }
        return UIImage(named: name)
    }

    /// Light capsule “Continue with Google” from `SF POPOS Images/continue_with_google_light.png` (or `assets/` / catalog).
    static func loadContinueWithGoogleLight() -> UIImage? {
        loadPNG(named: "continue_with_google_light")
    }

    /// Auth sheet: `assets/light_login_with_google.png` in light mode, `assets/dark_login_with_google.png` in dark mode.
    static func loadGoogleCapsuleForAuthSheet(colorSchemeIsDark: Bool) -> UIImage? {
        let name = colorSchemeIsDark ? "dark_login_with_google" : "light_login_with_google"
        if let img = loadPNG(named: name) { return img }
        return loadGoogleButtonForSheet(colorSchemeIsDark: colorSchemeIsDark)
    }
}
