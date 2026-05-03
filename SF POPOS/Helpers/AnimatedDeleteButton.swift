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

/// Optional hooks for destructive flow (countdown title, async delete before dismiss).
struct AnimatedDeleteDestructiveConfig {
    var deleteTitle: Binding<String>
    var deleteEnabled: Binding<Bool>
    var actionBusy: Binding<Bool>
    /// Call `finish()` only after destructive action succeeds so the overlay can dismiss.
    var onDestructiveAction: (@escaping () -> Void) -> Void
    var onOverlayAppear: (() -> Void)?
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
    var customAction: CustomAction?
    var destructiveConfig: AnimatedDeleteDestructiveConfig?
    @ViewBuilder var content: Content
    @ViewBuilder var label: Label
    var action: (_ isCancelled: Bool) -> Void

    @State fileprivate var properties: AnimatedButtonProperties = .init()
    @Environment(\.displayScale) private var displayScale: CGFloat

    var body: some View {
        Button {
            let renderer = ImageRenderer(content:
                label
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
                destructiveConfig: destructiveConfig,
                properties: $properties
            ) {
                content
            } action: { isUserCancelled in
                action(isUserCancelled)
            }
            .ignoresSafeArea()
            .presentationBackground(.clear)
            .persistentSystemOverlays(.hidden)
        }
    }
}

fileprivate struct DeleteButtonView<Content: View>: View {
    var customAction: CustomAction?
    var cornerRadius: AnimatedButtonCornerRadius
    var destructiveConfig: AnimatedDeleteDestructiveConfig?
    @Binding fileprivate var properties: AnimatedButtonProperties
    @ViewBuilder var content: Content
    var action: (_ isUserCancelled: Bool) -> Void

    var body: some View {
        let animate = properties.animate
        let hideSource = properties.hideSource
        let sourceLocation = properties.sourceLocation
        let maskRadius = animate ? cornerRadius.destination : cornerRadius.source

        ZStack(alignment: .bottom) {
            // No dimmed scrim or blur — keeps the overlay clean.
            Color.clear
                .ignoresSafeArea()

            VStack(spacing: 14) {
                content

                ActionButtons()
            }
            .allowsHitTesting(animate)
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 28)
            .safeAreaPadding(.bottom, 20)
            .compositingGroup()
            .geometryGroup()
            .background(
                .background,
                in: RoundedRectangle(cornerRadius: maskRadius, style: .continuous)
            )
            .opacity(animate ? 1 : 0)
            .background {
                GeometryReader {
                    let size = $0.size

                    if let sourceView = properties.sourceView {
                        Image(uiImage: sourceView)
                            .resizable()
                            .frame(
                                width: animate ? size.width : sourceLocation.width,
                                height: animate ? size.height : sourceLocation.height
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .opacity(hideSource ? 0 : 1)
                    }
                }
            }
            .mask {
                RoundedRectangle(cornerRadius: maskRadius, style: .continuous)
                    .frame(
                        width: animate ? nil : sourceLocation.width,
                        height: animate ? nil : sourceLocation.height
                    )
            }
            .padding(.horizontal, 10)
            .visualEffect { content, proxy in
                content
                    .offset(
                        x: animate ? 0 : sourceLocation.midX - (proxy.size.width / 2),
                        y: animate ? -10 : sourceLocation.midY - (proxy.size.height / 2)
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
            destructiveConfig?.onOverlayAppear?()
            if let cfg = destructiveConfig {
                let fmtKey = "account.delete_account.countdown_format"
                let fmt = fmtKey.localized
                cfg.deleteEnabled.wrappedValue = false
                cfg.deleteTitle.wrappedValue = (fmt == fmtKey)
                    ? String(format: "Delete (%d)", 3)
                    : String(format: fmt, 3)
                Task {
                    await runDeleteAccountButtonCountdown(cfg: cfg)
                }
            }
            withAnimation(animation) {
                properties.animate = true
            }
            Task {
                withAnimation(sourceAnimation) {
                    properties.hideSource = true
                }
            }
        }
    }

    @ViewBuilder
    private func ActionButtons() -> some View {
        HStack(spacing: 6) {
            Button {
                dismiss(false)
            } label: {
                Text("button.cancel".localized)
                    .foregroundStyle(Color.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(.gray.opacity(0.3))
                    .clipShape(.capsule)
            }
            .disabled(destructiveConfig?.actionBusy.wrappedValue ?? false)

            Group {
                if let customAction {
                    Button {
                        dismiss(true)
                    } label: {
                        Text(customAction.title)
                            .foregroundStyle(customAction.foreground)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(customAction.background.gradient)
                            .clipShape(.capsule)
                    }
                } else if let cfg = destructiveConfig {
                    let busy = cfg.actionBusy.wrappedValue
                    let canDelete = cfg.deleteEnabled.wrappedValue
                    Button {
                        cfg.onDestructiveAction {
                            dismiss(true)
                        }
                    } label: {
                        Text(cfg.deleteTitle.wrappedValue)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(.red.gradient)
                            .clipShape(.capsule)
                            .opacity(canDelete && !busy ? 1 : 0.45)
                    }
                    .disabled(busy || !canDelete)
                    .id("\(cfg.deleteTitle.wrappedValue)-\(canDelete)-\(busy)")
                } else {
                    Button {
                        dismiss(true)
                    } label: {
                        Text("account.delete_account.confirm".localized)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(.red.gradient)
                            .clipShape(.capsule)
                    }
                }
            }
        }
        .fontWeight(.medium)
    }

    func dismiss(_ status: Bool) {
        withAnimation(animation, completionCriteria: .removed) {
            properties.animate = false
        } completion: {
            noAnimation {
                properties.sourceView = nil
                properties.showDeleteView = false
            }
            action(status)
        }

        Task {
            withAnimation(sourceAnimation.delay(0.08)) {
                properties.hideSource = false
            }
        }
    }

    var animation: Animation {
        .interpolatingSpring(duration: 0.3)
    }

    var sourceAnimation: Animation {
        .smooth(duration: 0.15, extraBounce: 0)
    }
}

extension View {
    func noAnimation(_ content: @escaping () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            content()
        }
    }
}

/// Drives `AnimatedDeleteDestructiveConfig` title + enabled for delete-account flow (3–2–1 then confirm).
fileprivate func runDeleteAccountButtonCountdown(cfg: AnimatedDeleteDestructiveConfig) async {
    let fmtKey = "account.delete_account.countdown_format"
    let confirmText = "account.delete_account.confirm".localized
    for s in stride(from: 2, through: 1, by: -1) {
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let fmt = fmtKey.localized
        let label: String = (fmt == fmtKey)
            ? String(format: "Delete (%d)", s)
            : String(format: fmt, s)
        await MainActor.run {
            cfg.deleteTitle.wrappedValue = label
        }
    }
    try? await Task.sleep(nanoseconds: 1_000_000_000)
    await MainActor.run {
        cfg.deleteTitle.wrappedValue = confirmText
        cfg.deleteEnabled.wrappedValue = true
    }
}
