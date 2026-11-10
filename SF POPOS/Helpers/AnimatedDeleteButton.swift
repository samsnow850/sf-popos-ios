//
//  AnimatedDeleteButton.swift
//  SF POPOS
//
//  Animated delete confirmation (fullScreenCover). Based on Balaji Venkatesh's pattern.
//

import SwiftUI

struct AnimatedButtonCornerRadius {
    var source: CGFloat = 30
    var destination: CGFloat = 45
}

struct CustomAction {
    var title: String
    var background: Color
    var foreground: Color
}

fileprivate struct AnimatedButtonProperties {
    var sourceLocation: CGRect = .zero
    var sourceView: UIImage?
    var hideSource: Bool = false
    var animate: Bool = false
    var showDeleteView: Bool = false
}

struct AnimatedDeleteButton<Content: View, Label: View>: View {
    var cornerRadius: AnimatedButtonCornerRadius = .init()
    /// If greater than zero, the destructive button stays disabled and shows a countdown for this many seconds.
    var destructiveHoldSeconds: Int = 0
    var customAction: CustomAction?
    @ViewBuilder var content: Content
    @ViewBuilder var label: Label
    var action: (_ confirmedDelete: Bool) -> Void
    @State fileprivate var properties: AnimatedButtonProperties = .init()
    @Environment(\.displayScale) private var displayScale: CGFloat

    var body: some View {
        Button {
            let renderer = ImageRenderer(
                content: label
                    .frame(
                        width: properties.sourceLocation.width,
                        height: properties.sourceLocation.height
                    )
                    .clipShape(.rect(cornerRadius: cornerRadius.source))
            )
            renderer.scale = displayScale
            properties.sourceView = renderer.uiImage

            noAnimation {
                properties.showDeleteView = true
            }
        } label: {
            label
                .clipShape(.rect(cornerRadius: cornerRadius.source))
                .contentShape(.rect(cornerRadius: cornerRadius.source))
                .opacity(properties.showDeleteView ? 0 : 1)
        }
        .onGeometryChange(for: CGRect.self, of: {
            $0.frame(in: .global)
        }, action: { newValue in
            properties.sourceLocation = newValue
        })
        .buttonStyle(.plain)
        .fullScreenCover(isPresented: $properties.showDeleteView) {
            DeleteButtonView(
                customAction: customAction,
                cornerRadius: cornerRadius,
                destructiveHoldSeconds: destructiveHoldSeconds,
                properties: $properties,
                content: { content },
                action: action
            )
            .presentationBackground(.clear)
            .persistentSystemOverlays(.hidden)
        }
    }
}

