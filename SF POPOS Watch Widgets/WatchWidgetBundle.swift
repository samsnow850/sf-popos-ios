//
//  WatchWidgetBundle.swift
//  SF POPOS Watch Widgets
//
//  Apple Watch complications and Smart Stack widgets.
//

import SwiftUI
import WidgetKit

@main
struct WatchWidgetBundle: WidgetBundle {
    var body: some Widget {
        WatchOpenNowWidget()
        WatchSavedWidget()
    }
}
