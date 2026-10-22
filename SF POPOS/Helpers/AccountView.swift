//
//  AccountView.swift
//  SF POPOS
//
//  Created for Account Management UI
//

import SwiftUI
import FirebaseAuth
import PhotosUI
import UIKit
import AuthenticationServices
import Combine

private enum AccountSheet: String, Identifiable {
    case addEmailPassword

    var id: String { rawValue }
}

struct AccountView: View {
    @ObservedObject var authManager = AuthManager.shared
    @ObservedObject private var notificationManager = InAppNotificationManager.shared
    @Environment(\.dismiss) var dismiss

    @State private var isLoading = false
    @State private var showLogoutAlert = false
    @State private var showResetPasswordAlert = false
    @State private var showSuccessAlert = false
    @State private var successMessage = ""
    @State private var showErrorAlert = false
    @State private var errorMessage = ""
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var profileImage: UIImage?
    @State private var showCameraPicker = false
    @State private var showPhotosLibraryPicker = false
    @State private var showDeletePhotoAlert = false
    @State private var updatingProviderID: String?
    @State private var providerActionMessage: String?
    @State private var showDisconnectEmailPasswordAlert = false
    @State private var showDisconnectGoogleAlert = false
    @State private var showDisconnectAppleAlert = false
    @State private var presentedSheet: AccountSheet?

    @State private var showDeleteReauthMethodPicker = false
    @State private var deleteReauthProviderChoices: [String] = []
    @State private var showDeleteEmailPasswordPrompt = false
    @State private var showDeleteAccountSheet = false
    @State private var deleteEmailPassword = ""
    @State private var deleteAccountError: String?
    @State private var isDeletingAccount = false

    private var hasProfilePicture: Bool {
        profileImage != nil || (authManager.userProfile?.profilePictureURL.map { !$0.isEmpty } ?? false)
    }

    private var needsPasswordToDelete: Bool {
        authManager.hasEmailPasswordProvider()
            && !(authManager.user?.email?.isEmpty ?? true)
    }

    private var linkedProviderIDs: Set<String> {
        Set((authManager.user?.providerData ?? []).map(\.providerID)).subtracting(["firebase"])
    }

