//
//  AuthView.swift
//  SF POPOS
//
//  Created for Firebase Authentication UI
//

import SwiftUI
import FirebaseAuth
import GoogleSignIn
import GoogleSignInSwift
import UIKit

struct AuthView: View {
    @ObservedObject var authManager = AuthManager.shared
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        NavigationStack {
            Form {
                // Google Sign-In
                Section {
                    HStack {
                        Spacer()
                        GoogleSignInButton(
                            scheme: colorScheme == .dark ? .dark : .light,
                            style: .standard,
                            state: authManager.isLoading ? .disabled : .normal,
                            action: handleGoogleSignIn
                        )
                        .fixedSize()
                        Spacer()
                    }
                } header: {
                    Text("auth.sign_in".localized)
                } footer: {
                    Text("Sign in with your Google account to save your favorites and visited locations.")
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                
                if let errorMessage = authManager.errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }
            }
            .navigationTitle("auth.sign_in".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("button.cancel".localized) {
                        dismiss()
                    }
                }
            }
            .onChange(of: authManager.isAuthenticated) { oldValue, newValue in
                if newValue {
                    dismiss()
                }
            }
        }
    }
    
    private func handleGoogleSignIn() {
        // Find the current window scene
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene else {
            authManager.errorMessage = "auth.error.window_scene".localized
            return
        }
        
        // Get the root view controller from the window scene
        guard let rootViewController = windowScene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
            authManager.errorMessage = "auth.error.root_view_controller".localized
            return
        }
        
        // Find the topmost presented view controller
        var topViewController = rootViewController
        while let presented = topViewController.presentedViewController {
            topViewController = presented
        }
        
        // Use AuthManager's signInWithGoogle method which handles both Google Sign-In and Firebase authentication
        authManager.signInWithGoogle(presentingViewController: topViewController) { result in
            switch result {
            case .success:
                // Success - onChange will handle dismissal
                break
            case .failure:
                // Error is handled by AuthManager
                break
            }
        }
    }
}