fileprivate struct DeleteButtonView<Content: View>: View {
    var customAction: CustomAction?
    var cornerRadius: AnimatedButtonCornerRadius
    var destructiveHoldSeconds: Int
    @Binding fileprivate var properties: AnimatedButtonProperties
    @ViewBuilder var content: Content
    var action: (_ confirmedDelete: Bool) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var destructiveCountdownRemaining: Int = 0

    var body: some View {
        let animate = properties.animate
        let hideSource = properties.hideSource
        let sourceLocation = properties.sourceLocation

        ZStack(alignment: .bottom) {
            Rectangle()
                .fill(.black.opacity(animate ? 0.4 : 0))
                .ignoresSafeArea()

            VStack(spacing: 10) {
                content
                actionButtons
            }
            .allowsHitTesting(animate)
            .padding(20)
            .compositingGroup()
            .geometryGroup()
            .background(.background, in: clipShape)
            .overlay {
                if colorScheme == .dark {
                    let radius = properties.animate ? cornerRadius.destination : cornerRadius.source
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                        .opacity(animate ? 1 : 0)
                }
            }
            .blur(radius: animate ? 0 : 10)
            .opacity(animate ? 1 : 0)
            .background {
                GeometryReader { proxy in
                    let size = proxy.size
                    if let sourceView = properties.sourceView {
                        Image(uiImage: sourceView)
                            .resizable()
                            .frame(
                                width: animate ? size.width : sourceLocation.width,
                                height: animate ? size.height : sourceLocation.height
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .blur(radius: hideSource ? 10 : 0)
                            .opacity(hideSource ? 0 : 1)
                    }
                }
            }
            .mask {
                clipShape
                    .frame(
                        width: animate ? nil : sourceLocation.width,
                        height: animate ? nil : sourceLocation.height
                    )
            }
            .padding(.horizontal, 10)
            .visualEffect { content, proxy in
                content
                    .offset(
                        x: animate ? 0 : sourceLocation.midX - proxy.frame(in: .global).minX - (proxy.size.width / 2),
                        y: animate ? -10 : sourceLocation.midY - proxy.frame(in: .global).minY - (proxy.size.height / 2)
                    )
            }
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity,
                alignment: animate ? .bottom : .topLeading
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            destructiveCountdownRemaining = max(0, destructiveHoldSeconds)
            withAnimation(animation) {
                properties.animate = true
            }
            Task {
                withAnimation(sourceAnimation) {
                    properties.hideSource = true
                }
            }
            if destructiveHoldSeconds > 0 {
                Task { @MainActor in
                    for _ in 0..<destructiveHoldSeconds {
                        try? await Task.sleep(for: .seconds(1))
                        destructiveCountdownRemaining = max(0, destructiveCountdownRemaining - 1)
                    }
                }
            }
        }
    }

    private var destructiveButtonEnabled: Bool {
        destructiveCountdownRemaining == 0
    }

    @ViewBuilder
    private var actionButtons: some View {
        HStack(spacing: 6) {
            Button {
                dismiss(confirmedDelete: false)
            } label: {
                Text("button.cancel".localized)
                    .foregroundStyle(Color.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(.gray.opacity(0.3))
                    .clipShape(.capsule)
            }

            Button {
                guard destructiveButtonEnabled else { return }
                dismiss(confirmedDelete: true)
            } label: {
                if let customAction {
                    if destructiveButtonEnabled {
                        Text(customAction.title)
                            .foregroundStyle(customAction.foreground)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(customAction.background.gradient)
                            .clipShape(.capsule)
                    } else {
                        Text("\(customAction.title) (\(destructiveCountdownRemaining))")
                            .foregroundStyle(.secondary)
                            .font(.body.weight(.semibold))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(Color.gray.opacity(0.28))
                            .clipShape(.capsule)
                    }
                } else if destructiveButtonEnabled {
                    Text("account.delete_account.confirm".localized)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(.red.gradient)
                        .clipShape(.capsule)
                } else {
                    Text(String(format: "account.delete_account.countdown_format".localized, destructiveCountdownRemaining))
                        .foregroundStyle(.secondary)
                        .font(.body.weight(.semibold))
                        .monospacedDigit()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Color.gray.opacity(0.28))
                        .clipShape(.capsule)
                }
            }
            .disabled(!destructiveButtonEnabled)
        }
        .fontWeight(.medium)
    }

    private func dismiss(confirmedDelete: Bool) {
        withAnimation(animation, completionCriteria: .removed) {
            properties.animate = false
        } completion: {
            noAnimation {
                properties.sourceView = nil
                properties.showDeleteView = false
            }
            action(confirmedDelete)
        }

        Task {
            withAnimation(sourceAnimation.delay(0.08)) {
                properties.hideSource = false
            }
        }
    }

    private var clipShape: AnyShape {
        let radius = properties.animate ? cornerRadius.destination : cornerRadius.source
        return .init(.rect(cornerRadius: radius))
    }

    private var animation: Animation {
        .interpolatingSpring(duration: 0.3)
    }

    private var sourceAnimation: Animation {
        .smooth(duration: 0.15, extraBounce: 0)
    }
}

extension View {
    fileprivate func noAnimation(_ content: @escaping () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            content()
        }
    }
}
