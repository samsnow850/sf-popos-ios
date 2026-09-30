//
//  ViewModifiers.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import UIKit

struct CenteredLargeTitleModifier: ViewModifier {
    let title: String

    func body(content: Content) -> some View {
        content
            .background(NavigationBarAccessor(title: title))
    }
}

struct NavigationBarAccessor: UIViewControllerRepresentable {
    let title: String

    func makeUIViewController(context: Context) -> UIViewController {
        let controller = UIViewController()
        return controller
    }
    
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        let title = title
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let window = windowScene.windows.first {
                findAndCenterLargeTitle(in: window, title: title)
            }
        }
    }
    
    private func findAndCenterLargeTitle(in view: UIView, title: String) {
        if let label = view as? UILabel,
           label.font.pointSize >= 30,
           label.text == title {
            label.textAlignment = .center
            return
        }
        for subview in view.subviews {
            findAndCenterLargeTitle(in: subview, title: title)
        }
    }
}

extension View {
    func centeredLargeTitle(_ title: String) -> some View {
        self.modifier(CenteredLargeTitleModifier(title: title))
    }
}

// Native iOS Button Style
struct NativeButtonStyle: ButtonStyle {
    var isActive: Bool
    var activeColor: Color
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .foregroundColor(activeColor)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isActive ? activeColor.opacity(0.12) : Color(.systemBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isActive ? activeColor.opacity(0.45) : Color(.systemGray4), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.8 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - Neutral alert tint

extension View {
    /// Attaches alerts and confirmation dialogs to a hidden host tinted `.primary`, so their
    /// buttons render in neutral black (white in dark mode) instead of the app accent color.
    /// Destructive buttons keep their red styling.
    func neutralAlerts<Presentations: View>(@ViewBuilder _ presentations: (Color) -> Presentations) -> some View {
        background {
            presentations(Color.clear)
                .tint(.primary)
        }
    }
}
