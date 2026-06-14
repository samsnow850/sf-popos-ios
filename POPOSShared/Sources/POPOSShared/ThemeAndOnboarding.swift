import Foundation
import SwiftUI
import Combine

public final class ThemeManager: ObservableObject {
    public static let shared = ThemeManager()

    @Published public var selectedTheme: String = "System" {
        didSet {
            UserDefaults.standard.set(selectedTheme, forKey: "selectedTheme")
            updateColorScheme()
        }
    }
    
    @Published public var colorScheme: ColorScheme? = nil

    private init() {
        // Load saved theme preference
        selectedTheme = UserDefaults.standard.string(forKey: "selectedTheme") ?? "System"
        updateColorScheme()
    }
    
    public func updateColorScheme() {
        switch selectedTheme {
        case "Light":
            colorScheme = .light
        case "Dark":
            colorScheme = .dark
        default:
            colorScheme = nil // System default
        }
    }
}

// Onboarding Manager
public final class OnboardingManager: ObservableObject {
    public static let shared = OnboardingManager()

    @Published public var hasCompletedOnboarding: Bool {
        didSet {
            UserDefaults.standard.set(hasCompletedOnboarding, forKey: "hasCompletedOnboarding")
        }
    }
    
    private init() {
        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
    }
    
    public func completeOnboarding() {
        hasCompletedOnboarding = true
    }
    
    public func resetOnboarding() {
        hasCompletedOnboarding = false
    }
}
