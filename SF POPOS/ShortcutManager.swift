//
//  ShortcutManager.swift
//  SF POPOS
//
//  Created for handling iOS app shortcuts
//

import Foundation
import UIKit

enum ShortcutAction: String {
    case map = "com.sfpopos.map"
    case favorites = "com.sfpopos.favorites"
    case feedback = "com.sfpopos.feedback"
}

extension Notification.Name {
    static let shortcutMap = Notification.Name("shortcutMap")
    static let shortcutFavorites = Notification.Name("shortcutFavorites")
    static let shortcutFeedback = Notification.Name("shortcutFeedback")
}

class ShortcutManager: ObservableObject {
    static let shared = ShortcutManager()
    
    private init() {}
    
    func handleShortcut(_ shortcutItem: UIApplicationShortcutItem) -> Bool {
        guard let actionType = shortcutItem.type as String?,
              let action = ShortcutAction(rawValue: actionType) else {
            return false
        }
        
        // Post notification for all actions immediately
        // The delay is handled in SceneDelegate for launch scenarios
        switch action {
        case .map:
            NotificationCenter.default.post(name: .shortcutMap, object: nil)
        case .favorites:
            NotificationCenter.default.post(name: .shortcutFavorites, object: nil)
        case .feedback:
            NotificationCenter.default.post(name: .shortcutFeedback, object: nil)
        }
        
        return true
    }
}