    private var emailAddress: String {
        authManager.user?.email?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private var isGoogleConnected: Bool { linkedProviderIDs.contains(GoogleAuthProviderID) }
    private var isAppleConnected: Bool { linkedProviderIDs.contains("apple.com") }
    private var isEmailPasswordConnected: Bool { linkedProviderIDs.contains(EmailAuthProviderID) }
    private var isUpdatingProvider: Bool { updatingProviderID != nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                profilePictureView

                    Spacer().frame(height: 28)
                    SFAccountSectionLabel(text: "account.profile".localized)
                    SFAccountGroupCard {
                        SFAccountInfoRow(
                            icon: "person.fill",
                            title: "account.name".localized,
                            value: authManager.userProfile?.name ?? "account.name.not_set".localized,
                            copyTitle: "account.copy_name".localized,
                            onCopy: (authManager.userProfile?.name).map { name in { copyToClipboard(name) } }
                        )
                        if authManager.isAdmin {
                            SFAccountInsetDivider()
                            SFAccountInfoRow(
                                icon: "shield.fill",
                                title: "account.role".localized,
                                value: "account.role.admin".localized,
                                iconTint: .orange,
                                valueColor: .orange
                            )
                        }
                    }

                    Spacer().frame(height: 28)
                    SFAccountSectionLabel(text: "notifications.list.title".localized)
                    SFAccountGroupCard {
                        NavigationLink {
                            InAppNotificationsListView()
                        } label: {
                            SFAccountInfoRow(
                                icon: "bell.fill",
                                title: "notifications.inbox".localized,
                                value: notificationManager.unreadCount > 0
                                    ? "notifications.unread_count".localized(with: notificationManager.unreadCount)
                                    : "notifications.none_unread".localized,
                                trailingSystemName: "chevron.right"
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer().frame(height: 28)
                    SFAccountSectionLabel(text: "account.information".localized)
                    SFAccountGroupCard {
                        if !emailAddress.isEmpty {
                            SFAccountInfoRow(
                                icon: "envelope.fill",
                                title: "account.email".localized,
                                value: emailAddress,
                                copyTitle: "account.copy_email".localized,
                                onCopy: { copyToClipboard(emailAddress) }
                            )
                        }
                        if let uid = authManager.user?.uid {
                            if !emailAddress.isEmpty { SFAccountInsetDivider() }
                            SFAccountInfoRow(
                                icon: "person.text.rectangle",
                                title: "account.user_id".localized,
                                value: uid,
                                monospaced: true,
                                copyTitle: "account.copy_user_id".localized,
                                onCopy: { copyToClipboard(uid) }
                            )
                        }
                        if let createdAt = authManager.userProfile?.createdAt {
                            SFAccountInsetDivider()
                            SFAccountInfoRow(
                                icon: "calendar",
                                title: "account.created".localized,
                                value: createdAt.formatted(date: .abbreviated, time: .omitted),
                                copyTitle: "account.copy_date".localized,
                                onCopy: { copyToClipboard(createdAt.formatted(date: .abbreviated, time: .shortened)) }
                            )
                        }
                    }

                    Text("account.copy_hint".localized)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                        .padding(.top, 8)

                    Spacer().frame(height: 28)
                    SFAccountSectionLabel(text: "Connected Accounts")
                    SFAccountGroupCard {
                        SFAccountProviderRow(
                            iconSystemName: "envelope.fill",
                            title: "account.email_password.title".localized,
                            subtitle: isEmailPasswordConnected
                                ? emailAddress
                                : "account.email_password.connect_subtitle".localized,
                            iconTint: .primary,
                            connected: isEmailPasswordConnected,
                            isBusy: updatingProviderID == EmailAuthProviderID,
                            onConnect: { presentedSheet = .addEmailPassword },
                            onDisconnect: requestDisconnectEmailPassword
                        )
                        SFAccountInsetDivider()
                        SFAccountProviderRow(
                            iconAssetName: "GoogleG",
                            title: "Google",
                            connected: isGoogleConnected,
                            isBusy: updatingProviderID == GoogleAuthProviderID,
                            onConnect: connectGoogle,
                            onDisconnect: requestDisconnectGoogle
                        )
                        SFAccountInsetDivider()
                        SFAccountProviderRow(
                            iconSystemName: "apple.logo",
                            title: "Apple",
                            iconTint: .primary,
                            connected: isAppleConnected,
                            isBusy: updatingProviderID == "apple.com",
                            onConnect: connectApple,
                            onDisconnect: requestDisconnectApple
                        )
                    }

                    if let providerActionMessage {
                        Text(providerActionMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.top, 6)
                            .padding(.horizontal, 4)
                    }

                    Spacer().frame(height: 28)
                    SFAccountSectionLabel(text: "account.actions".localized)
                    SFAccountGroupCard {
                        if needsPasswordToDelete {
                            SFAccountNavigationRow(
                                icon: "lock.rotation",
                                title: "account.reset_password".localized,
                                onTap: { showResetPasswordAlert = true }
                            )
                            SFAccountInsetDivider()
                        }
                        SFAccountNavigationRow(
                            icon: "rectangle.portrait.and.arrow.right",
                            title: "account.log_out".localized,
                            subtitle: "Sign out on this device",
                            iconTint: .red,
                            titleColor: .red,
                            onTap: { showLogoutAlert = true }
                        )
                    }

                    Spacer().frame(height: 28)
                    deleteAccountButton

                    if isLoading || isDeletingAccount || isUpdatingProvider {
                        ProgressView()
                            .tint(.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .background(Color(.systemGroupedBackground))
            .photosPicker(isPresented: $showPhotosLibraryPicker, selection: $selectedPhoto, matching: .images)
            .sheet(item: $presentedSheet) { sheet in
                switch sheet {
                case .addEmailPassword:
                    AddEmailPasswordView(authManager: authManager) {
                        providerActionMessage = "account.email_password.connected".localized
                    }
                }
            }
            .navigationTitle("account.title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .tint(.primary)
            .toolbar(.hidden, for: .tabBar)
            .onAppear {
                loadProfileImage()
                authManager.refreshCurrentUser()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    hideTabBar()
                }
            }
            .onDisappear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    showTabBar()
                }
            }
            .onChange(of: selectedPhoto) { _, newValue in
                if let newValue {
                    loadImage(from: newValue)
                }
            }
            .onChange(of: authManager.userProfile?.profilePictureURL) { _, _ in
                loadProfileImage()
            }
            .neutralAlerts { host in
                host
                    .alert("account.log_out".localized, isPresented: $showLogoutAlert) {
                        Button("button.cancel".localized, role: .cancel) { }
                        Button("account.log_out".localized, role: .destructive) {
                            authManager.signOut()
                            dismiss()
                        }
                    } message: {
                        Text("account.log_out.message".localized)
                    }
                    .alert("account.reset_password.prompt_title".localized, isPresented: $showResetPasswordAlert) {
                        Button("button.cancel".localized, role: .cancel) { }
                        Button("account.reset_password.send_email".localized) {
                            sendPasswordResetEmail()
                        }
                    } message: {
                        if let email = authManager.user?.email {
                            Text(String(format: "account.reset_password.message".localized, email))
                        }
                    }
            }
            .onChange(of: authManager.isAuthenticated) { oldValue, newValue in
                if oldValue == true && newValue == false {
                    dismiss()
                }
            }
            .neutralAlerts { host in
                host
                    .alert("account.success".localized, isPresented: $showSuccessAlert) {
                        Button("button.ok".localized, role: .cancel) { }
                    } message: {
                        Text(successMessage)
                    }
                    .alert("account.error".localized, isPresented: $showErrorAlert) {
                        Button("button.ok".localized, role: .cancel) { }
                    } message: {
                        Text(errorMessage)
                    }
                    .alert("account.email_password.disconnect_title".localized, isPresented: $showDisconnectEmailPasswordAlert) {
                        Button("button.cancel".localized, role: .cancel) { }
                        Button("account.connected_accounts.disconnect".localized, role: .destructive) {
                            disconnectProvider(
                                EmailAuthProviderID,
                                label: "account.email_password.title".localized
                            )
                        }
                    } message: {
                        Text("account.email_password.disconnect_message".localized)
                    }
                    .alert("Disconnect Google?", isPresented: $showDisconnectGoogleAlert) {
                        Button("button.cancel".localized, role: .cancel) { }
                        Button("Disconnect", role: .destructive) {
                            disconnectProvider(GoogleAuthProviderID, label: "Google")
                        }
                    } message: {
                        Text("Are you sure you want to disconnect Google? You can reconnect it anytime.")
                    }
                    .alert("Disconnect Apple?", isPresented: $showDisconnectAppleAlert) {
                        Button("button.cancel".localized, role: .cancel) { }
                        Button("Disconnect", role: .destructive) {
                            disconnectProvider("apple.com", label: "Apple")
                        }
                    } message: {
                        Text("Are you sure you want to disconnect Apple? You can reconnect it anytime.")
                    }
                    .alert("account.profile_picture.remove".localized, isPresented: $showDeletePhotoAlert) {
                        Button("button.cancel".localized, role: .cancel) { }
                        Button("account.profile_picture.remove_button".localized, role: .destructive) {
                            deleteProfilePicture()
                        }
                    } message: {
                        Text("account.profile_picture.remove.message".localized)
                    }
            }
            .fullScreenCover(isPresented: $showCameraPicker) {
                CameraImagePicker(isPresented: $showCameraPicker) { image in
                    profileImage = image
                    uploadProfilePicture(image: image)
                }
                .ignoresSafeArea()
            }
            .fullScreenCover(isPresented: $showDeleteAccountSheet) {
                UnifiedDeleteAccountSheetView(
                    providers: deleteReauthProviderChoices,
                    userEmail: emailAddress,
                    onAccountDeleted: {
                        showDeleteAccountSheet = false
                        dismiss()
                    },
                    onDismiss: {
                        showDeleteAccountSheet = false
                    }
                )
                .ignoresSafeArea()
                .presentationBackground(.clear)
                .persistentSystemOverlays(.hidden)
            }
            .neutralAlerts { host in
                host
                    .alert("account.error".localized, isPresented: Binding(
                        get: { deleteAccountError != nil },
                        set: { if !$0 { deleteAccountError = nil } }
                    )) {
                        Button("button.ok".localized, role: .cancel) {
                            deleteAccountError = nil
                        }
                    } message: {
                        Text(deleteAccountError ?? "")
                    }
            }
        }
    }

    private var profilePictureView: some View {
        VStack(spacing: 16) {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let profileImage {
                        Image(uiImage: profileImage)
                            .resizable()
                            .scaledToFill()
                    } else if let urlString = authManager.userProfile?.profilePictureURL,
                              let url = URL(string: urlString) {
                        AsyncImage(url: url) { image in
                            image
                                .resizable()
                                .scaledToFill()
                        } placeholder: {
                            ProgressView()
                        }
                    } else {
                        Image(systemName: "person.circle.fill")
                            .resizable()
                            .scaledToFit()
                            .foregroundColor(.secondary)
                    }
                }
                .frame(width: 100, height: 100)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.secondary, lineWidth: 2))

                Menu {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button {
                            showCameraPicker = true
                        } label: {
                            Label("account.profile_picture.source.camera".localized, systemImage: "camera")
                        }
                    }
                    Button {
                        DispatchQueue.main.async {
                            showPhotosLibraryPicker = true
                        }
                    } label: {
                        Label("account.profile_picture.source.photos".localized, systemImage: "photo.on.rectangle")
                    }
                    if hasProfilePicture {
                        Button(role: .destructive) {
                            showDeletePhotoAlert = true
                        } label: {
                            Label {
                                Text("account.profile_picture.remove".localized)
                            } icon: {
                                Image(systemName: "trash")
                                    .renderingMode(.original)
                                    .foregroundStyle(.red)
                            }
                        }
                        .tint(.red)
                    }
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color(.systemBackground))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.primary))
                        .overlay(Circle().stroke(Color(.systemBackground), lineWidth: 2))
                }
                .disabled(isLoading)
                .offset(x: 4, y: 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }

    @ViewBuilder
    private var nameSection: some View {
        Section {
            HStack {
                Text("account.name".localized)
                Spacer()
                Text(authManager.userProfile?.name ?? "account.name.not_set".localized)
                    .foregroundColor(.secondary)
            }

            if authManager.isAdmin {
                HStack {
                    Text("account.role".localized)
                    Spacer()
                    Text("account.role.admin".localized)
                        .foregroundColor(.orange)
                        .fontWeight(.semibold)
                }
            }
        } header: {
            Text("account.profile".localized)
        } footer: {
            Text("account.name.cannot_change".localized)
        }
    }

    @ViewBuilder
    private var accountInformationSection: some View {
        Section {
            if let email = authManager.user?.email {
                HStack {
                    Text("account.email".localized)
                    Spacer()
                    Text(email)
                        .foregroundColor(.secondary)
                }
                .contextMenu {
                    Button {
                        UIPasteboard.general.string = email
                    } label: {
                        Label("account.copy_email".localized, systemImage: "doc.on.doc")
                    }
                }
                .tint(.primary)
            }

            if let uid = authManager.user?.uid {
                HStack {
                    Text("account.user_id".localized)
                    Spacer()
                    Text(uid)
                        .foregroundColor(.secondary)
                        .font(.system(.body, design: .monospaced))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .contextMenu {
                    Button {
                        UIPasteboard.general.string = uid
                    } label: {
                        Label("account.copy_user_id".localized, systemImage: "doc.on.doc")
                    }
                }
                .tint(.primary)
            }

            if let createdAt = authManager.userProfile?.createdAt {
                accountCreatedRow(createdAt: createdAt)
            }

            let signUpMethods = authManager.userProfile?.signUpMethods ?? []
            if !signUpMethods.isEmpty {
                HStack(alignment: .top) {
                    Text("account.sign_up_method".localized)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        ForEach(Array(signUpMethods.enumerated()), id: \.offset) { _, method in
                            Text(method)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
        } header: {
            Text("account.information".localized)
        } footer: {
            Text("account.copy_hint".localized)
        }
    }

    @ViewBuilder
    private var resetPasswordSection: some View {
        if needsPasswordToDelete || authManager.user?.email != nil {
            Section {
                Button {
                    showResetPasswordAlert = true
                } label: {
                    Label("account.reset_password".localized, systemImage: "lock.rotation")
                }
                .disabled(isLoading)
            }
        }
    }

    @ViewBuilder
    private var actionsSection: some View {
        Section {
            Button {
                showLogoutAlert = true
            } label: {
                Label("account.log_out".localized, systemImage: "arrow.right.square")
                    .foregroundColor(.red)
            }
            .disabled(isLoading)
        } header: {
            Text("account.actions".localized)
        }
    }

    @ViewBuilder
    private var deleteAccountSection: some View {
        Section {
            deleteAccountButton
                .listRowInsets(EdgeInsets(top: 10, leading: 20, bottom: 10, trailing: 20))
                .listRowBackground(Color.clear)
        } header: {
            Text("account.delete_account".localized)
        }
    }

    @ViewBuilder
    private var loadingSection: some View {
        Section {
            HStack {
                Spacer()
                ProgressView()
                Spacer()
            }
        }
    }

    private func accountCreatedRow(createdAt: Date) -> some View {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .short
        let dateString = dateFormatter.string(from: createdAt)

        return HStack {
            Text("account.created".localized)
            Spacer()
            Text(createdAt, style: .date)
                .foregroundColor(.secondary)
        }
        .contextMenu {
            Button {
                UIPasteboard.general.string = dateString
            } label: {
                Label("account.copy_date".localized, systemImage: "doc.on.doc")
            }
        }
        .tint(.primary)
    }

    private var deleteAccountButton: some View {
        Button {
            var providerIDs = authManager.orderedLinkedProviderIDs
            if providerIDs.isEmpty {
                if isEmailPasswordConnected { providerIDs.append(EmailAuthProviderID) }
                if isGoogleConnected { providerIDs.append(GoogleAuthProviderID) }
                if isAppleConnected { providerIDs.append("apple.com") }
            }
            if providerIDs.isEmpty, let user = authManager.user {
                for p in user.providerData where p.providerID != "firebase" {
                    if !providerIDs.contains(p.providerID) {
                        providerIDs.append(p.providerID)
                    }
                }
            }
            if providerIDs.isEmpty, authManager.user?.email != nil {
                providerIDs.append(EmailAuthProviderID)
            }
            deleteReauthProviderChoices = providerIDs
            showDeleteAccountSheet = true
        } label: {
            Text("account.delete_account.trigger_button".localized)
                .foregroundStyle(.white)
                .fontWeight(.medium)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(.red.gradient)
                .clipShape(.rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .disabled(isDeletingAccount || isLoading)
        .opacity(isDeletingAccount || isLoading ? 0.45 : 1)
        .frame(maxWidth: .infinity)
    }

    private func runDeleteAccountReauth(providerID: String) {
        if providerID == EmailAuthProviderID {
            deleteReauthProviderChoices = [EmailAuthProviderID]
            deleteEmailPassword = ""
            showDeleteAccountSheet = true
            return
        }

        guard let presenter = AuthPresentationBridge.topViewController() else {
            deleteAccountError = "account.error".localized
            return
        }

        isDeletingAccount = true
        authManager.deleteAccountAfterReauth(
            providerID: providerID,
            presentingViewController: presenter
        ) { result in
            isDeletingAccount = false
            switch result {
            case .success:
                dismiss()
            case .failure(let error):
                deleteAccountError = authManager.errorMessage ?? error.localizedDescription
            }
        }
    }

    private func confirmEmailPasswordDelete() {
        guard let presenter = AuthPresentationBridge.topViewController() else {
            deleteAccountError = "account.error".localized
            return
        }

        let password = deleteEmailPassword
        deleteEmailPassword = ""
        isDeletingAccount = true
        authManager.deleteAccountAfterReauth(
            providerID: EmailAuthProviderID,
            password: password,
            presentingViewController: presenter
        ) { result in
            isDeletingAccount = false
            switch result {
            case .success:
                dismiss()
            case .failure(let error):
                deleteAccountError = authManager.errorMessage ?? error.localizedDescription
            }
        }
    }

    private func connectGoogle() {
        guard !isUpdatingProvider,
              let presenter = AuthPresentationBridge.topViewController() else { return }
        updatingProviderID = GoogleAuthProviderID
        providerActionMessage = nil
        authManager.linkGoogleAccount(presentingViewController: presenter) { result in
            updatingProviderID = nil
            handleProviderResult(result, success: "Google connected")
        }
    }

    private func connectApple() {
        guard !isUpdatingProvider,
              let presenter = AuthPresentationBridge.topViewController() else { return }
        updatingProviderID = "apple.com"
        providerActionMessage = nil
        authManager.linkAppleAccount(presentingViewController: presenter) { result in
            updatingProviderID = nil
            handleProviderResult(result, success: "Apple connected")
        }
    }

    private func requestDisconnectEmailPassword() {
        guard linkedProviderIDs.count > 1 else {
            showProviderError("account.email_password.disconnect_last_method".localized)
            return
        }
        showDisconnectEmailPasswordAlert = true
    }

    private func requestDisconnectGoogle() {
        guard linkedProviderIDs.count > 1 else {
            showProviderError("Connect another sign-in method before disconnecting Google.")
            return
        }
        showDisconnectGoogleAlert = true
    }

    private func requestDisconnectApple() {
        guard linkedProviderIDs.count > 1 else {
            showProviderError("Connect another sign-in method before disconnecting Apple.")
            return
        }
        showDisconnectAppleAlert = true
    }

    private func disconnectProvider(_ providerID: String, label: String) {
        guard !isUpdatingProvider else { return }
        updatingProviderID = providerID
        providerActionMessage = nil
        authManager.unlinkProvider(providerID) { result in
            updatingProviderID = nil
            handleProviderResult(result, success: "\(label) disconnected")
        }
    }

    private func handleProviderResult(_ result: Result<Void, Error>, success: String) {
        switch result {
        case .success:
            providerActionMessage = success
        case .failure(let error):
            let nsError = error as NSError
            if nsError.domain.contains("GIDSignIn"), nsError.code == -5 { return }
            if nsError.domain == ASAuthorizationError.errorDomain,
               nsError.code == ASAuthorizationError.canceled.rawValue { return }
            showProviderError(authManager.errorMessage ?? error.localizedDescription)
        }
    }

    private func showProviderError(_ message: String) {
        errorMessage = message
        showErrorAlert = true
    }

    private func copyToClipboard(_ value: String) {
        UIPasteboard.general.string = value
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        providerActionMessage = "Copied to clipboard"
    }

    private func sendPasswordResetEmail() {
        guard let email = authManager.user?.email else { return }
        authManager.sendPasswordReset(email: email) { result in
            switch result {
            case .success:
                successMessage = "account.reset_password.success".localized
                showSuccessAlert = true
            case .failure(let error):
                errorMessage = authManager.errorMessage ?? error.localizedDescription
                showErrorAlert = true
            }
        }
    }

    private func loadProfileImage() {
        guard let urlString = authManager.userProfile?.profilePictureURL,
              let url = URL(string: urlString) else {
            profileImage = nil
            return
        }

        URLSession.shared.dataTask(with: url) { data, _, _ in
            if let data, let image = UIImage(data: data) {
                DispatchQueue.main.async {
                    self.profileImage = image
                }
            }
        }.resume()
    }

    private func loadImage(from item: PhotosPickerItem) {
        item.loadTransferable(type: Data.self) { result in
            switch result {
            case .success(let data):
                if let data, let image = UIImage(data: data) {
                    DispatchQueue.main.async {
                        self.profileImage = image
                        self.uploadProfilePicture(image: image)
                    }
                }
            case .failure(let error):
                DispatchQueue.main.async {
                    self.errorMessage = String(format: "account.error.load_image".localized, error.localizedDescription)
                    self.showErrorAlert = true
                }
            }
        }
    }

    private func uploadProfilePicture(image: UIImage) {
        isLoading = true
        authManager.uploadProfilePicture(image: image) { result in
            isLoading = false
            switch result {
            case .success:
                successMessage = "account.profile_picture.updated".localized
                showSuccessAlert = true
            case .failure(let error):
                errorMessage = error.localizedDescription
                showErrorAlert = true
                profileImage = nil
            }
        }
    }

    private func deleteProfilePicture() {
        isLoading = true
        authManager.deleteProfilePicture { result in
            isLoading = false
            switch result {
            case .success:
                profileImage = nil
                successMessage = "account.profile_picture.removed".localized
                showSuccessAlert = true
            case .failure(let error):
                errorMessage = error.localizedDescription
                showErrorAlert = true
            }
        }
    }
}

// MARK: - Account settings presentation

private let sfAccountDividerInset: CGFloat = 56

private struct SFAccountSectionLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.leading, 4)
            .padding(.bottom, 10)
    }
}

private struct SFAccountGroupCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.systemBackground))
                .shadow(
                    color: Color.black.opacity(colorScheme == .dark ? 0.4 : 0.08),
                    radius: 14,
                    x: 0,
                    y: 6
                )
        )
        .overlay {
            if colorScheme == .dark {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            }
        }
    }
}

