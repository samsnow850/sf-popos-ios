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
}

public extension String {
    var localized: String {
        let bundle = LanguageManager.shared.bundle
        return NSLocalizedString(self, bundle: bundle, comment: "")
    }

    func localized(with arguments: CVarArg...) -> String {
        String(format: self.localized, arguments: arguments)
    }
}

public func LocalizedString(_ key: String, comment: String = "") -> String {
    let bundle = LanguageManager.shared.bundle
    return NSLocalizedString(key, bundle: bundle, comment: comment)
}
