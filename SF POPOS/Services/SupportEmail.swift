//
//  SupportEmail.swift
//  SF POPOS
//
//  Drafts an email to support in the user's mail app (Mail, Gmail, or Outlook),
//  prefilled with a topic subject, a prompt, and app/device/account details.
//

import FirebaseAuth
import MessageUI
import SwiftUI
import UIKit

enum SupportEmailTopic: String, Identifiable {
    case bug, feedback, featureIdea, general

    var id: String { rawValue }

    fileprivate var subjectKey: String {
        switch self {
        case .bug: return "support.email.subject.bug"
        case .feedback: return "support.email.subject.feedback"
        case .featureIdea: return "support.email.subject.feature"
        case .general: return "support.email.subject.general"
        }
    }

    fileprivate var promptKey: String {
        switch self {
        case .bug: return "support.email.prompt.bug"
        case .feedback: return "support.email.prompt.feedback"
        case .featureIdea: return "support.email.prompt.feature"
        case .general: return "support.email.prompt.general"
        }
    }
}

enum SupportEmail {
    static let address = "support@snowstudios.app"
    /// Opened in the in-app browser when no mail app can take the draft.
    static let fallbackPageURL = URL(string: "https://snowstudios.app/apps/sf-popos")!

    /// Mail apps we can hand a draft to. Gmail and Outlook schemes are declared in
    /// `LSApplicationQueriesSchemes` so `canOpenURL` can detect them.
    enum MailApp: CaseIterable, Identifiable {
        case mail, gmail, outlook

        var id: Self { self }

        var title: String {
            switch self {
            case .mail: return "support.email.app.mail".localized
            case .gmail: return "Gmail"
            case .outlook: return "Outlook"
            }
        }

        func composeURL(subject: String, body: String) -> URL? {
            let to = SupportEmail.encode(SupportEmail.address)
            let subject = SupportEmail.encode(subject)
            let body = SupportEmail.encode(body)
            switch self {
            case .mail: return URL(string: "mailto:\(to)?subject=\(subject)&body=\(body)")
            case .gmail: return URL(string: "googlegmail://co?to=\(to)&subject=\(subject)&body=\(body)")
            case .outlook: return URL(string: "ms-outlook://compose?to=\(to)&subject=\(subject)&body=\(body)")
            }
        }

        var isInstalled: Bool {
            guard let url = composeURL(subject: "", body: "") else { return false }
            return UIApplication.shared.canOpenURL(url)
        }
    }

    static var installedApps: [MailApp] {
        MailApp.allCases.filter(\.isInstalled)
    }

    /// Same subject line for every topic, so support mail is easy to filter.
    static func subject(for topic: SupportEmailTopic) -> String {
        "San Francisco POPOS App Feedback"
    }

    /// Device line always; name, email and user ID only when signed in; then a divider and the prompt.
    @MainActor
    static func body(for topic: SupportEmailTopic) -> String {
        let device = UIDevice.current
        var lines = ["Device: \(device.model), \(device.systemName) \(device.systemVersion)"]

        let auth = AuthManager.shared
        if auth.isAuthenticated {
            if let name = auth.userProfile?.name ?? auth.user?.displayName, !name.isEmpty {
                lines.append("Name: \(name)")
            }
            if let email = auth.userProfile?.email ?? auth.user?.email, !email.isEmpty {
                lines.append("Email: \(email)")
            }
            if let userID = auth.user?.uid, !userID.isEmpty {
                lines.append("User ID: \(userID)")
            }
        }

        return lines.joined(separator: "\n")
            + "\n-\n"
            + "support.email.describe".localized
            + "\n\n"
    }

    fileprivate static func encode(_ value: String) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+?#")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}

private struct SupportEmailDraft: Identifiable {
    let id = UUID()
    let subject: String
    let body: String
}

/// System mail sheet, so writing to support never leaves the app.
private struct SupportMailComposer: UIViewControllerRepresentable {
    let draft: SupportEmailDraft
    let onFinish: () -> Void

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let controller = MFMailComposeViewController()
        controller.mailComposeDelegate = context.coordinator
        controller.setToRecipients([SupportEmail.address])
        controller.setSubject(draft.subject)
        controller.setMessageBody(draft.body, isHTML: false)
        return controller
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let onFinish: () -> Void
        init(onFinish: @escaping () -> Void) { self.onFinish = onFinish }

        func mailComposeController(
            _ controller: MFMailComposeViewController,
            didFinishWith result: MFMailComposeResult,
            error: Error?
        ) {
            onFinish()
        }
    }
}

/// Contact flow: in-app mail sheet → (if this device can't send mail) Mail / Gmail / Cancel alert →
/// (if that app can't be opened) the support page in the in-app browser.
private struct SupportEmailComposerModifier: ViewModifier {
    @Binding var topic: SupportEmailTopic?
    @State private var draft: SupportEmailDraft?
    @State private var choosingAppFor: SupportEmailTopic?
    @State private var fallbackURL: URL?

    func body(content: Content) -> some View {
        content
            .onChange(of: topic) { _, newValue in
                guard let newValue else { return }
                topic = nil
                if MFMailComposeViewController.canSendMail() {
                    draft = SupportEmailDraft(
                        subject: SupportEmail.subject(for: newValue),
                        body: SupportEmail.body(for: newValue)
                    )
                } else {
                    choosingAppFor = newValue
                }
            }
            .sheet(item: $draft) { draft in
                SupportMailComposer(draft: draft) { self.draft = nil }
                    .ignoresSafeArea()
            }
            .inAppSafariSheet(url: $fallbackURL)
            .neutralAlerts { host in
                host
                    .alert(
                        "support.contact.title".localized,
                        isPresented: Binding(get: { choosingAppFor != nil }, set: { if !$0 { choosingAppFor = nil } }),
                        presenting: choosingAppFor
                    ) { value in
                        Button("support.email.app.mail".localized) { open(.mail, topic: value) }
                        if SupportEmail.MailApp.gmail.isInstalled {
                            Button("Gmail") { open(.gmail, topic: value) }
                        }
                        Button("button.cancel".localized, role: .cancel) {}
                    } message: { _ in
                        Text("support.contact.message".localized)
                    }
            }
    }

    @MainActor
    private func open(_ app: SupportEmail.MailApp, topic: SupportEmailTopic) {
        guard let url = app.composeURL(subject: SupportEmail.subject(for: topic), body: SupportEmail.body(for: topic)) else {
            fallbackURL = SupportEmail.fallbackPageURL
            return
        }
        UIApplication.shared.open(url) { success in
            guard !success else { return }
            DispatchQueue.main.async { fallbackURL = SupportEmail.fallbackPageURL }
        }
    }
}

extension View {
    /// Setting `topic` opens a prefilled support email: in-app mail sheet, else a Mail / Gmail choice, else the support page.
    func supportEmailComposer(topic: Binding<SupportEmailTopic?>) -> some View {
        modifier(SupportEmailComposerModifier(topic: topic))
    }
}