private struct SFAccountInsetDivider: View {
    var body: some View {
        Divider().padding(.leading, sfAccountDividerInset)
    }
}

private struct SFAccountInfoRow: View {
    let icon: String
    let title: String
    let value: String
    var iconTint: Color = .primary
    var valueColor: Color = .primary
    var trailingSystemName: String?
    var monospaced = false
    var copyTitle = "account.copy_value".localized
    var onCopy: (() -> Void)?

    @ViewBuilder
    var body: some View {
        if let onCopy {
            rowContent
                .contextMenu {
                    Button(action: onCopy) {
                        Label(copyTitle, systemImage: "doc.on.doc")
                    }
                }
                .tint(.primary)
                .accessibilityAction(named: Text(copyTitle), onCopy)
        } else {
            rowContent
        }
    }

    private var rowContent: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundStyle(iconTint)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(monospaced ? .system(.body, design: .monospaced).weight(.medium) : .body.weight(.medium))
                    .foregroundStyle(valueColor)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let trailingSystemName {
                Image(systemName: trailingSystemName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.primary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .contentShape(Rectangle())
    }
}

private struct SFAccountNavigationRow: View {
    let icon: String
    let title: String
    var subtitle: String?
    var iconTint: Color = .primary
    var titleColor: Color = .primary
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundStyle(iconTint)
                    .frame(width: 24, height: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(titleColor)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct SFAccountProviderRow: View {
    var iconSystemName: String?
    var iconAssetName: String?
    let title: String
    var subtitle: String?
    var iconTint: Color?
    let connected: Bool
    var disconnectable = true
    var isBusy = false
    var onConnect: (() -> Void)?
    var onDisconnect: (() -> Void)?

    var body: some View {
        HStack(spacing: 16) {
            Group {
                if let iconSystemName {
                    Image(systemName: iconSystemName)
                        .font(.system(size: 20))
                        .foregroundStyle(iconTint ?? .primary)
                } else if let iconAssetName {
                    Image(iconAssetName)
                        .resizable()
                        .scaledToFit()
                }
            }
            .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.medium))
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if isBusy {
                ProgressView()
                    .tint(.primary)
                    .controlSize(.small)
            } else if connected {
                if disconnectable, let onDisconnect {
                    Button("account.connected_accounts.disconnect".localized, action: onDisconnect)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.red)
                        .buttonStyle(.plain)
                }
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(Color.primary)
            } else {
                Button("account.connected_accounts.connect".localized) {
                    onConnect?()
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.primary)
                .buttonStyle(.plain)
                .disabled(onConnect == nil)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
    }
}

// MARK: - Add email/password sign-in

private struct AddEmailPasswordView: View {
    @ObservedObject var authManager: AuthManager
    @Environment(\.dismiss) private var dismiss

