//
//  LocationContributeSheet.swift
//  SF POPOS
//
//  In-app contribution form for locations missing photos.
//

import SwiftUI
import PhotosUI
import POPOSShared

struct LocationContributeSheet: View {
    let location: POPOSLocation
    let onDismiss: () -> Void
    let onSubmitted: () -> Void
    let onRequestSignIn: () -> Void

    @ObservedObject private var authManager = AuthManager.shared
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var selectedImages: [UIImage] = []
    @State private var hoursSchedule = POPOSWeeklyHoursSchedule.allClosed
    @State private var hoursEdited = false
    @State private var hoursBaselineReady = false
    @State private var selectedAmenities: Set<ContributionAmenityOption> = []
    @State private var about = ""
    @State private var isSubmitting = false
    @State private var submitError: String?
    @State private var showReviewSheet = false
    @State private var showHoursEditor = false
    @FocusState private var aboutFocused: Bool

    private let accent = Color("AccentColor")
    private let maxPhotos = PlaceContributionSubmission.Limits.maxPhotos

    private var isSignedIn: Bool {
        authManager.user != nil
    }

    private var currentAmenities: Set<ContributionAmenityOption> {
        ContributionAmenityOption.parseCatalogAmenities(
            LocationOverrides.resolved(location).amenities
        )
    }

    private var currentHoursText: String {
        LocationOverrides.effectiveHours(for: location)
    }

    private var currentAboutText: String {
        let resolved = LocationOverrides.resolved(location)
        return resolved.fullDescription ?? resolved.description
    }

    private var suggestedHoursText: String? {
        guard hoursEdited else { return nil }
        let serialized = hoursSchedule.serialize()
        return serialized == POPOSWeeklyHoursSchedule.parse(from: currentHoursText).serialize()
            ? nil
            : serialized
    }

    private var amenitiesChanged: Bool {
        selectedAmenities != currentAmenities
    }

    private var aboutChanged: Bool {
        let trimmed = about.trimmingCharacters(in: .whitespacesAndNewlines)
        let current = currentAboutText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed != current
    }

    private var hasChanges: Bool {
        !selectedImages.isEmpty || !selectedPhotoItems.isEmpty || hoursEdited || amenitiesChanged || aboutChanged
    }

