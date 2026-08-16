//
//  LocalizationHelper.swift
//  POPOSShared
//

import Foundation
import SwiftUI

public final class LanguageManager: ObservableObject {
    public static let shared = LanguageManager()

    @Published public var currentLanguage: String = "system" {
        didSet {
            UserDefaults.standard.set(currentLanguage, forKey: "appLanguage")
            NotificationCenter.default.post(name: NSNotification.Name("AppLanguageChanged"), object: nil)
        }
    }

    private init() {
        currentLanguage = UserDefaults.standard.string(forKey: "appLanguage") ?? "system"
    }

    public var effectiveLanguage: String {
        if currentLanguage == "system" {
            if let preferredLanguage = Locale.preferredLanguages.first {
                if Bundle.main.path(forResource: preferredLanguage, ofType: "lproj") != nil {
                    return preferredLanguage
                }
                let components = preferredLanguage.split(separator: "-").map(String.init)
                if components.count >= 2 {
                    let langScript = "\(components[0])-\(components[1])"
                    if Bundle.main.path(forResource: langScript, ofType: "lproj") != nil {
                        return langScript
                    }
                }
                if let primary = components.first?.lowercased(),
                   Bundle.main.path(forResource: primary, ofType: "lproj") != nil {
                    return primary
                }
            }
            return "en"
        }
        return currentLanguage
    }

    public var bundle: Bundle {
        guard let path = Bundle.main.path(forResource: effectiveLanguage, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return Bundle.main
        }
        return bundle
    }

    /// English strings, used when a key has not been translated yet.
    var fallbackBundle: Bundle? {
        guard effectiveLanguage != "en",
              let path = Bundle.main.path(forResource: "en", ofType: "lproj") else {
            return nil
        }
        return Bundle(path: path)
    }
}

/// Looks a key up in the active language and falls back to English before giving up.
/// Without the fallback, a key that exists only in `en.lproj` renders as the raw key in
/// every other language.
private func localizedValue(forKey key: String) -> String {
    let bundle = LanguageManager.shared.bundle
    let value = NSLocalizedString(key, bundle: bundle, comment: "")
    guard value == key, let fallbackBundle = LanguageManager.shared.fallbackBundle else {
        return value
    }
    return NSLocalizedString(key, bundle: fallbackBundle, comment: "")
}

public extension String {
    var localized: String {
        localizedValue(forKey: self)
    }

    func localized(with arguments: CVarArg...) -> String {
        String(format: self.localized, arguments: arguments)
    }
}

public func LocalizedString(_ key: String, comment: String = "") -> String {
    localizedValue(forKey: key)
}
