//
//  SignInBrandImage.swift
//  SF POPOS
//

import UIKit

/// Loads branded OAuth button artwork from `SF POPOS/assets` (and asset catalog fallbacks).
enum SignInBrandImage {
    // MARK: - Apple (generic fallbacks)

    /// Dark-style Apple artwork (for **light** system appearance on grouped sheet chrome).
    private static let appleDarkStyleBaseNames: [String] = [
        "appleid_button",
        "continue_with_apple",
        "sign_in_with_apple",
        "continue_with_apple_light"
    ]

    /// White / outline Apple artwork (for **dark** system appearance).
    private static let appleLightStyleBaseNames: [String] = [
        "appleid_button_white",
        "appleid_button"
    ]

    // MARK: - Apple — auth sheet (wording-specific)

    /// Sign **in** on a light sheet: dark “Sign in with Apple” artwork.
    private static let appleSignInOnLightChrome: [String] = [
        "sign_in_with_apple",
        "appleid_sign_in",
        "appleid_button",
        "continue_with_apple",
        "sign_in_with_apple_dark"
    ]

    /// Sign **in** on a dark sheet: white / light-outline artwork.
    private static let appleSignInOnDarkChrome: [String] = [
        "sign_in_with_apple_white",
        "appleid_sign_in_white",
        "appleid_button_white",
        "appleid_button"
    ]

    /// Sign **up** on a light sheet.
    private static let appleSignUpOnLightChrome: [String] = [
        "sign_up_with_apple",
        "signup_with_apple",
        "appleid_sign_up",
        "sign_in_with_apple",
        "appleid_button",
        "continue_with_apple"
    ]

    /// Sign **up** on a dark sheet.
    private static let appleSignUpOnDarkChrome: [String] = [
        "sign_up_with_apple_white",
        "signup_with_apple_white",
        "appleid_sign_up_white",
        "sign_in_with_apple_white",
        "appleid_button_white",
        "appleid_button"
    ]

    // MARK: - Google (generic)

    private static let googleLightStyleNames: [String] = [
        "light_login_with_google",
        "ios_light_rd_SU",
        "continue_with_google_light"
    ]

    private static let googleDarkStyleNames: [String] = [
        "dark_login_with_google",
        "continue_with_google_dark"
    ]

    // MARK: - Google — auth sheet (Continue vs Sign up)

    /// “Continue with Google” on a **light** sheet (dark capsule).
    private static let googleContinueOnLightChrome: [String] = [
        "continue_with_google_dark",
        "dark_continue_with_google",
        "dark_login_with_google"
    ]

    /// “Continue with Google” on a **dark** sheet (light capsule).
    private static let googleContinueOnDarkChrome: [String] = [
        "continue_with_google_light",
        "light_continue_with_google",
        "light_login_with_google",
        "ios_light_rd_SU",
        "continue_with_google_light"
    ]

    /// “Sign up with Google” on a **light** sheet.
    private static let googleSignUpOnLightChrome: [String] = [
        "dark_sign_up_with_google",
        "sign_up_with_google_dark",
        "signup_with_google_dark",
        "dark_login_with_google"
    ]

    /// “Sign up with Google” on a **dark** sheet.
    private static let googleSignUpOnDarkChrome: [String] = [
        "light_sign_up_with_google",
        "sign_up_with_google_light",
        "signup_with_google_light",
        "light_login_with_google",
        "ios_light_rd_SU"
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

    /// Email auth sheet — **light** appearance uses dark-style artwork; **dark** appearance uses light/white artwork.
    static func loadAuthSheetApple(isSignUp: Bool, colorSchemeIsDark: Bool) -> UIImage? {
        let onLightChrome = isSignUp ? appleSignUpOnLightChrome : appleSignInOnLightChrome
        let onDarkChrome = isSignUp ? appleSignUpOnDarkChrome : appleSignInOnDarkChrome
        let primary = colorSchemeIsDark ? onDarkChrome : onLightChrome
        if let img = firstImage(named: primary) { return img }
        if let img = firstImage(named: colorSchemeIsDark ? onLightChrome : onDarkChrome) { return img }
        return loadAppleButtonForSheet(colorSchemeIsDark: colorSchemeIsDark)
    }

    /// Email auth sheet — login uses “Continue with Google”; sign-up uses dedicated sign-up artwork when present.
    static func loadAuthSheetGoogle(isSignUp: Bool, colorSchemeIsDark: Bool) -> UIImage? {
        let onLightChrome = isSignUp ? googleSignUpOnLightChrome : googleContinueOnLightChrome
        let onDarkChrome = isSignUp ? googleSignUpOnDarkChrome : googleContinueOnDarkChrome
        let primary = colorSchemeIsDark ? onDarkChrome : onLightChrome
        if let img = firstImage(named: primary) { return img }
        if let img = firstImage(named: colorSchemeIsDark ? onLightChrome : onDarkChrome) { return img }
        return loadGoogleCapsuleForAuthSheet(colorSchemeIsDark: colorSchemeIsDark)
    }

    /// Legacy helper — prefers generic Apple artwork for the auth sheet contrast rule.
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

    /// Fallback Google capsule when wording-specific files are missing.
    static func loadGoogleCapsuleForAuthSheet(colorSchemeIsDark: Bool) -> UIImage? {
        let name = colorSchemeIsDark ? "light_login_with_google" : "dark_login_with_google"
        if let img = loadPNG(named: name) { return img }
        return loadGoogleButtonForSheet(colorSchemeIsDark: colorSchemeIsDark)
    }
}
