//
//  POPOSSiriAIAvailability.swift
//  SF POPOS
//
//  Siri AI `@AppIntent(.tool)` requires the Xcode 27.3 / iOS 27.3 SDK.
//  Enable Active Compilation Condition `POPOS_SIRI_AI_TOOLS` when building
//  with that SDK so every place intent is promoted to a Siri AI tool.
//

import Foundation

enum POPOSSiriAIAvailability {
    /// True when this build was compiled with the Siri AI tool macros.
    static var toolsEnabled: Bool {
        #if POPOS_SIRI_AI_TOOLS
        true
        #else
        false
        #endif
    }
}
