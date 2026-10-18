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

/// Nested admin/detail screens can each request a hide; only show again when the count returns to 0.
private enum TabBarVisibility {
    static var hideRequestCount = 0
}

func hideTabBar() {
    TabBarVisibility.hideRequestCount += 1
    applyTabBarHidden(true)
}

func showTabBar() {
    TabBarVisibility.hideRequestCount = max(0, TabBarVisibility.hideRequestCount - 1)
    if TabBarVisibility.hideRequestCount == 0 {
        applyTabBarHidden(false)
    }
}

private func applyTabBarHidden(_ hidden: Bool) {
    guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
          let window = windowScene.windows.first(where: { $0.isKeyWindow }) ?? windowScene.windows.first else { return }

    func findAndApply(retriesRemaining: Int = 3) {
        if let tabBarController = findTabBarController(in: window.rootViewController) {
            DispatchQueue.main.async {
                if #available(iOS 26.0, *) {
                    tabBarController.setTabBarHidden(hidden, animated: false)
                }
                tabBarController.tabBar.isHidden = hidden
                tabBarController.tabBar.isUserInteractionEnabled = !hidden
            }
        } else if retriesRemaining > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                findAndApply(retriesRemaining: retriesRemaining - 1)
            }
        }
    }

    findAndApply()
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

/// Hides the tab bar while this view is on screen. Safe for nested NavigationLinks
/// (list → detail) via a hide-request count in `hideTabBar` / `showTabBar`.
struct HideTabBarWhenVisibleModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .toolbar(.hidden, for: .tabBar)
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    hideTabBar()
                }
            }
            .onDisappear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    showTabBar()
                }
            }
    }
}

extension View {
    func hideTabBarWhenVisible() -> some View {
        modifier(HideTabBarWhenVisibleModifier())
    }
}
