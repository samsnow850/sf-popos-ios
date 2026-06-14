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

struct AccountView: View {
    @ObservedObject var authManager = AuthManager.shared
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

    @State private var showDeleteReauthMethodPicker = false
    @State private var deleteReauthProviderChoices: [String] = []
    @State private var showDeleteEmailPasswordPrompt = false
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

    var body: some View {
        NavigationStack {
            Form {
                profilePictureView
                nameSection
                accountInformationSection
                resetPasswordSection
                actionsSection
                deleteAccountSection

                if isLoading || isDeletingAccount {
                    loadingSection
                }
            }
            .photosPicker(isPresented: $showPhotosLibraryPicker, selection: $selectedPhoto, matching: .images)
            .navigationTitle("account.title".localized)
            .navigationBarTitleDisplayMode(.large)
            .onAppear {
                loadProfileImage()
            }
            .onChange(of: selectedPhoto) { _, newValue in
                if let newValue {
                    loadImage(from: newValue)
                }
            }
            .onChange(of: authManager.userProfile?.profilePictureURL) { _, _ in
                loadProfileImage()
            }
            .alert("account.log_out".localized, isPresented: $showLogoutAlert) {
                Button("button.cancel".localized, role: .cancel) { }
                Button("account.log_out".localized, role: .destructive) {
                    authManager.signOut()
                    dismiss()
                }
            } message: {
                Text("account.log_out.message".localized)
            }
            .alert("account.reset_password".localized, isPresented: $showResetPasswordAlert) {
                Button("button.cancel".localized, role: .cancel) { }
                Button("account.reset_password.send_email".localized) {
                    sendPasswordResetEmail()
                }
            } message: {
                if let email = authManager.user?.email {
                    Text(String(format: "account.reset_password.message".localized, email))
                }
            }
            .onChange(of: authManager.isAuthenticated) { oldValue, newValue in
                if oldValue == true && newValue == false {
                    dismiss()
                }
            }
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
            .alert("account.profile_picture.remove".localized, isPresented: $showDeletePhotoAlert) {
                Button("button.cancel".localized, role: .cancel) { }
                Button("account.profile_picture.remove_button".localized, role: .destructive) {
                    deleteProfilePicture()
                }
            } message: {
                Text("account.profile_picture.remove.message".localized)
            }
            .fullScreenCover(isPresented: $showCameraPicker) {
                CameraImagePicker(isPresented: $showCameraPicker) { image in
                    profileImage = image
                    uploadProfilePicture(image: image)
                }
                .ignoresSafeArea()
            }
            .confirmationDialog(
                "account.delete_account.verify_title".localized,
                isPresented: $showDeleteReauthMethodPicker,
                titleVisibility: .visible
            ) {
                ForEach(deleteReauthProviderChoices, id: \.self) { providerID in
                    Button(AuthManager.displayTitle(forFirebaseProviderID: providerID)) {
                        runDeleteAccountReauth(providerID: providerID)
                    }
                }
                Button("button.cancel".localized, role: .cancel) {}
            } message: {
                Text("account.delete_account.verify_message".localized)
            }
            .alert("account.delete_account.verify_title".localized, isPresented: $showDeleteEmailPasswordPrompt) {
                SecureField("account.delete_account.enter_password".localized, text: $deleteEmailPassword)
                Button("button.cancel".localized, role: .cancel) {
                    deleteEmailPassword = ""
                }
                Button("account.delete_account.confirm".localized, role: .destructive) {
                    confirmEmailPasswordDelete()
                }
            } message: {
                Text("account.delete_account.enter_password".localized)
            }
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
                                    .foregroundStyle(.red)
                            }
                        }
                    }
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.accentColor))
                        .overlay(Circle().stroke(Color(.systemBackground), lineWidth: 2))
                }
                .disabled(isLoading)
                .offset(x: 4, y: 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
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
    }

    private var deleteAccountButton: some View {
        AnimatedDeleteButton(
            cornerRadius: AnimatedButtonCornerRadius(source: 12, destination: 22),
            destructiveHoldSeconds: 3,
            customAction: CustomAction(
                title: "account.delete_account".localized,
                background: .red,
                foreground: .white
            )
        ) {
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
        } label: {
            Text("account.delete_account.trigger_button".localized)
                .foregroundStyle(.white)
                .fontWeight(.medium)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(.red.gradient)
        } action: { confirmedDelete in
            guard confirmedDelete else { return }
            let providerIDs = authManager.orderedLinkedProviderIDs
            if providerIDs.count > 1 {
                deleteReauthProviderChoices = providerIDs
                showDeleteReauthMethodPicker = true
                return
            }
            if let onlyProviderID = providerIDs.first {
                runDeleteAccountReauth(providerID: onlyProviderID)
            } else {
                deleteAccountError = "account.delete_account.no_providers".localized
            }
        }
        .disabled(isDeletingAccount || isLoading)
        .opacity(isDeletingAccount || isLoading ? 0.45 : 1)
        .frame(maxWidth: .infinity)
    }

    private func runDeleteAccountReauth(providerID: String) {
        if providerID == EmailAuthProviderID {
            deleteEmailPassword = ""
            showDeleteEmailPasswordPrompt = true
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
