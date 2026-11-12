//
//  ContributionReviewChangesSheet.swift
//  SF POPOS
//

import SwiftUI

struct ContributionReviewDiff: Identifiable {
    let id = UUID()
    let field: String
    let oldValue: String
    let newValue: String
}

struct ContributionReviewChangesSheet: View {
    let title: String
    let message: String
    let confirmTitle: String
    let diffs: [ContributionReviewDiff]
    let isConfirming: Bool
    let onConfirm: () -> Void
    let onCancel: () -> Void

    private let accent = Color("AccentColor")

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    if diffs.isEmpty {
                        Text("contribute.review.no_changes".localized)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("contribute.review.edited_header".localized)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)

                        ForEach(diffs) { diff in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(diff.field)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)

                                HStack(alignment: .top, spacing: 8) {
                                    Text(diff.oldValue.isEmpty ? "—" : diff.oldValue)
                                        .font(.subheadline)
                                        .foregroundStyle(.red)
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                    Image(systemName: "arrow.right")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.secondary)
                                        .padding(.top, 2)

                                    Text(diff.newValue.isEmpty ? "—" : diff.newValue)
                                        .font(.subheadline)
                                        .foregroundStyle(.green)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            .padding(14)
                            .background(Color(.secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }

                    Button(action: onConfirm) {
                        ZStack {
                            Text(confirmTitle)
                                .font(.headline)
                                .opacity(isConfirming ? 0 : 1)
                            if isConfirming {
                                ProgressView()
                                    .tint(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                    }
                    .buttonStyle(MonochromeProminentButtonStyle())
                    .buttonBorderShape(.roundedRectangle(radius: 16))
                    .tint(accent)
                    .disabled(isConfirming || diffs.isEmpty)

                    Button("button.cancel".localized, action: onCancel)
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .disabled(isConfirming)
                }
                .padding(20)
            }
            .modifier(SoftHeaderScrollEdgeModifier())
            .background(Color(.systemGroupedBackground))
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("button.cancel".localized, action: onCancel)
                        .disabled(isConfirming)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}
