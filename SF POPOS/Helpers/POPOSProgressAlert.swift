//
//  POPOSProgressAlert.swift
//  SF POPOS
//
//  Adapted from the Kavsoft Progress Alert example in Downloads.
//

import SwiftUI
import UIKit

struct POPOSProgressAlertConfiguration {
    var tint: Color = .accentColor
    var title: String
    var message: String
    var fallbackOffset: CGFloat = 58
}

extension View {
    /// Presents a native alert with a live `UIProgressView`, based on Kavsoft's
    /// Progress Alert component.
    func poposProgressAlert<Actions: View>(
        config: POPOSProgressAlertConfiguration,
        isPresented: Binding<Bool>,
        progress: Binding<Double>,
        @ViewBuilder actions: @escaping () -> Actions
    ) -> some View {
        neutralAlerts { host in
            host
                .alert(config.title, isPresented: isPresented) {
                    actions()
                } message: {
                    Text("\(config.message)\n")
                }
        }
        .background {
            if isPresented.wrappedValue {
                POPOSProgressAlertAttachment(
                    config: config,
                    progress: progress
                )
            }
        }
    }
}

private struct POPOSProgressAlertAttachment: UIViewRepresentable {
    let config: POPOSProgressAlertConfiguration
    @Binding var progress: Double

    final class Coordinator {
        weak var alertController: UIAlertController?
        weak var progressView: UIProgressView?
        var attachmentScheduled = false
        var attemptsRemaining = 12
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.backgroundColor = .clear
        scheduleAttachment(from: view, coordinator: context.coordinator)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        let clampedProgress = Float(min(max(progress, 0), 1))
        let currentMessage = "\(config.message)\n"

        if context.coordinator.alertController?.message != currentMessage {
            context.coordinator.alertController?.message = currentMessage
        }

        if let progressView = context.coordinator.progressView {
            progressView.tintColor = UIColor(config.tint)
            progressView.setProgress(clampedProgress, animated: true)
        } else {
            scheduleAttachment(from: uiView, coordinator: context.coordinator)
        }
    }

    private func scheduleAttachment(from view: UIView, coordinator: Coordinator) {
        guard !coordinator.attachmentScheduled, coordinator.attemptsRemaining > 0 else { return }
        coordinator.attachmentScheduled = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) {
            coordinator.attachmentScheduled = false

            if let alertController = presentedAlert(from: view),
               alertController.title == config.title {
                attachProgressBar(to: alertController, coordinator: coordinator)
                return
            }

            coordinator.attemptsRemaining -= 1
            scheduleAttachment(from: view, coordinator: coordinator)
        }
    }

    private func presentedAlert(from view: UIView) -> UIAlertController? {
        var controller = view.window?.rootViewController
        while let presented = controller?.presentedViewController {
            controller = presented
        }
        return controller as? UIAlertController
    }

    private func attachProgressBar(
        to controller: UIAlertController,
        coordinator: Coordinator
    ) {
        guard coordinator.progressView == nil else { return }

        coordinator.alertController = controller
        controller.message = "\(config.message)\n"

        let progressView = UIProgressView(progressViewStyle: .default)
        progressView.tintColor = UIColor(config.tint)
        progressView.trackTintColor = UIColor.secondarySystemFill
        progressView.progress = Float(min(max(progress, 0), 1))
        progressView.translatesAutoresizingMaskIntoConstraints = false

        controller.view.addSubview(progressView)

        let horizontalPadding: CGFloat = isIOS26OrLater ? 30 : 15
        NSLayoutConstraint.activate([
            progressView.leadingAnchor.constraint(
                equalTo: controller.view.leadingAnchor,
                constant: horizontalPadding
            ),
            progressView.trailingAnchor.constraint(
                equalTo: controller.view.trailingAnchor,
                constant: -horizontalPadding
            ),
            progressView.topAnchor.constraint(
                equalTo: controller.view.topAnchor,
                constant: progressBarOffset(in: controller)
            )
        ])

        coordinator.progressView = progressView
    }

    private func progressBarOffset(in controller: UIAlertController) -> CGFloat {
        if let contentView = controller.view.poposAllSubviews.first(where: {
            String(describing: type(of: $0)).contains("GroupHeaderScrollView")
        }) {
            return contentView.frame.height - (isIOS26OrLater ? 8 : 20)
        }

        return config.fallbackOffset
    }

    private var isIOS26OrLater: Bool {
        if #available(iOS 26, *) {
            return true
        }
        return false
    }
}

private extension UIView {
    var poposAllSubviews: [UIView] {
        subviews + subviews.flatMap(\.poposAllSubviews)
    }
}
