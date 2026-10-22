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
    var reviews: [PlaceReview] = []
    var googleMapsUri: String? = nil
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 12) {
                        HStack(spacing: 8) {
                            Text(String(format: "%.1f", rating))
                                .font(.system(size: 48, weight: .bold))
                                .foregroundColor(.primary)

                            Image(systemName: "star.fill")
                                .font(.system(size: 32))
                                .foregroundColor(.yellow)
                        }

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

                    Text(reviewCount == 1 ? "1 review on Google" : "\(reviewCount) reviews on Google")
                        .font(.title2)
                        .foregroundColor(.secondary)

                    if !reviews.isEmpty {
                        Divider()
                            .padding(.vertical, 4)

                        ForEach(reviews) { review in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(review.authorName)
                                        .font(.headline)
                                        .lineLimit(1)
                                    Spacer(minLength: 8)
                                    Text(review.relativeTime)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Text(String(format: "%.0f", review.rating) + " ★")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.yellow)

                                if !review.text.isEmpty {
                                    Text(review.text)
                                        .font(.body)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            Divider()
                                .padding(.vertical, 8)
                        }
                    }

                    if let googleMapsUri, let url = URL(string: googleMapsUri) {
                        Link(destination: url) {
                            Text("View on Google Maps")
                                .font(.body.weight(.semibold))
                        }
                        .padding(.top, 4)
                    }

                    Text("Ratings and reviews provided by Google.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                }
                .padding()
                .frame(maxWidth: .infinity)
            }
            .modifier(SoftHeaderScrollEdgeModifier())
            .navigationTitle("detail.rating_reviews".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)
                    }
                    .tint(.primary)
                    .accessibilityLabel(Text("button.done".localized))
                }
            }
        }
        .presentationFittedSizingIfAvailable()
        .presentationDragIndicator(.visible)
    }
}
