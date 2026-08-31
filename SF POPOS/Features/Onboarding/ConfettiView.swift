//
//  ConfettiView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI

// Confetti View
struct ConfettiView: View {
    @State private var confettiPieces: [ConfettiPiece] = []
    let colors: [Color] = [
        Color(red: 1.0, green: 0.42, blue: 0.42), // #FF6B6B
        Color(red: 0.31, green: 0.80, blue: 0.77), // #4ECDC4
        Color(red: 0.27, green: 0.72, blue: 0.82), // #45B7D1
        Color(red: 0.59, green: 0.81, blue: 0.71), // #96CEB4
        Color(red: 1.0, green: 0.92, blue: 0.65)  // #FFEAA7
    ]
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(confettiPieces) { piece in
                    Rectangle()
                        .fill(piece.color)
                        .frame(width: 10, height: 10)
                        .position(x: piece.x, y: piece.y)
                        .rotationEffect(.degrees(piece.rotation))
                }
            }
            .onAppear {
                createConfetti(screenWidth: geometry.size.width, screenHeight: geometry.size.height)
            }
        }
    }
    
    private func createConfetti(screenWidth: Double, screenHeight: Double) {
        confettiPieces = (0..<20).map { index in
            let randomX = Double.random(in: 0...screenWidth)
            let randomColor = colors.randomElement() ?? .blue
            let randomRotation = Double.random(in: 0...360)
            let randomDuration = Double.random(in: 1.5...2.5)
            
            return ConfettiPiece(
                id: UUID(),
                x: randomX,
                y: -20,
                targetY: screenHeight + 100,
                color: randomColor,
                rotation: randomRotation,
                targetRotation: randomRotation + Double.random(in: 360...720),
                duration: randomDuration
            )
        }
        
        // Animate each piece individually
        for i in confettiPieces.indices {
            withAnimation(.linear(duration: confettiPieces[i].duration)) {
                confettiPieces[i].y = confettiPieces[i].targetY
                confettiPieces[i].rotation = confettiPieces[i].targetRotation
            }
        }
    }
}

struct ConfettiPiece: Identifiable {
    let id: UUID
    var x: Double
    var y: Double
    let targetY: Double
    let color: Color
    var rotation: Double
    let targetRotation: Double
    let duration: Double
}
