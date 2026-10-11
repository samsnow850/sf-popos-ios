//
//  AdminPlaceEditorView.swift
//  SF POPOS
//

import SwiftUI
import PhotosUI
import UIKit
import POPOSShared

struct AdminPlaceEditorView: View {
    let locationName: String

    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    @ObservedObject private var imageMetadata = POPOSImageMetadataService.shared
    @Environment(\.dismiss) private var dismiss

    @State private var displayName = ""
    @State private var address = ""
    @State private var descriptionText = ""
    @State private var type = ""
    @State private var amenities = ""
    @State private var accessNotes = ""
    @State private var discoveryTags: Set<POPOSDiscoveryTag> = []
    @State private var latitudeText = ""
    @State private var longitudeText = ""
    @State private var closedMessage = ""
    @State private var isHidden = false
    @State private var isPermanentlyClosed = false
    @State private var weeklyHoursSchedule = POPOSWeeklyHoursSchedule.allClosed
    @State private var showWeeklyHoursEditor = false
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var photoPendingDelete: String?
    @State private var photoPendingReplace: String?
    @State private var replacePickerItem: PhotosPickerItem?
    @State private var showResetConfirm = false
    @State private var actionInProgress = false
    @State private var actionMessage: String?
    @State private var showActionAlert = false
    @State private var uploadProgress: Double = 0
    @State private var isUploading = false

    private var bundled: POPOSLocation? {
        LocationDataManager.shared.allLocations.first { $0.name == locationName }
    }

    private var location: POPOSLocation? {
        _ = overrideManager.lastUpdated
        return bundled.map { LocationOverrides.resolved($0) }
    }

