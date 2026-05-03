//
//  SF_POPOS_WatchApp.swift
//  SF POPOS Watch Watch App
//
//  Created by Samuel Snow on 11/21/25.
//

import SwiftUI

@main
struct SF_POPOS_Watch_Watch_AppApp: App {
    init() {
        WatchConnectivityManager.shared.activate()
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