    private var reviewDiffs: [ContributionReviewDiff] {
        var diffs: [ContributionReviewDiff] = []
        if !selectedImages.isEmpty {
            diffs.append(
                ContributionReviewDiff(
                    field: "contribute.review.field.photos".localized,
                    oldValue: "contribute.review.photos_none".localized,
                    newValue: "contribute.review.photos_new".localized(with: selectedImages.count)
                )
            )
        }
        if let hours = suggestedHoursText {
            diffs.append(
                ContributionReviewDiff(
                    field: "contribute.review.field.hours".localized,
                    oldValue: currentHoursText.isEmpty ? "—" : currentHoursText,
                    newValue: POPOSWeeklyHoursSchedule.parse(from: hours).compactSummary()
                )
            )
        }
        if amenitiesChanged {
            let oldLabels = currentAmenities.map(\.localizedTitle).sorted().joined(separator: ", ")
            let newLabels = selectedAmenities.map(\.localizedTitle).sorted().joined(separator: ", ")
            diffs.append(
                ContributionReviewDiff(
                    field: "contribute.review.field.amenities".localized,
                    oldValue: oldLabels.isEmpty ? "—" : oldLabels,
                    newValue: newLabels.isEmpty ? "—" : newLabels
                )
            )
        }
        if aboutChanged {
            diffs.append(
                ContributionReviewDiff(
                    field: "contribute.review.field.about".localized,
                    oldValue: currentAboutText.isEmpty ? "—" : currentAboutText,
                    newValue: about.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            )
        }
        return diffs
    }

    private var canOpenReview: Bool {
        isSignedIn && hasChanges && !isSubmitting
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    infoBanner

                    if !isSignedIn {
                        signInBanner
                    }

                    photosSection
                    hoursSection
                    amenitiesSection
                    aboutSection
                    privacyNotice
                    errorMessage

                    Button {
                        guard canOpenReview else {
                            if !isSignedIn { onRequestSignIn() }
                            return
                        }
                        showReviewSheet = true
                    } label: {
                        Text("contribute.review.open".localized)
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.roundedRectangle(radius: 16))
                    .tint(accent)
                    .disabled(!canOpenReview)
                }
                .padding(20)
            }
            .modifier(SoftHeaderScrollEdgeModifier())
            .background(Color(.systemGroupedBackground))
            .navigationTitle("contribute.title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if hasChanges {
                        Menu {
                            Text("Are you sure you want to discard these changes?")
                            Divider()
                            Button(role: .destructive) {
                                onDismiss()
                            } label: {
                                Label {
                                    Text("Discard")
                                } icon: {
                                    Image.redTrash
                                }
                            }
                            Button {
                                // Keep editing: menu closes and editing continues
                            } label: {
                                Label {
                                    Text("Keep editing")
                                } icon: {
                                    Image.whitePencil
                                }
                            }
                        } label: {
                            Text("button.cancel".localized)
                                .foregroundStyle(.white)
                        }
                        .tint(.white)
                        .disabled(isSubmitting)
                    } else {
                        Button {
                            onDismiss()
                        } label: {
                            Text("button.cancel".localized)
                                .foregroundStyle(.white)
                        }
                        .tint(.white)
                        .disabled(isSubmitting)
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("button.done".localized) { aboutFocused = false }
                }
            }
            .onAppear {
                hoursSchedule = POPOSWeeklyHoursSchedule.parse(from: currentHoursText)
                selectedAmenities = currentAmenities
                about = currentAboutText
                DispatchQueue.main.async {
                    hoursBaselineReady = true
                }
            }
            .onChange(of: selectedPhotoItems) { _, items in
                Task { await loadSelectedPhotos(from: items) }
            }
            .onChange(of: hoursSchedule) { _, _ in
                guard hoursBaselineReady else { return }
                hoursEdited = true
            }
        }
        .interactiveDismissDisabled(hasChanges)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $showReviewSheet) {
            ContributionReviewChangesSheet(
                title: "contribute.review.title".localized,
                message: "contribute.review.message".localized,
                confirmTitle: "contribute.review.submit".localized,
                diffs: reviewDiffs,
                isConfirming: isSubmitting,
                onConfirm: submit,
                onCancel: { showReviewSheet = false }
            )
        }
        .sheet(isPresented: $showHoursEditor) {
            AdminWeeklyHoursEditorView(schedule: $hoursSchedule) {
                hoursEdited = true
            }
        }
    }

    private var infoBanner: some View {
        Text("contribute.info_banner".localized)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var signInBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("contribute.sign_in.message".localized, systemImage: "person.crop.circle.badge.exclamationmark")
                .font(.subheadline)

            Button {
                onRequestSignIn()
            } label: {
                Text("contribute.sign_in.action".localized)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: 16))
            .tint(accent)
        }
        .padding(14)
        .background(accent.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var photosSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("contribute.photos.label".localized)

            if !selectedImages.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Array(selectedImages.enumerated()), id: \.offset) { index, image in
                            ZStack(alignment: .topTrailing) {
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 96, height: 96)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                                Button {
                                    removePhoto(at: index)
                                } label: {
                                    Image(systemName: "trash.circle.fill")
                                        .symbolRenderingMode(.palette)
                                        .foregroundStyle(.white, .black.opacity(0.55))
                                        .font(.system(size: 22))
                                }
                                .padding(4)
                                .disabled(isSubmitting)
                            }
                        }
                    }
                }
            }

            PhotosPicker(
                selection: $selectedPhotoItems,
                maxSelectionCount: max(maxPhotos - selectedImages.count, 0),
                matching: .images
            ) {
                Label(
                    "contribute.photos.add_up_to".localized(with: maxPhotos),
                    systemImage: "photo.badge.plus"
                )
                .font(.body.weight(.semibold))
                .foregroundStyle(accent)
            }
            .disabled(isSubmitting || selectedImages.count >= maxPhotos || !isSignedIn)
        }
    }

    private var hoursSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("contribute.hours.section".localized)

            Button {
                guard isSignedIn && !isSubmitting else {
                    if !isSignedIn { onRequestSignIn() }
                    return
                }
                showHoursEditor = true
            } label: {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(
                            hoursEdited
                                ? "contribute.hours.suggested".localized
                                : "contribute.hours.current".localized
                        )
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)

                        Text(
                            hoursSchedule.compactSummary().isEmpty
                                ? "contribute.hours.empty".localized
                                : hoursSchedule.compactSummary()
                        )
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 8)

                    Text("contribute.hours.edit".localized)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(accent)
                }
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(isSubmitting)
            .opacity(isSignedIn ? 1 : 0.55)
        }
    }

    private var amenitiesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("contribute.amenities.section".localized)

            VStack(spacing: 0) {
                ForEach(Array(ContributionAmenityOption.allCases.enumerated()), id: \.element.id) { index, option in
                    Toggle(isOn: Binding(
                        get: { selectedAmenities.contains(option) },
                        set: { isOn in
                            if isOn {
                                selectedAmenities.insert(option)
                            } else {
                                selectedAmenities.remove(option)
                            }
                        }
                    )) {
                        Label(option.localizedTitle, systemImage: option.systemImageName)
                            .font(.body)
                    }
                    .tint(accent)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .disabled(!isSignedIn || isSubmitting)

                    if index < ContributionAmenityOption.allCases.count - 1 {
                        Divider().padding(.leading, 52)
                    }
                }
            }
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("contribute.about.section".localized)

            TextField("contribute.about.placeholder".localized, text: $about, axis: .vertical)
                .lineLimit(4...10)
                .focused($aboutFocused)
                .padding(14)
                .frame(minHeight: 110, alignment: .topLeading)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .disabled(!isSignedIn || isSubmitting)
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .textCase(nil)
    }

    private var privacyNotice: some View {
        Label {
            Text("contribute.privacy_notice".localized)
        } icon: {
            Image(systemName: "lock")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var errorMessage: some View {
        if let submitError {
            Label(submitError, systemImage: "exclamationmark.circle.fill")
                .font(.footnote)
                .foregroundStyle(.red)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private func removePhoto(at index: Int) {
        guard selectedImages.indices.contains(index) else { return }
        selectedImages.remove(at: index)
        selectedPhotoItems = []
    }

    private func loadSelectedPhotos(from items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        var loaded: [UIImage] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                loaded.append(image)
            }
        }
        await MainActor.run {
            let remaining = maxPhotos - selectedImages.count
            selectedImages.append(contentsOf: loaded.prefix(remaining))
            selectedPhotoItems = []
        }
    }

    private func submit() {
        guard canOpenReview else { return }
        isSubmitting = true
        submitError = nil

        let amenitiesKeys = amenitiesChanged
            ? selectedAmenities.map(\.rawValue).sorted()
            : []
        let hours = suggestedHoursText
        let aboutText = aboutChanged ? about.trimmingCharacters(in: .whitespacesAndNewlines) : nil

        Task {
            do {
                try await PlaceContributionManager.shared.submitContribution(
                    location: location,
                    images: selectedImages,
                    suggestedHours: hours,
                    suggestedAmenities: amenitiesKeys,
                    about: aboutText
                )
                await MainActor.run {
                    isSubmitting = false
                    showReviewSheet = false
                    onSubmitted()
                }
            } catch {
                await MainActor.run {
                    isSubmitting = false
                    submitError = error.localizedDescription
                }
            }
        }
    }
}

private extension Image {
    static var redTrash: Image {
        let symbol = UIImage(systemName: "trash")?.withTintColor(.systemRed, renderingMode: .alwaysOriginal)
        return symbol.map { Image(uiImage: $0) } ?? Image(systemName: "trash")
    }

    static var whitePencil: Image {
        let symbol = UIImage(systemName: "pencil")?.withTintColor(.white, renderingMode: .alwaysOriginal)
        return symbol.map { Image(uiImage: $0) } ?? Image(systemName: "pencil")
    }
}
