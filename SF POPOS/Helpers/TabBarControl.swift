//
//  TabBarControl.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import UIKit

// Helper functions for tab bar control (shared across views)
func findTabBarController(in viewController: UIViewController?) -> UITabBarController? {
    if let tabBarController = viewController as? UITabBarController {
        return tabBarController
    }
    
    for child in viewController?.children ?? [] {
        if let tabBarController = findTabBarController(in: child) {
            return tabBarController
        }
    }
    
    if let presented = viewController?.presentedViewController {
        return findTabBarController(in: presented)
    }
    
    return nil
}

func hideTabBar() {
    guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
          let window = windowScene.windows.first else { return }
    
    func attemptHideTabBar(attempt: Int = 0) {
        if let tabBarController = findTabBarController(in: window.rootViewController) {
            DispatchQueue.main.async {
                if #available(iOS 26.0, *) {
                    tabBarController.setTabBarHidden(true, animated: false)
                }
                tabBarController.tabBar.isHidden = true
                tabBarController.tabBar.isUserInteractionEnabled = false
            }
        } else if attempt < 3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                attemptHideTabBar(attempt: attempt + 1)
            }
        }
    }
    
    attemptHideTabBar()
}

func showTabBar() {
    guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
          let window = windowScene.windows.first else { return }
    
    func attemptShowTabBar(attempt: Int = 0) {
        if let tabBarController = findTabBarController(in: window.rootViewController) {
            DispatchQueue.main.async {
                if #available(iOS 26.0, *) {
                    tabBarController.setTabBarHidden(false, animated: false)
                }
                tabBarController.tabBar.isHidden = false
                tabBarController.tabBar.isUserInteractionEnabled = true
            }
        } else if attempt < 3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                attemptShowTabBar(attempt: attempt + 1)
            }
        }
    }
    
    attemptShowTabBar()
}

/// Keeps the tab bar visible but inert — used while the Surprise Me roll owns the screen.
func setTabBarInteractionEnabled(_ isEnabled: Bool) {
    guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
          let window = windowScene.windows.first else { return }

    if let tabBarController = findTabBarController(in: window.rootViewController) {
        DispatchQueue.main.async {
            tabBarController.tabBar.isUserInteractionEnabled = isEnabled
        }
    }
}
