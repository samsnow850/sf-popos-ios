//
//  LegalDocumentViews.swift
//  SF POPOS
//
//  Single source of truth for in-app Privacy Policy and Terms of Use.
//

import SwiftUI

// MARK: - Document kind

enum LegalDocumentKind: String, Identifiable, CaseIterable {
    case privacy
    case terms

    var id: String { rawValue }

    var navigationTitleKey: String {
        switch self {
        case .privacy: return "button.privacy_policy"
        case .terms: return "settings.terms_of_use"
        }
    }
}

// MARK: - Copy (English — update dates here to reflect everywhere)

private enum LegalCopy {
    static let lastUpdated = "April 28, 2026"
    static let contactEmail = "support@sfpopos.app"

    static let privacySections: [(title: String, body: [String])] = [
        (
            "Introduction",
            [
                """
                SF POPOS (“we,” “us,” or “our”) operates the SF POPOS mobile application (the “App”). This Privacy Policy describes how information is handled when you use the App, including when you browse without an account and when you choose to create or use an account with email, Sign in with Apple, or Google.
                """,
                """
                We built SF POPOS to help you discover San Francisco’s Privately Owned Public Open Spaces (POPOS). We do not sell your personal information. We do not use your data to run cross-app advertising or behavioral profiling for marketing purposes. Certain service providers—such as Apple, Google, and our authentication and cloud infrastructure—may process limited information when you use optional sign-in features or when the App communicates with our servers. This policy explains that in plain language.
                """
            ]
        ),
        (
            "Information you provide directly",
            [
                """
                You can use many features of the App without creating an account. If you choose to sign up or sign in, you may provide or authorize access to information such as: your name, email address, profile image (if you sign in with Apple or Google and they share it), and credentials managed by your chosen sign-in method.
                """,
                """
                If you contact us (for example, at \(contactEmail)), we receive whatever information you include in your message.
                """
            ]
        ),
        (
            "Information collected automatically",
            [
                """
                Like most mobile apps, when you use SF POPOS your device and our service providers may process technical data needed to operate the App—such as device type, operating system version, app version, general diagnostic or crash information, and network requests. This helps us keep the App reliable and secure.
                """,
                """
                If you grant location permission, the App uses your location on your device to show nearby POPOS and related map features. Location is used to provide the service you asked for; we do not use it to build a profile of you for sale to advertisers.
                """
            ]
        ),
        (
            "Optional sign-in: Apple, Google, and authentication providers",
            [
                """
                When you use Sign in with Apple or Google, Apple or Google (and their subprocessors) process authentication data according to their own privacy policies and terms. You should review Apple’s and Google’s policies to understand what they collect and how they use it. We receive from them only what is needed to create or access your account in our systems (for example, an identifier, email, or name, depending on what you authorize).
                """,
                """
                We use industry-standard authentication and cloud services (such as Firebase Authentication and related Google Cloud infrastructure) to manage accounts, protect sign-in, and sync certain app data you choose to store with your account (for example, favorites if that feature is tied to your profile). Google’s services are governed by Google’s privacy policy and data processing terms. Data processed by these providers is subject to their safeguards and regional practices.
                """
            ]
        ),
        (
            "How we use information",
            [
                """
                We use information to: operate and improve the App; authenticate you when you choose to sign in; maintain account-related features you use; respond to support requests; protect the security and integrity of our services; and comply with law when required.
                """,
                """
                We do not sell your personal information to third parties for money. We do not use third-party advertising SDKs to track you across other companies’ apps or websites for targeted ads.
                """
            ]
        ),
        (
            "Sharing of information",
            [
                """
                We share information only as needed to run the App: with service providers who process data on our behalf under contractual obligations (for example, authentication, hosting, and infrastructure); when required by law, legal process, or to protect rights and safety; or in connection with a merger, acquisition, or asset sale, subject to appropriate notices where required.
                """,
                """
                POPOS location and descriptive information displayed in the App is sourced from public datasets and attributions described in the App; that is not “your” personal data in the sense of account information.
                """
            ]
        ),
        (
            "Data retention",
            [
                """
                We retain account-related information for as long as your account is active or as needed to provide the service. You may be able to delete your account or certain data through in-app controls or by contacting us. Residual copies may persist for a limited time in backups or logs in line with standard practice.
                """
            ]
        ),
        (
            "Security",
            [
                """
                We take reasonable administrative, technical, and organizational measures designed to protect information appropriate to the nature of the services we provide. No method of transmission or storage is completely secure; we cannot guarantee absolute security.
                """
            ]
        ),
        (
            "Children",
            [
                """
                The App is not directed to children under 13 (or the minimum age required in your jurisdiction), and we do not knowingly collect personal information from children for targeted marketing. If you believe we have collected information from a child inappropriately, please contact us and we will take appropriate steps.
                """
            ]
        ),
        (
            "Your choices and rights",
            [
                """
                Depending on where you live, you may have rights to access, correct, delete, or export personal information, or to object to or restrict certain processing. You can exercise many choices in the App (for example, sign out, adjust permissions, or use account deletion if offered). You may also contact us at \(contactEmail). We will respond in line with applicable law.
                """
            ]
        ),
        (
            "International users",
            [
                """
                If you access the App from outside the United States, your information may be processed in the United States or other countries where we or our service providers operate, which may have different data protection rules than your country.
                """
            ]
        ),
        (
            "Changes to this policy",
            [
                """
                We may update this Privacy Policy from time to time. We will post the updated version in the App and revise the “Last updated” date. If changes are material, we may provide additional notice as appropriate. Continued use of the App after the effective date constitutes your acknowledgment of the updated policy, to the extent permitted by law.
                """
            ]
        ),
        (
            "Contact",
            [
                """
                Questions about this Privacy Policy: \(contactEmail)
                """
            ]
        )
    ]

