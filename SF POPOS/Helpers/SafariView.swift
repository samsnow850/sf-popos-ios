//
//  SafariView.swift
//  SF POPOS
//
//  In-app web using SFSafariViewController (avoids handing http(s) to the user’s default browser app).
//

import SafariServices
import SwiftUI

private struct IdentifiableWebURL: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

/// `SFSafariViewController` in a **page-style sheet**: full width, reaches the top, not `fullScreenCover`
/// (parent stays dimmed at the bottom). Single `.large` detent — no half-height or drag-to-resize.
struct InAppSafariSheetContent: View {
    let url: URL

    var body: some View {
        SafariView(url: url)
            .ignoresSafeArea()
            .presentationDetents([.large])
            .presentationDragIndicator(.hidden)
            .presentationPageSizingIfAvailable()
    }
}

extension View {
    /// Page-style sheet sizing on iOS 18+; no-op on iOS 17.
    @ViewBuilder
    func presentationPageSizingIfAvailable() -> some View {
        if #available(iOS 18.0, *) {
            presentationSizing(.page)
        } else {
            self
        }
    }

    /// Fitted sheet sizing on iOS 18+; no-op on iOS 17.
    @ViewBuilder
    func presentationFittedSizingIfAvailable() -> some View {
        if #available(iOS 18.0, *) {
            presentationSizing(.fitted)
        } else {
            self
        }
    }

    /// Presents in-app Safari for a bound URL. Dismiss by setting the binding to `nil`.
    func inAppSafariSheet(url: Binding<URL?>) -> some View {
        sheet(item: Binding(
            get: { url.wrappedValue.map { IdentifiableWebURL(url: $0) } },
            set: { url.wrappedValue = $0?.url }
        )) { item in
            InAppSafariSheetContent(url: item.url)
        }
    }
}

struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let configuration = SFSafariViewController.Configuration()
        configuration.barCollapsingEnabled = true
        let safari = SFSafariViewController(url: url, configuration: configuration)
        safari.dismissButtonStyle = .close
        return safari
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
