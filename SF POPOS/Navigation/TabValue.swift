//
//  TabValue.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI

// Tab Identifiers
enum TabValue: Int, AnimatedTabSelectionProtocol {
    case home = 0
    case map = 1
    case favorites = 2
    case settings = 3
    case search = 4
    case debug = 5
    
    var symbolImage: String {
        switch self {
        case .home: return "house.fill"
        case .map: return "map.fill"
        case .favorites: return "heart.fill"
        case .settings: return "gearshape.fill"
        case .search: return "magnifyingglass"
        case .debug: return "wrench.and.screwdriver.fill"
        }
    }
    
    var title: String {
        switch self {
        case .home: return "tab.home".localized
        case .map: return "tab.map".localized
        case .favorites: return "tab.favorites".localized
        case .settings: return "tab.settings".localized
        case .search: return "tab.search".localized
        case .debug: return "Debug"
        }
    }
}