    static let termsSections: [(title: String, body: [String])] = [
        (
            "Agreement to these terms",
            [
                """
                These Terms of Use (“Terms”) govern your access to and use of the SF POPOS mobile application (the “App”) operated by SF POPOS (“we,” “us,” or “our”). By downloading, accessing, or using the App, you agree to these Terms. If you do not agree, do not use the App.
                """
            ]
        ),
        (
            "Description of the service",
            [
                """
                SF POPOS is a free application that helps users find and learn about San Francisco’s Privately Owned Public Open Spaces (POPOS). The App provides informational content, maps, and related features. Some features may be available without an account; others may require you to create or sign in to an account using email, Sign in with Apple, or Google.
                """,
                """
                Information about POPOS locations is derived from public sources and third-party datasets, including the San Francisco Planning Department and SPUR, as credited in the App. We are grateful for their work in making this information available.
                """
            ]
        ),
        (
            "Eligibility and accounts",
            [
                """
                You must be legally able to enter a binding agreement in your jurisdiction to use the App in a way that requires an account. When you create an account, you agree to provide accurate information and to keep your credentials secure. You are responsible for activity under your account unless caused by our gross negligence or unauthorized access that you could not reasonably prevent after using available security features.
                """,
                """
                If you use Sign in with Apple, Google, or similar methods, your use of those services is also governed by the respective provider’s terms and privacy policies. We are not responsible for the availability or behavior of third-party authentication services.
                """
            ]
        ),
        (
            "License to use the App",
            [
                """
                Subject to these Terms, we grant you a personal, non-exclusive, non-transferable, revocable license to use the App for your own non-commercial exploration of POPOS, unless we expressly agree otherwise in writing.
                """,
                """
                You may not: copy, modify, or create derivative works of the App except as allowed by applicable law; reverse engineer, decompile, or attempt to extract source code except where prohibited by law; remove proprietary notices; use the App in violation of law or third-party rights; interfere with or disrupt the App or servers; scrape or automate access in a way that burdens our systems; or use the App to build a competing mapping or directory product without permission.
                """
            ]
        ),
        (
            "User conduct",
            [
                """
                You agree to use the App responsibly and lawfully. When visiting physical POPOS locations, follow posted rules, respect property and other people, and comply with local regulations. The App is for information only; it does not grant any property interest or guarantee access to any space.
                """
            ]
        ),
        (
            "Intellectual property",
            [
                """
                The App, its branding, and our original content are owned by SF POPOS or our licensors and are protected by intellectual property laws. POPOS data attributions and underlying dataset terms may impose additional requirements on reuse of location information outside the App; consult the original sources for redistribution or commercial use.
                """
            ]
        ),
        (
            "Third-party services and links",
            [
                """
                The App may integrate or link to third-party services (including Apple, Google, mapping components, and cloud infrastructure). Your use of those services is at your discretion and subject to their terms. We are not responsible for third-party content, availability, or practices.
                """
            ]
        ),
        (
            "Disclaimers",
            [
                """
                THE APP AND ALL CONTENT ARE PROVIDED “AS IS” AND “AS AVAILABLE,” WITHOUT WARRANTIES OF ANY KIND, WHETHER EXPRESS OR IMPLIED, INCLUDING IMPLIED WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE, AND NON-INFRINGEMENT, TO THE MAXIMUM EXTENT PERMITTED BY LAW.
                """,
                """
                POPOS hours, access rules, and conditions change. Information may be incomplete, outdated, or inaccurate. Always verify critical details on site or with building management. Your use of real-world locations is at your own risk.
                """
            ]
        ),
        (
            "Limitation of liability",
            [
                """
                TO THE MAXIMUM EXTENT PERMITTED BY LAW, SF POPOS AND OUR OFFICERS, DIRECTORS, EMPLOYEES, AND AFFILIATES WILL NOT BE LIABLE FOR ANY INDIRECT, INCIDENTAL, SPECIAL, CONSEQUENTIAL, OR PUNITIVE DAMAGES, OR ANY LOSS OF PROFITS, DATA, OR GOODWILL, ARISING OUT OF OR RELATED TO YOUR USE OF THE APP OR INABILITY TO USE THE APP, EVEN IF WE HAVE BEEN ADVISED OF THE POSSIBILITY OF SUCH DAMAGES.
                """,
                """
                OUR TOTAL LIABILITY FOR ANY CLAIM ARISING OUT OF THESE TERMS OR THE APP WILL NOT EXCEED THE GREATER OF (A) THE AMOUNT YOU PAID US FOR THE APP IN THE TWELVE (12) MONTHS BEFORE THE CLAIM (IF ANY) OR (B) ONE HUNDRED U.S. DOLLARS (US $100), EXCEPT WHERE LIMITATION IS PROHIBITED BY LAW.
                """
            ]
        ),
        (
            "Indemnity",
            [
                """
                To the extent permitted by law, you agree to indemnify and hold harmless SF POPOS and our affiliates from claims, damages, losses, and expenses (including reasonable attorneys’ fees) arising from your misuse of the App, violation of these Terms, or violation of third-party rights.
                """
            ]
        ),
        (
            "Termination",
            [
                """
                We may suspend or terminate access to the App or your account if we reasonably believe you violated these Terms or pose a security risk. You may stop using the App at any time. Provisions that by their nature should survive (including disclaimers, limitations of liability, and governing law) will survive termination.
                """
            ]
        ),
        (
            "Governing law",
            [
                """
                These Terms are governed by the laws of the State of California, without regard to conflict-of-law rules, except where mandatory consumer protection laws of your jurisdiction require otherwise. Courts in San Francisco County, California, shall have exclusive jurisdiction for disputes arising from these Terms, subject to mandatory arbitration or venue rules that apply to you.
                """
            ]
        ),
        (
            "Changes to these Terms",
            [
                """
                We may modify these Terms from time to time. We will post the updated Terms in the App and update the effective date. Continued use after the effective date constitutes acceptance of the revised Terms, where permitted by law.
                """
            ]
        ),
        (
            "Contact",
            [
                """
                For questions about these Terms: \(contactEmail)
                """
            ]
        )
    ]
}

// MARK: - Page view (reuse via NavigationLink or sheet)

struct LegalDocumentPageView: View {
    let document: LegalDocumentKind
    /// When `true`, shows a Done button (e.g. modal sheet). When `false`, rely on navigation back.
    var showCloseButton: Bool = false

    @Environment(\.dismiss) private var dismiss

    private var sections: [(title: String, body: [String])] {
        switch document {
        case .privacy: return LegalCopy.privacySections
        case .terms: return LegalCopy.termsSections
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Last updated: \(LegalCopy.lastUpdated)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 4)

                ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(section.title)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.primary)

                        ForEach(Array(section.body.enumerated()), id: \.offset) { _, paragraph in
                            Text(paragraph.trimmingCharacters(in: .whitespacesAndNewlines))
                                .font(.body)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .padding(.bottom, 32)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(document.navigationTitleKey.localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showCloseButton {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("button.done".localized) {
                        dismiss()
                    }
                }
            }
        }
    }
}
