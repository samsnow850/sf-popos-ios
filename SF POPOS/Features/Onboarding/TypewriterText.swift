//
//  TypewriterText.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import UIKit

// Typewriter Text View
struct TypewriterText: View {
    let fullText: String
    @Binding var displayedText: String
    @Binding var isTyping: Bool
    let onComplete: () -> Void
    
    @State private var currentIndex = 0
    @State private var timer: Timer?
    
    var body: some View {
        Text(displayedText)
            .font(.system(size: 28, weight: .semibold))
            .lineSpacing(8)
            .multilineTextAlignment(.center)
            .onAppear {
                startTyping()
            }
            .onDisappear {
                timer?.invalidate()
            }
    }
    
    private func startTyping() {
        // Cancel any existing timers
        timer?.invalidate()
        
        displayedText = ""
        currentIndex = 0
        isTyping = true
        
        // Small delay to ensure state is reset
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.timer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { _ in
                if self.currentIndex < self.fullText.count {
                    let index = self.fullText.index(self.fullText.startIndex, offsetBy: self.currentIndex)
                    self.displayedText = String(self.fullText[..<self.fullText.index(after: index)])
                    self.currentIndex += 1
                    
                    // Haptic feedback on every 3rd character to avoid being too intense
                    if self.currentIndex % 3 == 0 {
                        let generator = UIImpactFeedbackGenerator(style: .light)
                        generator.prepare()
                        generator.impactOccurred()
                    }
                } else {
                    // Stop everything immediately when typing finishes
                    self.timer?.invalidate()
                    self.isTyping = false
                    self.onComplete()
                }
            }
        }
    }
}