    var body: some View {
        Group {
            if let location, let bundled {
                editorList(location: location, bundled: bundled)
            } else {
                ContentUnavailableView {
                    Label("admin.places.empty".localized, systemImage: "mappin.slash")
                }
            }
        }
        .navigationTitle("admin.place.editor.title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .hideTabBarWhenVisible()
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("admin.place.save".localized) {
                    saveInfo()
                }
                .fontWeight(.semibold)
                .disabled(actionInProgress || bundled == nil)
            }
        }
        .onAppear { loadFields() }
        .sheet(isPresented: $showWeeklyHoursEditor) {
            AdminWeeklyHoursEditorView(schedule: $weeklyHoursSchedule) {
                publishHours()
            }
        }
        .onChange(of: selectedPhotoItems) { _, items in
            guard !items.isEmpty else { return }
            Task { await addPhotos(from: items) }
        }
        .onChange(of: replacePickerItem) { _, item in
            guard let item else { return }
            Task { await replaceSelectedPhoto(from: item) }
        }
        .neutralAlerts { host in
            host
                .confirmationDialog(
                    "admin.place.delete_photo".localized,
                    isPresented: Binding(
                        get: { photoPendingDelete != nil },
                        set: { if !$0 { photoPendingDelete = nil } }
                    ),
                    titleVisibility: .visible
                ) {
                    Button("admin.place.delete_photo".localized, role: .destructive) {
                        if let path = photoPendingDelete {
                            Task { await deletePhoto(path) }
                        }
                        photoPendingDelete = nil
                    }
                    Button("button.cancel".localized, role: .cancel) {
                        photoPendingDelete = nil
                    }
                } message: {
                    Text("admin.place.delete_photo_confirm".localized)
                }
                .confirmationDialog(
                    "admin.place.reset_confirm_title".localized,
                    isPresented: $showResetConfirm,
                    titleVisibility: .visible
                ) {
                    Button("admin.place.reset".localized, role: .destructive) {
                        resetOverrides()
                    }
                    Button("button.cancel".localized, role: .cancel) { }
                } message: {
                    Text("admin.place.reset_confirm_message".localized)
                }
                .alert(actionMessage ?? "", isPresented: $showActionAlert) {
                    Button("button.ok".localized, role: .cancel) { }
                }
        }
        .poposProgressAlert(
            config: POPOSProgressAlertConfiguration(
                title: "admin.place.uploading".localized,
                message: "admin.place.uploading".localized
            ),
            isPresented: $isUploading,
            progress: $uploadProgress
        ) {
            Button("button.cancel".localized, role: .cancel) { }
        }
        .disabled(actionInProgress)
    }

    @ViewBuilder
    private func editorList(location: POPOSLocation, bundled: POPOSLocation) -> some View {
        List {
            visibilitySection
            statusSection
            hoursSection(location: location, bundled: bundled)
            infoSection(bundled: bundled)
            discoverySection
            photosSection(location: location)
            resetSection
        }
        .listStyle(.insetGrouped)
    }

    private var visibilitySection: some View {
        Section {
            Toggle("admin.place.visible_in_app".localized, isOn: Binding(
                get: { !isHidden },
                set: { newValue in
                    isHidden = !newValue
                    setHidden(!newValue)
                }
            ))
        } header: {
            Text("admin.place.section.visibility".localized)
        } footer: {
            Text("admin.place.visible_footer".localized)
        }
    }

    private var statusSection: some View {
        Section {
            Toggle("admin.place.permanently_closed".localized, isOn: Binding(
                get: { isPermanentlyClosed },
                set: { newValue in
                    isPermanentlyClosed = newValue
                    setClosed(newValue)
                }
            ))
            if isPermanentlyClosed {
                TextField("admin.place.closed_message".localized, text: $closedMessage, axis: .vertical)
                    .lineLimit(2...4)
            }
        } header: {
            Text("admin.place.section.closed".localized)
        }
    }

    private func hoursSection(location: POPOSLocation, bundled: POPOSLocation) -> some View {
        Section {
            Text(LocationOverrides.effectiveHours(for: location))
                .font(.subheadline)
            Button {
                weeklyHoursSchedule = POPOSWeeklyHoursSchedule.parse(
                    from: LocationOverrides.effectiveHours(for: location)
                )
                showWeeklyHoursEditor = true
            } label: {
                Label("admin.place.edit_hours".localized, systemImage: "clock")
            }
            if LocationOverrides.override(for: locationName)?.hasHoursOverride == true {
                Button("admin.place.reset_hours".localized, role: .destructive) {
                    restoreHours()
                }
            }
        } header: {
            Text("admin.place.section.hours".localized)
        } footer: {
            Text("admin.place.bundled_name".localized + ": " + bundled.name)
        }
    }

    private func infoSection(bundled: POPOSLocation) -> some View {
        Section {
            LabeledContent("admin.place.display_name".localized) {
                TextField(bundled.name, text: $displayName)
                    .multilineTextAlignment(.trailing)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("admin.place.address".localized)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(bundled.address, text: $address, axis: .vertical)
                    .lineLimit(2...4)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("admin.place.description".localized)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(bundled.description, text: $descriptionText, axis: .vertical)
                    .lineLimit(3...8)
            }
            LabeledContent("admin.place.type".localized) {
                TextField(bundled.type ?? "", text: $type)
                    .multilineTextAlignment(.trailing)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("admin.place.amenities".localized)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(bundled.amenities ?? "", text: $amenities, axis: .vertical)
                    .lineLimit(1...3)
            }
            LabeledContent("admin.place.latitude".localized) {
                TextField(bundledLatitudeText(bundled), text: $latitudeText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
            }
            LabeledContent("admin.place.longitude".localized) {
                TextField(bundledLongitudeText(bundled), text: $longitudeText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
            }
        } header: {
            Text("admin.place.section.info".localized)
        }
    }

    private var discoverySection: some View {
        Section {
            TextField("Access notes (lobby, elevator, entrance)", text: $accessNotes, axis: .vertical).lineLimit(2...5)
            ForEach(POPOSDiscoveryTag.allCases, id: \.self) { tag in
                Toggle(tag.rawValue.replacingOccurrences(of: "([a-z])([A-Z])", with: "$1 $2", options: .regularExpression).capitalized, isOn: Binding(
                    get: { discoveryTags.contains(tag) },
                    set: { if $0 { discoveryTags.insert(tag) } else { discoveryTags.remove(tag) } }
                ))
            }
            Button { markVerified() } label: { Label("Mark information verified now", systemImage: "checkmark.seal") }
        } header: {
            Text("Discovery & trust")
        } footer: {
            Text("Quiet, accessibility, and special access details should be curated here instead of inferred from descriptions.")
        }
    }

    private func photosSection(location: POPOSLocation) -> some View {
        Section {
            let requests = adminPhotoRequests(for: location)
            if requests.isEmpty {
                Text("admin.place.no_photos".localized)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(requests, id: \.cacheKey) { request in
                            photoCard(request)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            let underReview = LocationOverrides.override(for: locationName)?.photosUnderReview == true
            if underReview {
                Label("photos.review.notice".localized, systemImage: "exclamationmark.triangle")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Button {
                actionInProgress = true
                overrideManager.applyOverride(locationName: locationName, photosUnderReview: !underReview) { result in
                    finish(result, success: "admin.place.saved".localized)
                }
            } label: {
                Label(
                    (underReview ? "photos.review.remove" : "photos.review.mark").localized,
                    systemImage: underReview ? "checkmark.circle" : "exclamationmark.triangle"
                )
            }

            PhotosPicker(
                selection: $selectedPhotoItems,
                maxSelectionCount: 8,
                matching: .images
            ) {
                Label("admin.place.add_photos".localized, systemImage: "plus")
            }

            if LocationOverrides.shouldSuppressImages(for: location) {
                Button("admin.place.show_photos".localized) {
                    setSuppressImages(false)
                }
            } else {
                Button("admin.place.hide_photos".localized, role: .destructive) {
                    setSuppressImages(true)
                }
            }
        } header: {
            Text("admin.place.section.photos".localized)
        }
    }

    private func photoCard(_ request: POPOSImageRequest) -> some View {
        VStack(spacing: 8) {
            POPOSPhotoView(
                request: request,
                placeholderIconSize: 18,
                showsPlaceholderSubtitle: false
            )
            .frame(width: 120, height: 90)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            if let path = request.storagePath {
                HStack(spacing: 12) {
                    PhotosPicker(
                        selection: Binding(
                            get: { photoPendingReplace == path ? replacePickerItem : nil },
                            set: { newValue in
                                photoPendingReplace = path
                                replacePickerItem = newValue
                            }
                        ),
                        matching: .images
                    ) {
                        Text("admin.place.replace_photo".localized)
                            .font(.caption)
                    }
                    Button("admin.place.delete_photo".localized, role: .destructive) {
                        photoPendingDelete = path
                    }
                    .font(.caption)
                }
            }
        }
    }

    private var resetSection: some View {
        Section {
            Button("admin.place.reset".localized, role: .destructive) {
                showResetConfirm = true
            }
        }
    }

    private func adminPhotoRequests(for location: POPOSLocation) -> [POPOSImageRequest] {
        _ = imageMetadata.catalog.fetchedAt
        if let set = POPOSImageCatalogStore.imageSet(for: location), set.hasImages {
            return set.allStoragePaths.map { path in
                POPOSImageRequest(
                    storagePath: path,
                    bundledImageName: nil,
                    role: .mapThumbnail,
                    imageVersion: set.imageVersion
                )
            }
        }
        return location.getAllImagePaths().map {
            POPOSImageRequest(storagePath: nil, bundledImageName: $0, role: .mapThumbnail)
        }
    }

    private func loadFields() {
        guard let bundled else { return }
        let resolved = LocationOverrides.resolved(bundled)
        let override = LocationOverrides.override(for: locationName)
        displayName = override?.nameOverride ?? bundled.name
        address = resolved.address
        descriptionText = resolved.description
        type = resolved.type ?? ""
        amenities = resolved.amenities ?? ""
        accessNotes = override?.accessNotesOverride ?? ""
        discoveryTags = POPOSDiscoveryEngine.tags(for: bundled)
        latitudeText = resolved.latitude.map { String($0) } ?? ""
        longitudeText = resolved.longitude.map { String($0) } ?? ""
        closedMessage = override?.closedMessage ?? ""
        isHidden = override?.hidden ?? false
        isPermanentlyClosed = LocationOverrides.isPermanentlyClosed(bundled)
        weeklyHoursSchedule = POPOSWeeklyHoursSchedule.parse(
            from: LocationOverrides.effectiveHours(for: resolved)
        )
    }

    private func bundledLatitudeText(_ bundled: POPOSLocation) -> String {
        bundled.latitude.map { String($0) } ?? ""
    }

    private func bundledLongitudeText(_ bundled: POPOSLocation) -> String {
        bundled.longitude.map { String($0) } ?? ""
    }

    private func saveInfo() {
        guard let bundled else { return }
        actionInProgress = true
        let latitude = Double(latitudeText.replacingOccurrences(of: ",", with: "."))
        let longitude = Double(longitudeText.replacingOccurrences(of: ",", with: "."))
        overrideManager.applyOverride(
            locationName: locationName,
            permanentlyClosed: isPermanentlyClosed,
            closedMessage: closedMessage,
            hidden: isHidden,
            nameOverride: displayName,
            clearNameOverride: displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || displayName.trimmingCharacters(in: .whitespacesAndNewlines) == bundled.name,
            addressOverride: address,
            clearAddressOverride: address.trimmingCharacters(in: .whitespacesAndNewlines) == bundled.address,
            descriptionOverride: descriptionText,
            clearDescriptionOverride: descriptionText.trimmingCharacters(in: .whitespacesAndNewlines) == bundled.description,
            typeOverride: type,
            clearTypeOverride: type.trimmingCharacters(in: .whitespacesAndNewlines) == (bundled.type ?? ""),
            amenitiesOverride: amenities,
            clearAmenitiesOverride: amenities.trimmingCharacters(in: .whitespacesAndNewlines) == (bundled.amenities ?? ""),
            latitudeOverride: latitude,
            clearLatitudeOverride: latitude == nil || latitude == bundled.latitude,
            longitudeOverride: longitude,
            clearLongitudeOverride: longitude == nil || longitude == bundled.longitude,
            discoveryTags: discoveryTags,
            accessNotesOverride: accessNotes,
            clearAccessNotesOverride: accessNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        ) { result in
            finish(result, success: "admin.place.saved".localized)
        }
    }

    private func markVerified() {
        actionInProgress = true
        overrideManager.applyOverride(locationName: locationName, lastVerifiedAt: Date(), verificationSource: .admin) { result in
            finish(result, success: "Information marked verified.")
        }
    }

    private func setHidden(_ hidden: Bool) {
        overrideManager.applyOverride(locationName: locationName, hidden: hidden) { result in
            if case .failure(let error) = result {
                DispatchQueue.main.async {
                    actionMessage = error.localizedDescription
                    showActionAlert = true
                    loadFields()
                }
            }
        }
    }

    private func setClosed(_ closed: Bool) {
        overrideManager.applyOverride(
            locationName: locationName,
            permanentlyClosed: closed,
            closedMessage: closedMessage
        ) { result in
            if case .failure(let error) = result {
                DispatchQueue.main.async {
                    actionMessage = error.localizedDescription
                    showActionAlert = true
                    loadFields()
                }
            }
        }
    }

    private func publishHours() {
        let serialized = weeklyHoursSchedule.serialize()
        overrideManager.applyOverride(locationName: locationName, hoursOverride: serialized) { result in
            finish(result, success: "admin.place.saved".localized)
        }
    }

    private func restoreHours() {
        overrideManager.removeOverrideField(
            locationName: locationName,
            removeHoursOverride: true
        ) { result in
            finish(result, success: "admin.place.saved".localized)
        }
    }

    private func setSuppressImages(_ suppress: Bool) {
        overrideManager.applyOverride(locationName: locationName, suppressImages: suppress) { result in
            finish(result, success: "admin.place.saved".localized)
        }
    }

    private func resetOverrides() {
        overrideManager.clearAllOverrides(locationName: locationName) { result in
            finish(result, success: "admin.place.saved".localized)
        }
    }

    private func addPhotos(from items: [PhotosPickerItem]) async {
        let images = await loadImages(from: items)
        selectedPhotoItems = []
        guard !images.isEmpty, let location else { return }
        isUploading = true
        uploadProgress = 0.15
        actionInProgress = true
        do {
            try await AdminPOPOSPhotoService.shared.uploadPhotos(images, for: location)
            uploadProgress = 1
            actionMessage = "admin.place.saved".localized
            showActionAlert = true
        } catch {
            actionMessage = error.localizedDescription
            showActionAlert = true
        }
        isUploading = false
        actionInProgress = false
    }

    private func replaceSelectedPhoto(from item: PhotosPickerItem) async {
        let images = await loadImages(from: [item])
        replacePickerItem = nil
        guard let image = images.first,
              let path = photoPendingReplace,
              let location else {
            photoPendingReplace = nil
            return
        }
        photoPendingReplace = nil
        isUploading = true
        uploadProgress = 0.2
        actionInProgress = true
        do {
            try await AdminPOPOSPhotoService.shared.replacePhoto(storagePath: path, with: image, for: location)
            uploadProgress = 1
            actionMessage = "admin.place.saved".localized
            showActionAlert = true
        } catch {
            actionMessage = error.localizedDescription
            showActionAlert = true
        }
        isUploading = false
        actionInProgress = false
    }

    private func deletePhoto(_ path: String) async {
        guard let location else { return }
        actionInProgress = true
        do {
            try await AdminPOPOSPhotoService.shared.deletePhoto(storagePath: path, for: location)
            actionMessage = "admin.place.saved".localized
            showActionAlert = true
        } catch {
            actionMessage = error.localizedDescription
            showActionAlert = true
        }
        actionInProgress = false
    }

    private func loadImages(from items: [PhotosPickerItem]) async -> [UIImage] {
        var images: [UIImage] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                images.append(image)
            }
        }
        return images
    }

    private func finish(_ result: Result<Void, Error>, success: String) {
        DispatchQueue.main.async {
            actionInProgress = false
            switch result {
            case .success:
                actionMessage = success
                showActionAlert = true
                loadFields()
            case .failure(let error):
                actionMessage = error.localizedDescription
                showActionAlert = true
            }
        }
    }
}
