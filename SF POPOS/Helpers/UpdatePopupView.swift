//
//  UpdatePopupView.swift
//  SF POPOS
//
//  Created for version 1.7.0 update popup
//

import SwiftUI

struct UpdatePopupView: View {
    @ObservedObject private var versionUpdateManager = VersionUpdateManager.shared

    var body: some View {
        VStack(spacing: 0) {
            // Drag handle
            RoundedRectangle(cornerRadius: 2.5)
                .fill(Color.secondary.opacity(0.3))
                .frame(width: 36, height: 5)
                .padding(.top, 12)
                .padding(.bottom, 8)

            // Header with icon
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(Color.accentColor.opacity(0.15))
                        .frame(width: 80, height: 80)

                    Image(systemName: "sparkles")
                        .font(.system(size: 40, weight: .medium))
                        .foregroundColor(.accentColor)
                }

                Text("What's New in 1.7.0")
                    .font(.system(size: 28, weight: .bold))
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)

            // Content
            VStack(alignment: .leading, spacing: 20) {
                featureRow(
                    icon: "line.3.horizontal.decrease.circle",
                    title: "Sort & filter by amenities",
                    detail: "Narrow down locations using amenity filters and sorting."
                )
                featureRow(
                    icon: "square.grid.2x2",
                    title: "Updated amenity icons",
                    detail: "Clearer visuals for each amenity across the app."
                )
                featureRow(
                    icon: "square.and.arrow.up",
                    title: "Share control moved up",
                    detail: "The share action now sits at the top right for a cleaner layout."
                )
                featureRow(
                    icon: "wrench.and.screwdriver",
                    title: "Fixes & polish",
                    detail: "Minor bug fixes and improvements."
                )
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)

            // Button
            Button(action: {
                dismissPopup()
            }) {
                Text("Got it!")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.accentColor)
                    .cornerRadius(12)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private func featureRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.accentColor.opacity(0.1))
                    .frame(width: 44, height: 44)

                Image(systemName: icon)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(.accentColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 18, weight: .semibold))

                Text(detail)
                    .font(.system(size: 15))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func dismissPopup() {
        versionUpdateManager.markPopupAsShown()
    }
}
