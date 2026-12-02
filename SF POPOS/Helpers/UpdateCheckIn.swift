//
//  UpdateCheckIn.swift
//  SF POPOS
//
//  Post-update check-in models and presentation tracking.
//

import Foundation
import SwiftUI

enum UpdateCheckInSentiment: String, CaseIterable, Identifiable, Hashable {
    case negative
    case neutral
    case positive

    var id: String { rawValue }

    var title: String {
        switch self {
        case .negative: "Not good"
        case .neutral: "It’s okay"
        case .positive: "Great"
        }
    }

    var emoji: String {
        switch self {
        case .negative: "☹️"
        case .neutral: "😐"
        case .positive: "😊"
        }
    }

    var adminLabel: String {
        switch self {
        case .negative: "Negative"
        case .neutral: "Neutral"
        case .positive: "Positive"
        }
    }

    var color: Color {
        switch self {
        case .negative: .red
        case .neutral: .orange
        case .positive: .green
        }
    }
}

struct UpdateCheckInRecord: Identifiable, Hashable {
    let id: String
    let sentiment: UpdateCheckInSentiment
    let appVersion: String
    let buildNumber: String
    let platform: String
    let source: String
    let uid: String
    let email: String?
    let displayName: String?
    let profilePhotoURL: String?
    let createdAt: Date?

    var isAnonymous: Bool {
        uid == "anonymous" || uid.hasPrefix("anon_")
    }

    var userLabel: String {
        if let displayName, !displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return displayName
        }
        if let email, !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return email
        }
        if isAnonymous {
            return "Anonymous User"
        }
        return uid
    }
}

enum UpdateCheckInPresentation {
    static let handledVersionKey = "lastUpdateCheckInVersionHandled"

    static var currentAppVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0"
    }

    static var currentBuildNumber: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "1"
    }

    static var shouldShow: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ui-testing") {
            return false
        }
        #endif

        let handled = UserDefaults.standard.string(forKey: handledVersionKey)
        if handled == currentAppVersion {
            return false
        }

        // On a fresh install, the user has no previous release experience to review.
        let whatsNewHandled = UserDefaults.standard.string(forKey: WhatsNewPresentation.lastVersionShownKey)
        if whatsNewHandled == nil && handled == nil {
            markHandled()
            return false
        }

        return true
    }

    static func markHandled() {
        UserDefaults.standard.set(currentAppVersion, forKey: handledVersionKey)
    }

    static func resetForTesting() {
        UserDefaults.standard.removeObject(forKey: handledVersionKey)
    }
}
