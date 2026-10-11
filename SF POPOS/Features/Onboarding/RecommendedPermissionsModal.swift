//
//  RecommendedPermissionsModal.swift
//  SF POPOS
//
//  Created by Samuel Snow on 11/15/25.
//  Extracted from ContentView.swift.
//

import SwiftUI
import UIKit
import UserNotifications

// Recommended Permissions Modal
struct RecommendedPermissionsModal: View {
    @Binding var locationPermissionGranted: Bool
    @Binding var notificationPermissionGranted: Bool
    @ObservedObject var locationManager: LocationManager
    let onDismiss: () -> Void
    let onSkip: () -> Void
    let onComplete: () -> Void
    @StateObject private var notificationManager = NotificationManager.shared
    @State private var allEnabled = false
    
    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 8) {
                        Text("notification.recommended_message".localized)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets(top: 20, leading: 20, bottom: 20, trailing: 20))
                }
                
                Section {
                    PermissionRow(
                        icon: "location.fill",
                        iconColor: .primary,
                        title: "notification.location.title".localized,
                        description: "notification.location.description".localized,
                        isEnabled: locationPermissionGranted,
                        onEnable: {
                            // Check current status first
                            let currentStatus = locationManager.authorizationStatus
                            
                            // Only request if not determined
                            if currentStatus == .notDetermined {
                                locationManager.requestLocationPermission()
                                // The onChange observer will update locationPermissionGranted when status changes
                            } else if currentStatus == .authorizedWhenInUse || currentStatus == .authorizedAlways {
                                // Already authorized
                                locationPermissionGranted = true
                                checkAllEnabled()
                            }
                            // If denied/restricted, user needs to go to Settings
                        }
                    )
                    
                    PermissionRow(
                        icon: "bell.fill",
                        iconColor: .orange,
                        title: "notification.notifications.title".localized,
                        description: "notification.notifications.description".localized,
                        isEnabled: notificationPermissionGranted,
                        onEnable: {
                            // Store previous status before requesting
                            let _ = notificationPermissionGranted
                            
                            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
                                DispatchQueue.main.async {
                                    // Don't show alerts during onboarding
                                    // Don't send notifications during onboarding
                                    
                                    notificationPermissionGranted = granted
                                    if granted {
                                        // Register for remote notifications to get device token
                                        UIApplication.shared.registerForRemoteNotifications()
                                    }
                                    checkAllEnabled()
                                }
                            }
                        }
                    )
                }
                
                if allEnabled {
                    VStack(spacing: 8) {
                        Text("notification.all_enabled".localized)
                            .font(.headline)
                            .foregroundColor(.primary)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 8, trailing: 16))
                    .listRowBackground(Color.clear)
                    
                    Button(action: onComplete) {
                        HStack {
                            Spacer()
                            Text("button.get_started".localized)
                                .fontWeight(.semibold)
                            Spacer()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .listRowBackground(Color.clear)
                }
                
                Section {
                    Button(action: onSkip) {
                        HStack {
                            Spacer()
                            Text("notification.skip_for_now".localized)
                            Spacer()
                        }
                    }
                    .foregroundColor(.secondary)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text("notification.recommended_permissions".localized)
                            .font(.headline)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("button.done".localized) {
                        onDismiss()
                    }
                }
            }
        }
        .onAppear {
            // Update locationPermissionGranted based on current status
            let currentStatus = locationManager.authorizationStatus
            locationPermissionGranted = currentStatus == .authorizedWhenInUse || currentStatus == .authorizedAlways
            checkAllEnabled()
        }
        .onChange(of: locationManager.authorizationStatus) { _, newStatus in
            let isAuthorized = newStatus == .authorizedWhenInUse || newStatus == .authorizedAlways
            if locationPermissionGranted != isAuthorized {
                locationPermissionGranted = isAuthorized
            }
            checkAllEnabled()
        }
        .onChange(of: locationPermissionGranted) { _, _ in
            checkAllEnabled()
        }
        .onChange(of: notificationPermissionGranted) { _, _ in
            checkAllEnabled()
        }
        .neutralAlerts { host in
            host
                .alert("alert.notifications.disabled.title".localized, isPresented: $notificationManager.showDisabledAlert) {
                    Button("button.done".localized, role: .cancel) { }
                } message: {
                    Text("alert.notifications.disabled_title".localized)
                }
        }
    }
    
    private func checkAllEnabled() {
        allEnabled = locationPermissionGranted && notificationPermissionGranted
    }
}

struct PermissionRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let description: String
    let isEnabled: Bool
    let onEnable: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundColor(iconColor)
                .frame(width: 32, height: 32)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.body)
                    .foregroundColor(.primary)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            if isEnabled {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                    .font(.system(size: 22))
            } else {
                Button(action: onEnable) {
                    Text("button.enable".localized)
                        .font(.subheadline)
                        .fontWeight(.medium)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(.vertical, 4)
    }
}
