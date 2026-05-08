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

    /// Full-width red bar label (sample app); falls back to sheet title if key missing.
    private var deleteAccountTriggerTitle: String {
        let key = "account.delete_account.trigger_button"
        let s = key.localized
        return s == key ? "account.delete_account.sheet_title".localized : s
    }
    
    @State private var isLoading = false
    @State private var showLogoutAlert = false
    @State private var showSuccessAlert = false
    @State private var successMessage = ""
    @State private var showErrorAlert = false
    @State private var errorMessage = ""
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var profileImage: UIImage?
    @State private var showCameraPicker = false
    /// Present library picker from outside the pencil `Menu` — `PhotosPicker` inside `Menu` does not present reliably.
    @State private var showPhotosLibraryPicker = false
    @State private var showDeletePhotoAlert = false
    
    private var hasProfilePicture: Bool {
        profileImage != nil || (authManager.userProfile?.profilePictureURL.map { !$0.isEmpty } ?? false)
    }
    @State private var deleteAccountSheetError: String?
    @State private var isDeletingAccount = false
    @State private var deleteOverlayDeleteTitle = ""
    @State private var deleteOverlayDeleteEnabled = false
    
    private var profilePictureView: some View {
        VStack(spacing: 16) {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let profileImage = profileImage {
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
                        // Let the menu dismiss first, then present PHPicker (same pattern as Apple dev forums).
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
                            Label("account.profile_picture.remove".localized, systemImage: "trash")
                                .symbolRenderingMode(.monochrome)
                                .foregroundStyle(.red)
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
            
            // Role (from Firestore users/{uid}.role — shown when admin)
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
            HStack {
                Text("account.email".localized)
                Spacer()
                Text(authManager.user?.email ?? "account.unknown".localized)
                    .foregroundColor(.secondary)
            }
            .contextMenu {
                if let email = authManager.user?.email {
                    Button(action: {
                        UIPasteboard.general.string = email
                    }) {
                        Label("account.copy_email".localized, systemImage: "doc.on.doc")
                    }
                }
            }
            
            HStack {
                Text("account.user_id".localized)
                Spacer()
                Text(authManager.user?.uid ?? "account.unknown".localized)
                    .foregroundColor(.secondary)
                    .font(.system(.body, design: .monospaced))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .contextMenu {
                if let uid = authManager.user?.uid {
                    Button(action: {
                        UIPasteboard.general.string = uid
                    }) {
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
            Button(action: {
                UIPasteboard.general.string = dateString
            }) {
                Label("account.copy_date".localized, systemImage: "doc.on.doc")
            }
        }
    }
    
    @ViewBuilder
    private var actionsSection: some View {
        Section {
            Button(action: {
                showLogoutAlert = true
            }) {
                Label("account.log_out".localized, systemImage: "arrow.right.square")
                    .foregroundColor(.red)
            }
            .disabled(isLoading)
        } header: {
            Text("account.actions".localized)
        }
    }

    /// Delete account trigger — separate section, matches sample red gradient bar button.
    @ViewBuilder
    private var deleteAccountSection: some View {
        Section {
            AnimatedDeleteButton(
                cornerRadius: AnimatedButtonCornerRadius(source: 30, destination: 45),
                customAction: nil,
                destructiveConfig: AnimatedDeleteDestructiveConfig(
                    deleteTitle: $deleteOverlayDeleteTitle,
                    deleteEnabled: $deleteOverlayDeleteEnabled,
                    actionBusy: $isDeletingAccount,
                    onDestructiveAction: { finish in
                        deleteAccountSheetError = nil
                        isDeletingAccount = true
                        authManager.deleteAccount { result in
                            isDeletingAccount = false
                            switch result {
                            case .success:
                                finish()
                                dismiss()
                            case .failure(let error):
                                deleteAccountSheetError = authManager.errorMessage ?? error.localizedDescription
                            }
                        }
                    },
                    onOverlayAppear: {
                        deleteAccountSheetError = nil
                    }
                ),
                content: {
                    DeleteAccountAnimatedOverlayContent(
                        sheetError: $deleteAccountSheetError,
                        isDeletingAccount: $isDeletingAccount
                    )
                },
                label: {
                    Text(deleteAccountTriggerTitle)
                        .foregroundStyle(.white)
                        .fontWeight(.medium)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(.red.gradient)
                },
                action: { _ in }
            )
            .disabled(isLoading)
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
    
    var body: some View {
        NavigationStack {
            Form {
                profilePictureView
                nameSection
                accountInformationSection
                actionsSection
                deleteAccountSection

                if isLoading {
                    loadingSection
                }
            }
            .photosPicker(isPresented: $showPhotosLibraryPicker, selection: $selectedPhoto, matching: .images)
            .navigationTitle("account.title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                loadProfileImage()
            }
            .onChange(of: selectedPhoto) { oldValue, newValue in
                if let newValue = newValue {
                    loadImage(from: newValue)
                }
            }
            .onChange(of: authManager.userProfile?.profilePictureURL) { oldValue, newValue in
                loadProfileImage()
            }
            .alert("account.log_out".localized, isPresented: $showLogoutAlert) {
                Button("button.cancel".localized, role: .cancel) { }
                Button("account.log_out".localized, role: .destructive) {
                    Task { @MainActor in
                        authManager.signOut()
                        dismiss()
                    }
                }
            } message: {
                Text("account.log_out.message".localized)
            }
            .onChange(of: authManager.isAuthenticated) { oldValue, newValue in
                // Dismiss account view if user logs out
                if oldValue == true && newValue == false {
                    Task { @MainActor in
                        dismiss()
                    }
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
        }
    }
    
    private func loadProfileImage() {
        guard let urlString = authManager.userProfile?.profilePictureURL,
              let url = URL(string: urlString) else {
            profileImage = nil
            return
        }
        
        URLSession.shared.dataTask(with: url) { data, response, error in
            if let data = data, let image = UIImage(data: data) {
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
                if let data = data, let image = UIImage(data: data) {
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
                // Reset image on error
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

// MARK: - Delete account overlay copy (countdown runs in AnimatedDeleteButton via bindings)

private struct DeleteAccountAnimatedOverlayContent: View {
    @Binding var sheetError: String?
    @Binding var isDeletingAccount: Bool

    private static let sheetTitleKey = "account.delete_account.sheet_title"

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Image(systemName: "exclamationmark.circle")
                .font(.largeTitle)
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(resolvedSheetTitle)
                .font(.title2.bold())

            Text("account.delete_account.message".localized)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if isDeletingAccount {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("account.delete_account.deleting".localized)
                }
            }

            if let err = sheetError, !err.isEmpty {
                Text(err)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
        .padding(.bottom, 10)
    }

    private var resolvedSheetTitle: String {
        let s = Self.sheetTitleKey.localized
        return s == Self.sheetTitleKey ? "Delete account?" : s
    }
}
