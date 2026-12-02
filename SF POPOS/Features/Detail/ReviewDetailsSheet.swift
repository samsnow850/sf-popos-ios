import SwiftUI

struct PlaceReviewStars: View {
    let rating: Double
    let size: CGFloat

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { index in
                let fill = rating - Double(index)
                Image(systemName: fill >= 0.85 ? "star.fill" : (fill >= 0.3 ? "star.leadinghalf.filled" : "star"))
                    .font(.system(size: size))
                    .foregroundStyle(Color(red: 0.98, green: 0.71, blue: 0.10))
            }
        }
        .accessibilityLabel(Text("\(rating.formatted(.number.precision(.fractionLength(1)))) / 5"))
    }
}

struct ReviewDetailsSheet: View {
    let rating: Double
    let reviewCount: Int
    var placeName: String? = nil
    var reviews: [PlaceReview] = []
    var googleMapsUri: String? = nil
    @Environment(\.dismiss) private var dismiss

    private var hasRating: Bool { rating > 0 && reviewCount > 0 }
    private var countText: String {
        reviewCount > 0 ? "detail.v35.reviews_count".localized(with: reviewCount) : "detail.v35.no_reviews".localized
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if let placeName {
                        Text(placeName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }

                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 20) {
                            score
                            breakdown
                        }
                        VStack(alignment: .leading, spacing: 16) {
                            score
                            breakdown
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .modifier(ReviewSheetCard())

                    ForEach(reviews) { review in
                        ReviewSnippetCard(review: review)
                    }

                    if let googleMapsUri, let url = URL(string: googleMapsUri) {
                        Link(destination: url) {
                            Label("View on Google Maps", systemImage: "arrow.up.right")
                                .font(.subheadline.weight(.semibold))
                        }
                    }

                    if hasRating || !reviews.isEmpty {
                        Text("Ratings and reviews provided by Google.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(16)
                .padding(.bottom, 12)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("detail.rating_reviews".localized)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("button.done".localized, systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                        .accessibilityIdentifier("place-reviews-close")
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var score: some View {
        VStack(spacing: 4) {
            Text(hasRating ? rating.formatted(.number.precision(.fractionLength(1))) : "–")
                .font(.largeTitle.weight(.heavy))
                .accessibilityHidden(hasRating)
            if hasRating {
                PlaceReviewStars(rating: rating, size: 15)
            }
            Text(countText)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    @ViewBuilder
    private var breakdown: some View {
        if !reviews.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                ForEach((1...5).reversed(), id: \.self) { stars in
                    let count = reviews.filter { $0.rating.rounded() == Double(stars) }.count
                    HStack(spacing: 8) {
                        Text(stars.formatted())
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.secondary)
                        ProgressView(value: Double(count), total: Double(reviews.count))
                            .tint(.yellow)
                            .accessibilityLabel(Text("\(stars) ★"))
                            .accessibilityValue(Text(count.formatted()))
                    }
                }
                Text("Rating breakdown for the reviews shown")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(minWidth: 105)
        }
    }
}

struct ReviewSnippetCard: View {
    let review: PlaceReview

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    author
                    Spacer(minLength: 8)
                    PlaceReviewStars(rating: review.rating, size: 13)
                }
                VStack(alignment: .leading, spacing: 8) {
                    author
                    PlaceReviewStars(rating: review.rating, size: 13)
                }
            }
            if !review.text.isEmpty {
                Text(review.text)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(ReviewSheetCard())
    }

    private var author: some View {
        HStack(spacing: 10) {
            Text(review.authorName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1).uppercased())
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.blue)
                .frame(width: 36, height: 36)
                .background(.blue.opacity(0.12), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(review.authorName).font(.subheadline.weight(.semibold))
                Text(review.relativeTime).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct ReviewSheetCard: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18)
        content
            .padding(16)
            .background(.primary.opacity(0.055), in: shape)
            .overlay { shape.strokeBorder(.primary.opacity(0.09), lineWidth: 1) }
    }
}