    let onLinked: () -> Void

    @State private var email: String
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var isLinking = false
    @State private var errorMessage: String?
    @FocusState private var focusedField: Field?

    private enum Field {
        case email, password, confirmPassword
    }

    init(authManager: AuthManager, onLinked: @escaping () -> Void) {
        self.authManager = authManager
        self.onLinked = onLinked
        _email = State(initialValue: authManager.user?.email ?? "")
    }

    private var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSubmit: Bool {
        !trimmedEmail.isEmpty
            && password.count >= 6
            && password == confirmPassword
            && !isLinking
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("account.email".localized, text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textContentType(.emailAddress)
                        .submitLabel(.next)
                        .focused($focusedField, equals: .email)
                        .onSubmit { focusedField = .password }

                    SecureField("auth.password".localized, text: $password)
                        .textContentType(.newPassword)
                        .submitLabel(.next)
                        .focused($focusedField, equals: .password)
                        .onSubmit { focusedField = .confirmPassword }

                    SecureField("auth.confirm_password".localized, text: $confirmPassword)
                        .textContentType(.newPassword)
                        .submitLabel(.done)
                        .focused($focusedField, equals: .confirmPassword)
                        .onSubmit(linkEmailPassword)
                } header: {
                    Text("account.email_password.section".localized)
                } footer: {
                    Text("account.email_password.footer".localized)
                }

                if !password.isEmpty, password.count < 6 {
                    Text("auth.error.password_length".localized)
                        .font(.footnote)
                        .foregroundStyle(.red)
                } else if !confirmPassword.isEmpty, password != confirmPassword {
                    Text("auth.error.passwords_not_match".localized)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
            .navigationTitle("account.email_password.navigation_title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .interactiveDismissDisabled(isLinking)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("button.cancel".localized) { dismiss() }
                        .disabled(isLinking)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        linkEmailPassword()
                    } label: {
                        if isLinking {
                            ProgressView()
                        } else {
                            Text("account.connected_accounts.connect".localized)
                        }
                    }
                    .disabled(!canSubmit)
                }
            }
            .onAppear {
                focusedField = trimmedEmail.isEmpty ? .email : .password
            }
        }
    }

