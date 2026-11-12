//
//  AppUpdateView.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI

// App Update View
struct AppUpdateView: View {
    var appInfo: VersionCheckManager.ReturnResult
    @Binding var forcedUpdate: Bool
    @Binding var safariURL: URL?
    /// View Properties
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(spacing: 15) {
            // App Icon
            if let appLogo = URL(string: appInfo.appLogo) {
                AsyncImage(url: appLogo) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Image(systemName: "app.badge")
                        .font(.system(size: 80))
                        .foregroundColor(.secondary)
                }
                .frame(width: 100, height: 100)
                .clipShape(.rect(cornerRadius: 20))
                .shadow(radius: 10)
            }
            
            VStack(spacing: 8) {
                Text("App Update Available")
                    .font(.title.bold())
                
                Text("There is an app update available from\nversion **\(appInfo.currentVersion)** to version **\(appInfo.availableVersion)**!")
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .padding(.horizontal, 20)
            .padding(.top, 15)
            .padding(.bottom, 5)
            
            VStack(spacing: 8) {
                if let appURL = URL(string: appInfo.appURL) {
                    Button {
                        openURL(appURL, selectedURL: $safariURL)
                        if !forcedUpdate {
                            dismiss()
                        }
                    } label: {
                        Text("Update App")
                            .fontWeight(.medium)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(Color(uiColor: .systemBackground))
                    .buttonBorderShape(.capsule)
                }
                
                if !forcedUpdate {
                    Button {
                        dismiss()
                    } label: {
                        Text("No Thanks!")
                            .fontWeight(.medium)
                            .padding(.vertical, 5)
                            .contentShape(.rect)
                    }
                }
            }
        }
        .fontDesign(.rounded)
        .padding([.horizontal, .top], 20)
        .padding(.bottom, isiOS26 ? 30 : 10)
        .presentationDetents([.height(450)])
        .presentationCornerRadius(isiOS26 ? nil : 30)
        .interactiveDismissDisabled(forcedUpdate)
        .presentationBackground(.background)
    }
    
    var isiOS26: Bool {
        if #available(iOS 26, *) {
            return true
        }
        
        return false
    }
}
