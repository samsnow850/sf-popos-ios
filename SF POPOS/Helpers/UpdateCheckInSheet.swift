//
//  UpdateCheckInSheet.swift
//  SF POPOS
//
//  Bottom sheet prompt asking the user how the latest update feels.
//

import SwiftUI
import UIKit

struct UpdateCheckInSheet: View {
    @Environment(\.dismiss) private var dismiss

    var onSubmitted: ((String) -> Void)? = nil

    @State private var selectedSentiment: UpdateCheckInSentiment?
    @State private var isSubmitting = false
    @State private var didSubmit = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 24) {
            Capsule()
                .fill(.tertiary)
                .frame(width: 36, height: 5)
                .padding(.top, 10)

            VStack(spacing: 8) {
                Text("How are we doing?")
                    .font(.title2.bold())
                Text("Tell us how this update feels so we can keep making SF POPOS better.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 14) {
                ForEach(UpdateCheckInSentiment.allCases) { sentiment in
                    sentimentButton(sentiment)
                }
            }
            .frame(maxWidth: .infinity)

            Group {
                if didSubmit {
                    Label("Successfully submitted", systemImage: "checkmark.circle.fill")
                        .font(.headline)
                        .foregroundStyle(.green)
                        .transition(.scale.combined(with: .opacity))
                } else if isSubmitting {
                    ProgressView("Submitting…")
                } else {
                    Text("Choose the face that best matches your experience.")
                        .font(.footnote)
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(minHeight: 28)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .presentationDetents([.height(340)])
        .presentationDragIndicator(.hidden)
        .presentationBackground(.background)
        .interactiveDismissDisabled(isSubmitting || didSubmit)
        .alert("Couldn’t submit", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func sentimentButton(_ sentiment: UpdateCheckInSentiment) -> some View {
        Button {
            Task { await submit(sentiment) }
        } label: {
            VStack(spacing: 8) {
                Text(sentiment.emoji)
                    .font(.system(size: 44))
                Text(sentiment.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 104)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
                    .overlay {
                        if selectedSentiment == sentiment {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(Color.accentColor, lineWidth: 2)
                        }
                    }
            )
        }
        .buttonStyle(.plain)
        .disabled(isSubmitting || didSubmit)
        .accessibilityLabel(sentiment.title)
    }

    @MainActor
    private func submit(_ sentiment: UpdateCheckInSentiment) async {
        selectedSentiment = sentiment
        isSubmitting = true
        errorMessage = nil
        do {
            let id = try await UpdateCheckInService.shared.submit(sentiment: sentiment)
            isSubmitting = false
            withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                didSubmit = true
            }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            try? await Task.sleep(for: .milliseconds(900))
            onSubmitted?(id)
            dismiss()
        } catch {
            isSubmitting = false
            selectedSentiment = nil
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    UpdateCheckInSheet()
}
