//
//  SurpriseMeOverlay.swift
//  SF POPOS
//
//  Full-screen “Surprise Me” discovery experience.
//

import SwiftUI

struct SurpriseMeOverlay: View {
    let showNoLocationsMessage: Bool
    let onDismiss: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var contentVisible = false
    @State private var subtitleIndex = 0

    private let subtitleKeys = [
        "surprise.dialog.discovering",
        "surprise.finding_best",
    ]

    private var accent: Color { .accentColor }

    var body: some View {
        ZStack {
            background

            VStack(spacing: 0) {
                Spacer(minLength: 0)

                Group {
                    if showNoLocationsMessage {
                        emptyState
                    } else {
                        loadingState
                    }
                }
                .opacity(contentVisible ? 1 : 0)
                .offset(y: contentVisible ? 0 : 16)
                .animation(.spring(response: 0.5, dampingFraction: 0.9), value: showNoLocationsMessage)

                Spacer(minLength: 0)

                if showNoLocationsMessage {
                    Button(action: onDismiss) {
                        Text("button.ok".localized)
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(accent)
                            )
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 28)
                    .padding(.bottom, 44)
                    .opacity(contentVisible ? 1 : 0)
                }
            }
        }
        .ignoresSafeArea()
        .toolbar(.hidden, for: .tabBar)
        .interactiveDismissDisabled(!showNoLocationsMessage)
        .onAppear {
            withAnimation(.spring(response: 0.55, dampingFraction: 0.9)) {
                contentVisible = true
            }
        }
        .task(id: showNoLocationsMessage) {
            guard !showNoLocationsMessage else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2.4))
                guard !Task.isCancelled, !showNoLocationsMessage else { break }
                withAnimation(.easeInOut(duration: 0.4)) {
                    subtitleIndex = (subtitleIndex + 1) % subtitleKeys.count
                }
            }
        }
    }

    // A single soft wash of accent keeps depth without competing with the spinner.
    private var background: some View {
        Color(.systemBackground)
            .overlay(alignment: .top) {
                LinearGradient(
                    colors: [
                        accent.opacity(colorScheme == .dark ? 0.14 : 0.08),
                        .clear,
                    ],
                    startPoint: .top,
                    endPoint: .init(x: 0.5, y: 0.55)
                )
            }
    }

    private var loadingState: some View {
        VStack(spacing: 36) {
            SurpriseMeSpinner(accent: accent)

            VStack(spacing: 8) {
                Text("surprise.dialog.finding_title".localized)
                    .font(.system(.title2, design: .rounded, weight: .semibold))
                    .multilineTextAlignment(.center)

                Text(subtitleKeys[subtitleIndex].localized)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .transition(.opacity)
                    .id(subtitleIndex)
                    .frame(minHeight: 40, alignment: .top)
                    .padding(.horizontal, 40)
            }
        }
        .padding(.horizontal, 24)
    }

    private var emptyState: some View {
        VStack(spacing: 28) {
            ZStack {
                Circle()
                    .fill(accent.opacity(colorScheme == .dark ? 0.16 : 0.10))
                    .frame(width: 116, height: 116)

                Image(systemName: "moon.stars")
                    .font(.system(size: 44, weight: .light))
                    .foregroundStyle(accent)
            }

            VStack(spacing: 8) {
                Text("surprise.dialog.no_open_title".localized)
                    .font(.system(.title2, design: .rounded, weight: .semibold))
                    .multilineTextAlignment(.center)

                Text("surprise.no_open_locations".localized)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }
        }
        .padding(.horizontal, 24)
    }
}

// MARK: - Spinner

private struct SurpriseMeSpinner: View {
    let accent: Color

    @State private var rotation: Double = 0
    @State private var breathing = false

    private let diameter: CGFloat = 116
    private let lineWidth: CGFloat = 3

    var body: some View {
        ZStack {
            Circle()
                .stroke(accent.opacity(0.14), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: 0.3)
                .stroke(
                    AngularGradient(
                        colors: [accent.opacity(0), accent],
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(108)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(rotation))

            Image(systemName: "mappin.and.ellipse")
                .font(.system(size: 34, weight: .regular))
                .foregroundStyle(accent)
                .scaleEffect(breathing ? 1.05 : 0.97)
        }
        .frame(width: diameter, height: diameter)
        .onAppear {
            withAnimation(.linear(duration: 1.1).repeatForever(autoreverses: false)) {
                rotation = 360
            }
            withAnimation(.easeInOut(duration: 1.7).repeatForever(autoreverses: true)) {
                breathing = true
            }
        }
        .accessibilityHidden(true)
    }
}
