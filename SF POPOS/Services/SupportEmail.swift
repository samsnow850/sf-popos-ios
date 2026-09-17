//
//  SupportEmail.swift
//  SF POPOS
//
//  Drafts an email to support in the user's mail app (Mail, Gmail, or Outlook),
//  prefilled with a topic subject, a prompt, and app/device/account details.
//

import FirebaseAuth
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

    static func subject(for topic: SupportEmailTopic) -> String {
        "SF POPOS – " + topic.subjectKey.localized
    }

    @MainActor
    static func body(for topic: SupportEmailTopic) -> String {
        let bundle = Bundle.main
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        let device = UIDevice.current

        var details = [
            "App: SF POPOS \(version) (\(build))",
            "Device: \(deviceModelIdentifier) · \(device.systemName) \(device.systemVersion)",
            "Language: \(LanguageManager.shared.effectiveLanguage)",
        ]

        let auth = AuthManager.shared
        if auth.isAuthenticated {
            if let name = auth.userProfile?.name ?? auth.user?.displayName, !name.isEmpty {
                details.append("Name: \(name)")
            }
            if let email = auth.userProfile?.email ?? auth.user?.email, !email.isEmpty {
                details.append("Account email: \(email)")
            }
        }

        return topic.promptKey.localized
            + "\n\n\n\n"
            + "———\n"
            + "support.email.details_header".localized + "\n"
            + details.joined(separator: "\n")
    }

    private static var deviceModelIdentifier: String {
        #if targetEnvironment(simulator)
        return ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? "Simulator"
        #else
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { buffer in
            String(decoding: buffer.prefix(while: { $0 != 0 }), as: UTF8.self)
        }
        #endif
    }

    fileprivate static func encode(_ value: String) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+?#")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}

private struct SupportEmailComposerModifier: ViewModifier {
    @Binding var topic: SupportEmailTopic?
    @State private var choosingAppFor: SupportEmailTopic?
    @State private var showNoMailApp = false

    func body(content: Content) -> some View {
        content
            .onChange(of: topic) { _, newValue in
                guard let newValue else { return }
                topic = nil
                let apps = SupportEmail.installedApps
                switch apps.count {
                case 0:
                    UIPasteboard.general.string = SupportEmail.address
                    showNoMailApp = true
                case 1:
                    open(apps[0], topic: newValue)
                default:
                    choosingAppFor = newValue
                }
            }
            .neutralAlerts { host in
                host
                    .confirmationDialog(
                        "support.email.choose_app".localized,
                        isPresented: Binding(get: { choosingAppFor != nil }, set: { if !$0 { choosingAppFor = nil } }),
                        titleVisibility: .visible,
                        presenting: choosingAppFor
                    ) { value in
                        ForEach(SupportEmail.installedApps) { app in
                            Button(app.title) { open(app, topic: value) }
                        }
                        Button("button.cancel".localized, role: .cancel) {}
                    }
                    .alert("support.email.no_app.title".localized, isPresented: $showNoMailApp) {
                        Button("button.ok".localized, role: .cancel) {}
                    } message: {
                        Text("support.email.no_app.message".localized(with: SupportEmail.address))
                    }
            }
    }

    @MainActor
    private func open(_ app: SupportEmail.MailApp, topic: SupportEmailTopic) {
        guard let url = app.composeURL(subject: SupportEmail.subject(for: topic), body: SupportEmail.body(for: topic)) else { return }
        UIApplication.shared.open(url)
    }
}

extension View {
    /// Setting `topic` opens a prefilled support email, asking which app to use when several are installed.
    func supportEmailComposer(topic: Binding<SupportEmailTopic?>) -> some View {
        modifier(SupportEmailComposerModifier(topic: topic))
    }
}
