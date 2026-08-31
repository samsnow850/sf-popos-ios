//
//  ReviewDetailsSheet.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI

// Review Details Sheet
struct ReviewDetailsSheet: View {
    let rating: Double
    let reviewCount: Int
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                // Large rating display
                VStack(spacing: 12) {
                    HStack(spacing: 8) {
                        Text(String(format: "%.1f", rating))
                            .font(.system(size: 48, weight: .bold))
                            .foregroundColor(.primary)
                        
                        Image(systemName: "star.fill")
                            .font(.system(size: 32))
                            .foregroundColor(.yellow)
                    }
                    
                    // Star rating
                    HStack(spacing: 4) {
                        ForEach(0..<5) { index in
                            let starValue = Double(index) + 1.0
                            if starValue <= rating {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 24))
                                    .foregroundColor(.yellow)
                            } else if starValue - 0.5 <= rating {
                                Image(systemName: "star.lefthalf.fill")
                                    .font(.system(size: 24))
                                    .foregroundColor(.yellow)
                            } else {
                                Image(systemName: "star")
                                    .font(.system(size: 24))
                                    .foregroundColor(.yellow.opacity(0.3))
                            }
                        }
                    }
                }
                .padding(.top, 4)
                
                // Review count
                Text("detail.reviews_count".localized(with: reviewCount))
                    .font(.title2)
                    .foregroundColor(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
            .navigationTitle("detail.rating_reviews".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("button.done".localized) {
                        dismiss()
                    }
                }
            }
        }
        .presentationFittedSizingIfAvailable()
        .presentationDragIndicator(.visible)
    }
}
