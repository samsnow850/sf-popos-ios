//
//  LocalizationHelper.swift
//  SF POPOS
//
//  Created for localization support.
//

import Foundation
import SwiftUI

// Language Manager to handle app language preference
class LanguageManager: ObservableObject {
    static let shared = LanguageManager()
    
    @Published var currentLanguage: String = "system" {
        didSet {
            UserDefaults.standard.set(currentLanguage, forKey: "appLanguage")
            // Post notification to refresh UI
            NotificationCenter.default.post(name: NSNotification.Name("AppLanguageChanged"), object: nil)
        }
    }
    
    private init() {
        // Load saved language preference
        currentLanguage = UserDefaults.standard.string(forKey: "appLanguage") ?? "system"
    }
    
    /// Get the actual language code to use (either from preference or system)
    var effectiveLanguage: String {
        if currentLanguage == "system" {
            // Use system language - try full locale code first, then fall back to 2-character code
            if let preferredLanguage = Locale.preferredLanguages.first {
                // Try the full locale as-is (e.g., "zh-Hans" or "zh-Hans-CN")
                if Bundle.main.path(forResource: preferredLanguage, ofType: "lproj") != nil {
                    return preferredLanguage
                }
                let components = preferredLanguage.split(separator: "-").map(String.init)
                // Try language + second tag (e.g., "zh-Hans", "pt-BR")
                if components.count >= 2 {
                    let langScript = "\(components[0])-\(components[1])"
                    if Bundle.main.path(forResource: langScript, ofType: "lproj") != nil {
                        return langScript
                    }
                }
                // Primary language subtag (e.g., "fil" from "fil-PH", "ko" from "ko-KR")
                // — prefix(2) alone breaks Filipino ("fi") and other 3-letter ISO 639-2 codes.
                if let primary = components.first?.lowercased(),
                   Bundle.main.path(forResource: primary, ofType: "lproj") != nil {
                    return primary
                }
            }
            return "en"
        }
        return currentLanguage
    }
    
    /// Get the bundle for the current language
    var bundle: Bundle {
        guard let path = Bundle.main.path(forResource: effectiveLanguage, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            // Fallback to main bundle if language bundle not found
            return Bundle.main
        }
        return bundle
    }
}

extension String {
    /// Returns a localized string using the app's language preference
    var localized: String {
        let bundle = LanguageManager.shared.bundle
        return NSLocalizedString(self, bundle: bundle, comment: "")
    }
    
    /// Returns a localized string with arguments
    func localized(with arguments: CVarArg...) -> String {
        return String(format: self.localized, arguments: arguments)
    }
}

// Convenience function for localization
func LocalizedString(_ key: String, comment: String = "") -> String {
    let bundle = LanguageManager.shared.bundle
    return NSLocalizedString(key, bundle: bundle, comment: comment)
}