    private func linkEmailPassword() {
        guard canSubmit else { return }
        focusedField = nil
        errorMessage = nil
        isLinking = true

        authManager.linkEmailPassword(email: trimmedEmail, password: password) { result in
            isLinking = false
            switch result {
            case .success:
                onLinked()
                dismiss()
            case .failure(let error):
                errorMessage = authManager.errorMessage ?? error.localizedDescription
            }
        }
    }
}

// MARK: - Camera (UIImagePickerController)

private struct CameraImagePicker: UIViewControllerRepresentable {
    @Binding var isPresented: Bool
    var onImage: (UIImage) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(isPresented: $isPresented, onImage: onImage)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        picker.allowsEditing = true
        picker.modalPresentationStyle = .fullScreen
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        @Binding var isPresented: Bool
        let onImage: (UIImage) -> Void

        init(isPresented: Binding<Bool>, onImage: @escaping (UIImage) -> Void) {
            _isPresented = isPresented
            self.onImage = onImage
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            isPresented = false
            let image = (info[.editedImage] as? UIImage) ?? (info[.originalImage] as? UIImage)
            if let image {
                onImage(image)
            }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            isPresented = false
        }
    }
}

fileprivate final class KeyboardObserver: ObservableObject {
    @Published var keyboardHeight: CGFloat = 0

    private var cancellables = Set<AnyCancellable>()

    init() {
        NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)
            .compactMap { notification in
                notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
            }
            .map(\.height)
            .sink { [weak self] height in
                withAnimation(.easeOut(duration: 0.25)) {
                    self?.keyboardHeight = height
                }
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)
            .sink { [weak self] _ in
                withAnimation(.easeOut(duration: 0.25)) {
                    self?.keyboardHeight = 0
                }
            }
            .store(in: &cancellables)
    }
}

