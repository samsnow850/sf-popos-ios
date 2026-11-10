//
//  AnimatedTabView.swift
//  SF POPOS
//
//  Created for animated tab bar with SF symbol effects
//

import SwiftUI
import UIKit

/// Applies tab bar minimize-on-scroll behavior (iOS 26+) so the tab bar minimizes when scrolling down.
private struct TabBarMinimizeBehaviorModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content
        }
    }
}

/// Selection Protocol
protocol AnimatedTabSelectionProtocol: CaseIterable, Hashable {
    var title: String { get }
    var symbolImage: String { get }
}

@available(iOS 18.0, *)
struct AnimatedTabView<Selection: AnimatedTabSelectionProtocol, Content: TabContent<Selection>>: View {
    @Binding var selection: Selection
    @TabContentBuilder<Selection> var content: () -> Content
    var effects: (Selection) -> [any DiscreteSymbolEffect & SymbolEffect]
    /// View Properties
    @State private var imageViews: [Selection: UIImageView] = [:]
    var body: some View {
        TabView(selection: $selection) {
            content()
        }
        .tabViewStyle(.tabBarOnly)
        .modifier(TabBarMinimizeBehaviorModifier())
        .background(ExtractImageViewsFromTabView {
            imageViews = $0
        })
        .compositingGroup()
        /// Now we can animate the image view when the tab changes!
        .onChange(of: selection) { oldValue, newValue in
            guard let imageView = imageViews[newValue] else { return }
            let symbolEffects = effects(newValue)
            
            for effect in symbolEffects {
                imageView.addSymbolEffect(effect, options: .nonRepeating)
            }
        }
    }
}

fileprivate struct ExtractImageViewsFromTabView<Value: AnimatedTabSelectionProtocol>: UIViewRepresentable {
    var result: ([Value: UIImageView]) -> ()
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        
        DispatchQueue.main.async {
            if let compostingGroup = view.superview?.superview {
                guard let tabHostingController = compostingGroup.subviews.last else { return }
                guard let tabController = tabHostingController.subviews.first?.next as? UITabBarController else { return }
                
                // iOS 26+: allow the system tab bar to minimize/expand while scrolling.
                // (Matches the behavior described by UITabBarController.MinimizeBehavior.)
                if #available(iOS 26.0, *) {
                    tabController.tabBarMinimizeBehavior = .onScrollDown
                }
                
                extractImageViews(tabController.tabBar)
            }
        }
        
        return view
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        // Re-extract image views when screen size or trait collections transition
        // (such as folding/unfolding between the 5.4" outer and 7.6" inner displays on iPhone Duo).
        DispatchQueue.main.async {
            guard let compostingGroup = uiView.superview?.superview,
                  let tabHostingController = compostingGroup.subviews.last,
                  let tabController = tabHostingController.subviews.first?.next as? UITabBarController else { return }
            extractImageViews(tabController.tabBar)
        }
    }
    
    private func extractImageViews(_ tabBar: UITabBar) {
        let imageViews = tabBar.subviews(type: UIImageView.self)
            /// Filtering out non Symbol Images!
            .filter({ $0.image?.isSymbolImage ?? false })
            /// Filtering out in-active tinted images for iOS 26 Only!
            .filter({ isiOS26 ? ($0.tintColor == tabBar.tintColor) : true })
        
        var dict: [Value: UIImageView] = [:]
        
        for tab in Value.allCases {
            if let imageView = imageViews.first(where: {
                /// Finding the associated image using the symbol name
                $0.description.contains(tab.symbolImage)
            }) {
                dict[tab] = imageView
            }
        }
        
        result(dict)
    }
    
    private var isiOS26: Bool {
        if #available(iOS 26, *) {
            return true
        }
        
        return false
    }
}

/// Extracting All subviews with the given type!
fileprivate extension UIView {
    func subviews<T: UIView>(type: T.Type) -> [T] {
        subviews.compactMap { $0 as? T } +
        subviews.flatMap { $0.subviews(type: type) }
    }
}
