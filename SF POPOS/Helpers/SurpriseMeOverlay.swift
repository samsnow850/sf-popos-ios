//
//  SurpriseMeOverlay.swift
//  SF POPOS
//
//  Full-screen “Surprise Me” dice roll. Mirrors the NY POPS experience:
//  an immersive scrim with a tumbling die while a random open POPOS is picked.
//

import SwiftUI

struct SurpriseMeOverlay: View {
    let showNoLocationsMessage: Bool
    let onDismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var diceRotation: Double = 0

    var body: some View {
        ZStack {
            Color.black.opacity(showNoLocationsMessage ? 0.55 : 0.78)
                .ignoresSafeArea()
                .onTapGesture {
                    if showNoLocationsMessage {
                        onDismiss()
                    }
                }

            VStack(spacing: 28) {
                Text(showNoLocationsMessage
                     ? "surprise.dialog.no_open_title".localized
                     : "surprise.dialog.rolling_title".localized)
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)

                if showNoLocationsMessage {
                    emptyState
                } else {
                    rollingState
                }
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: 520)
        }
        .accessibilityIdentifier("surprise-me-overlay")
    }

    private var rollingState: some View {
        Group {
            Image(systemName: "dice.fill")
                .font(.system(size: 96))
                .foregroundStyle(.white)
                .rotationEffect(.degrees(diceRotation))
                .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
                .accessibilityHidden(true)
                .onAppear {
                    diceRotation = 0
                    guard !reduceMotion else { return }
                    // One long, continuous tumble: the roll never visibly restarts
                    // no matter how long the pick takes.
                    withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) {
                        diceRotation = 360 * 80
                    }
                }

            Text("surprise.dialog.picking_spot".localized)
                .font(.title3)
                .foregroundStyle(.white.opacity(0.88))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
        }
    }

    private var emptyState: some View {
        Group {
            Image(systemName: "location.slash.fill")
                .font(.system(size: 56))
                .foregroundStyle(.orange.opacity(0.95))
                .accessibilityHidden(true)

            Text("surprise.no_open_locations".localized)
                .font(.title3)
                .foregroundStyle(.white.opacity(0.9))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)

            Button(action: onDismiss) {
                Text("button.ok".localized)
                    .font(.headline)
                    .foregroundStyle(Color(uiColor: .systemBackground))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 28)
            .padding(.top, 8)
        }
    }
}