fileprivate struct CustomAlertData: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

fileprivate struct UnifiedDeleteAccountSheetView: View {
    var providers: [String] = []
    let userEmail: String?
    let onAccountDeleted: () -> Void
    let onDismiss: () -> Void

    enum Step {
        case confirm
        case pickProvider
        case enterPassword
    }

    @ObservedObject private var authManager = AuthManager.shared
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var keyboard = KeyboardObserver()

    @State private var step: Step = .confirm
    @State private var animate = false
    @State private var countdownRemaining = 3
    @State private var password = ""
    @State private var isVerifying = false
    @State private var customAlert: CustomAlertData? = nil
    @FocusState private var isPasswordFieldFocused: Bool

    private var displayProviders: [String] {
        if !providers.isEmpty {
            return providers
        }
        var result = authManager.orderedLinkedProviderIDs
        if result.isEmpty {
            let linked = Set((authManager.user?.providerData ?? []).map(\.providerID)).subtracting(["firebase"])
            if linked.contains(GoogleAuthProviderID) { result.append(GoogleAuthProviderID) }
            if linked.contains("apple.com") { result.append("apple.com") }
            if linked.contains(EmailAuthProviderID) || (authManager.user?.email != nil && !authManager.user!.email!.isEmpty) {
                result.append(EmailAuthProviderID)
            }
        }
        if result.isEmpty {
            if authManager.user?.email != nil {
                result.append(EmailAuthProviderID)
            }
            result.append(GoogleAuthProviderID)
            result.append("apple.com")
        }
        return result
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Rectangle()
                .fill(.black.opacity(animate ? 0.4 : 0))
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    if customAlert != nil {
                        customAlert = nil
                    } else if !isVerifying {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                        dismissWithAnimation()
                    }
                }

            VStack(spacing: 16) {
                switch step {
                case .confirm:
                    confirmView
                case .pickProvider:
                    pickProviderView
                case .enterPassword:
                    enterPasswordView
                }
            }
            .padding(.top, 24)
            .padding(.horizontal, 20)
            .padding(.bottom, 22)
            .compositingGroup()
            .geometryGroup()
            .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 38, style: .continuous))
            .overlay {
                if colorScheme == .dark {
                    RoundedRectangle(cornerRadius: 38, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, keyboard.keyboardHeight > 0 ? (keyboard.keyboardHeight + 10) : 16)
            .offset(y: animate ? 0 : 350)
            .opacity(animate ? 1 : 0)
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: step)
            .animation(.easeOut(duration: 0.25), value: keyboard.keyboardHeight)

            if let alert = customAlert {
                ZStack {
                    Color.black.opacity(0.45)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture {
                            customAlert = nil
                        }

                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 38))
                            .foregroundStyle(.red)

                        Text(alert.title)
                            .font(.headline.bold())
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.primary)

                        Text(alert.message)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)

                        Button {
                            customAlert = nil
                        } label: {
                            Text("button.ok".localized)
                                .foregroundStyle(.white)
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.red.gradient)
                                .clipShape(.capsule)
                        }
                        .padding(.top, 4)
                    }
                    .padding(24)
                    .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .overlay {
                        if colorScheme == .dark {
                            RoundedRectangle(cornerRadius: 28, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                        }
                    }
                    .padding(.horizontal, 36)
                    .shadow(color: Color.black.opacity(0.2), radius: 20, x: 0, y: 10)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
                .transition(.opacity)
                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: customAlert != nil)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.85)) {
                animate = true
            }
            Task { @MainActor in
                countdownRemaining = 3
                for _ in 0..<3 {
                    try? await Task.sleep(for: .seconds(1))
                    countdownRemaining = max(0, countdownRemaining - 1)
                }
            }
        }
    }

    @ViewBuilder
    private var confirmView: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("account.delete_account.sheet_title".localized)
                .font(.title2.bold())

            Text("account.delete_account.message".localized)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 6)

        HStack(spacing: 8) {
            Button {
                dismissWithAnimation()
            } label: {
                Text("button.cancel".localized)
                    .foregroundStyle(Color.primary)
                    .fontWeight(.medium)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.gray.opacity(0.3))
                    .clipShape(.capsule)
            }

            Button {
                guard countdownRemaining == 0 else { return }
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    step = .pickProvider
                }
            } label: {
                Text(countdownRemaining > 0 ? "\("account.delete_account.confirm".localized) (\(countdownRemaining))" : "account.delete_account.confirm".localized)
                    .foregroundStyle(.white)
                    .fontWeight(.medium)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(countdownRemaining > 0 ? AnyShapeStyle(Color.gray.opacity(0.3)) : AnyShapeStyle(.red.gradient))
                    .clipShape(.capsule)
            }
            .disabled(countdownRemaining > 0)
        }
    }

    @ViewBuilder
    private var pickProviderView: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "shield.lefthalf.filled")
                .font(.system(size: 34))
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("account.delete_account.verify_title".localized)
                .font(.title2.bold())

            Text("account.delete_account.verify_message".localized)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }

        VStack(spacing: 10) {
            ForEach(displayProviders, id: \.self) { providerID in
                Button {
                    selectProvider(providerID)
                } label: {
                    HStack(spacing: 14) {
                        if providerID == GoogleAuthProviderID {
                            Image("GoogleG")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 22, height: 22)
                        } else if providerID == "apple.com" {
                            Image(systemName: "apple.logo")
                                .font(.system(size: 20))
                                .foregroundStyle(.primary)
                                .frame(width: 22, height: 22)
                        } else {
                            Image(systemName: "envelope.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(.primary)
                                .frame(width: 22, height: 22)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(AuthManager.displayTitle(forFirebaseProviderID: providerID))
                                .font(.body.weight(.medium))
                                .foregroundStyle(.primary)
                            if providerID == EmailAuthProviderID, let email = userEmail, !email.isEmpty {
                                Text(email)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(isVerifying)
            }
        }

        if isVerifying {
            HStack(spacing: 10) {
                ProgressView()
                    .tint(.primary)
                Text("account.delete_account.verify_title".localized)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }

        HStack(spacing: 8) {
            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    step = .confirm
                }
            } label: {
                Text("Back")
                    .foregroundStyle(Color.primary)
                    .fontWeight(.medium)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.gray.opacity(0.3))
                    .clipShape(.capsule)
            }
            .disabled(isVerifying)

            Button {
                dismissWithAnimation()
            } label: {
                Text("button.cancel".localized)
                    .foregroundStyle(Color.primary)
                    .fontWeight(.medium)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.gray.opacity(0.3))
                    .clipShape(.capsule)
            }
            .disabled(isVerifying)
        }
    }

    @ViewBuilder
    private var enterPasswordView: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 34))
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("account.delete_account.enter_password".localized)
                .font(.title2.bold())

            Text("Enter your password to verify your identity before deleting your account.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            SecureField("account.delete_account.enter_password".localized, text: $password)
                .textFieldStyle(.plain)
                .focused($isPasswordFieldFocused)
                .submitLabel(.done)
                .onSubmit {
                    submitPassword()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
                .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .disabled(isVerifying)
        }

        HStack(spacing: 8) {
            Button {
                isPasswordFieldFocused = false
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    password = ""
                    step = .pickProvider
                }
            } label: {
                Text("Back")
                    .foregroundStyle(Color.primary)
                    .fontWeight(.medium)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.gray.opacity(0.3))
                    .clipShape(.capsule)
            }
            .disabled(isVerifying)

            Button {
                submitPassword()
            } label: {
                if isVerifying {
                    ProgressView()
                        .tint(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.red.gradient)
                        .clipShape(.capsule)
                } else {
                    Text("account.delete_account.confirm".localized)
                        .foregroundStyle(.white)
                        .fontWeight(.medium)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(password.isEmpty ? AnyShapeStyle(Color.gray.opacity(0.3)) : AnyShapeStyle(.red.gradient))
                        .clipShape(.capsule)
                }
            }
            .disabled(password.isEmpty || isVerifying)
        }
    }

    private func selectProvider(_ providerID: String) {
        if providerID == EmailAuthProviderID {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                step = .enterPassword
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    isPasswordFieldFocused = true
                }
            }
            return
        }

        guard let presenter = AuthPresentationBridge.topViewController() else {
            customAlert = CustomAlertData(
                title: "Failed to verify your identity",
                message: "Unable to present verification. Please try again."
            )
            return
        }

        isVerifying = true
        AuthManager.shared.deleteAccountAfterReauth(
            providerID: providerID,
            presentingViewController: presenter
        ) { result in
            isVerifying = false
            switch result {
            case .success:
                dismissWithAnimation {
                    onAccountDeleted()
                }
            case .failure:
                step = .pickProvider
                customAlert = CustomAlertData(
                    title: "Failed to verify your identity",
                    message: "Verification was cancelled or could not be completed. Please try again."
                )
            }
        }
    }

    private func submitPassword() {
        guard !password.isEmpty, !isVerifying else { return }
        isVerifying = true
        isPasswordFieldFocused = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)

        guard let presenter = AuthPresentationBridge.topViewController() else {
            isVerifying = false
            customAlert = CustomAlertData(
                title: "Failed to verify your identity",
                message: "Unable to present verification. Please try again."
            )
            return
        }

        AuthManager.shared.deleteAccountAfterReauth(
            providerID: EmailAuthProviderID,
            password: password,
            presentingViewController: presenter
        ) { result in
            isVerifying = false
            switch result {
            case .success:
                dismissWithAnimation {
                    onAccountDeleted()
                }
            case .failure(let error):
                let errorMsg = AuthManager.shared.errorMessage ?? error.localizedDescription
                let userFriendlyMsg: String
                if errorMsg.localizedCaseInsensitiveContains("password") || errorMsg.localizedCaseInsensitiveContains("credential") || errorMsg.localizedCaseInsensitiveContains("invalid") {
                    userFriendlyMsg = "The password you entered is incorrect. Please try again."
                } else {
                    userFriendlyMsg = errorMsg
                }
                customAlert = CustomAlertData(
                    title: "Failed to verify your identity",
                    message: userFriendlyMsg
                )
            }
        }
    }

    private func dismissWithAnimation(completion: (() -> Void)? = nil) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.9)) {
            animate = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            onDismiss()
            completion?()
        }
    }
}
