//
//  PlaceContributionDetailView.swift
//  SF POPOS
//

import SwiftUI
import FirebaseFirestore
import POPOSShared

private struct ContributionPhotoItem: Identifiable {
    var id: String { path }
    let path: String
    let image: UIImage
}

struct PlaceContributionDetailView: View {
    let contributionId: String

    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    @State private var relatedReportID: String?
    @State private var contribution: PlaceContributionSubmission?
    @State private var photoItems: [ContributionPhotoItem] = []
    @State private var selectedPaths: Set<String> = []
    @State private var isLoading = true
    @State private var loadError: String?
    @State private var adminNotes = ""
    @State private var actionInProgress = false
    @State private var actionMessage: String?
    @State private var showActionAlert = false
    @State private var userProfile: UserProfile?
    @State private var contributorSubmissionCount = 0
    @State private var contributorContributions: [PlaceContributionSubmission] = []
    @State private var showContributorContributionsSheet = false
    @State private var weeklyHoursSchedule = POPOSWeeklyHoursSchedule.allClosed
    @State private var showWeeklyHoursEditor = false
    @State private var hoursEditorMode: HoursEditorMode = .approveHoursOnly
    @State private var lightboxIndex: Int?

    private enum HoursEditorMode {
        case approveHoursOnly
        case approveAll
    }

    private var bundledLocation: POPOSLocation? {
        guard let contribution else { return nil }
        return LocationDataManager.shared.allLocations.first { $0.name == contribution.locationName }
    }

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }

    private var hasSuggestedHours: Bool {
        !(contribution?.suggestedHours?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    private var hasAbout: Bool {
        !(contribution?.about?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    private var hasSuggestedAmenities: Bool {
        !(contribution?.suggestedAmenities.isEmpty ?? true)
    }

    var body: some View {
        Group {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let loadError {
                ContentUnavailableView {
                    Label("contribute.admin.list.error".localized, systemImage: "exclamationmark.triangle")
                } description: {
                    Text(loadError)
                } actions: {
                    Button("button.retry".localized) { loadContribution() }
                }
            } else if let contribution {
                List {
                    summarySection(contribution)
                    contentSection(contribution)
                    if !photoItems.isEmpty {
                        photosSection(contribution)
                    }
                    contributorProfileSection(contribution)
                    deviceSection(contribution)
                    adminNotesSection
                    if contribution.status == .pending {
                        actionsSection(contribution)
                    }
                    statusSection(contribution)
                }
                .listStyle(.insetGrouped)
            }
        }
        .tint(.primary)
        .navigationTitle("contribute.admin.detail.title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .hideTabBarWhenVisible()
        .toolbar(.hidden, for: .tabBar)
        .confirmationDialog("Delete contribution record?", isPresented: $confirmDelete, titleVisibility: .visible) {
            if let contribution {
                Button("Delete Contribution", role: .destructive) {
                    Task { await removeContribution(contribution) }
                }
            }
        }
        .task(id: contribution?.locationName) {
            guard let name = contribution?.locationName else { return }
            let id = try? await LocationReportManager.shared.latestPendingID(locationName: name)
            guard !Task.isCancelled else { return }
            relatedReportID = id
        }
        .onAppear {
            loadContribution()
        }
        .sheet(isPresented: $showWeeklyHoursEditor) {
            AdminWeeklyHoursEditorView(schedule: $weeklyHoursSchedule) {
                Task { await finishHoursEditor() }
            }
        }
        .sheet(isPresented: $showContributorContributionsSheet) {
            ContributorContributionsSheet(
                profile: userProfile,
                contributorUserId: contribution?.contributorUserId ?? "",
                contributorEmail: contribution?.contributorEmail,
                contributions: contributorContributions,
                currentContributionId: contributionId
            )
        }
        .fullScreenCover(item: Binding(
            get: { lightboxIndex.map { LightboxIndex(value: $0) } },
            set: { lightboxIndex = $0?.value }
        )) { item in
            ContributionPhotoLightboxView(
                images: photoItems.map(\.image),
                initialIndex: item.value,
                onDismiss: { lightboxIndex = nil }
            )
        }
        .neutralAlerts { host in
            host
                .alert(actionMessage ?? "", isPresented: $showActionAlert) {
                    Button("button.ok".localized, role: .cancel) { }
                }
        }
        .disabled(actionInProgress)
    }

    // MARK: - Sections

    @ViewBuilder
    private func summarySection(_ contribution: PlaceContributionSubmission) -> some View {
        Section {
            LabeledContent("contribute.admin.detail.status".localized, value: statusLabel(contribution.status))
            LabeledContent(
                "contribute.admin.detail.submitted".localized,
                value: dateFormatter.string(from: contribution.submittedAt)
            )
            LabeledContent(
                "contribute.admin.detail.photos".localized,
                value: "\(contribution.photoStoragePaths.count)"
            )
            if let location = bundledLocation {
                NavigationLink {
                    AdminPlaceEditorView(locationName: location.name)
                } label: {
                    Label("Edit Place", systemImage: "square.and.pencil")
                }
            }
            if let relatedReportID {
                NavigationLink {
                    LocationReportDetailView(reportId: relatedReportID)
                } label: {
                    Label("Pending report for this place", systemImage: "flag")
                }
            }
        } header: {
            Text(contribution.locationName)
        } footer: {
            if !contribution.locationAddressSnapshot.isEmpty {
                Text(contribution.locationAddressSnapshot)
            }
        }
    }

    @ViewBuilder
    private func contentSection(_ contribution: PlaceContributionSubmission) -> some View {
        Section {
            if let hours = contribution.suggestedHours, !hours.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("contribute.admin.detail.suggested_hours".localized)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(POPOSWeeklyHoursSchedule.parse(from: hours).compactSummary())
                    Text(hours)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            if !contribution.suggestedAmenities.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("contribute.admin.detail.suggested_amenities".localized)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(
                        contribution.suggestedAmenities
                            .compactMap { ContributionAmenityOption(rawValue: $0)?.localizedTitle }
                            .joined(separator: ", ")
                    )
                }
            }
            if let about = contribution.about, !about.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("contribute.admin.detail.about".localized)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(about)
                }
            }
            if (contribution.suggestedHours?.isEmpty ?? true)
                && contribution.suggestedAmenities.isEmpty
                && (contribution.about?.isEmpty ?? true) {
                Text("contribute.admin.detail.no_text".localized)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("contribute.admin.section.suggestion".localized)
        } footer: {
            if hasSuggestedHours {
                Text("contribute.admin.footer.hours_format".localized)
            }
        }
    }

    @ViewBuilder
    private func photosSection(_ contribution: PlaceContributionSubmission) -> some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Array(photoItems.enumerated()), id: \.element.id) { index, item in
                        ZStack(alignment: .topTrailing) {
                            Button {
                                lightboxIndex = index
                            } label: {
                                Image(uiImage: item.image)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 140, height: 140)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay {
                                        if selectedPaths.contains(item.path) {
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .stroke(Color.accentColor, lineWidth: 3)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)

                            if contribution.status == .pending {
                                Button {
                                    toggleSelection(item.path)
                                } label: {
                                    Image(systemName: selectedPaths.contains(item.path)
                                          ? "checkmark.circle.fill"
                                          : "circle")
                                        .font(.title3)
                                        .symbolRenderingMode(.palette)
                                        .foregroundStyle(
                                            selectedPaths.contains(item.path) ? Color(uiColor: .systemBackground) : Color.white,
                                            selectedPaths.contains(item.path) ? Color.accentColor : Color.black.opacity(0.45)
                                        )
                                }
                                .padding(8)
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            if contribution.status == .pending {
                if !selectedPaths.isEmpty {
                    Button {
                        Task { await approveSelectedPhotos(contribution) }
                    } label: {
                        Label(
                            "contribute.admin.action.approve_selected".localized(with: selectedPaths.count),
                            systemImage: "photo.badge.checkmark"
                        )
                    }

                    Button(role: .destructive) {
                        Task { await denySelectedPhotos(contribution) }
                    } label: {
                        Label(
                            "contribute.admin.action.deny_selected".localized(with: selectedPaths.count),
                            systemImage: "xmark.circle.fill"
                        )
                        .foregroundStyle(.red)
                    }
                }

                Button {
                    selectedPaths = Set(photoItems.map(\.path))
                } label: {
                    Label("contribute.admin.action.select_all_photos".localized, systemImage: "checkmark.circle")
                }

                if !selectedPaths.isEmpty {
                    Button {
                        selectedPaths.removeAll()
                    } label: {
                        Label("contribute.admin.action.clear_selection".localized, systemImage: "circle.slash")
                    }
                }
            }
        } header: {
            Text("contribute.admin.section.photos".localized)
        } footer: {
            Text("contribute.admin.footer.photos".localized)
        }
    }

    @ViewBuilder
    private func contributorProfileSection(_ contribution: PlaceContributionSubmission) -> some View {
        Section {
            if let profile = userProfile {
                if let urlString = profile.profilePictureURL, let url = URL(string: urlString) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                                .frame(width: 56, height: 56)
                                .clipShape(Circle())
                        default:
                            Image(systemName: "person.crop.circle.fill")
                                .font(.system(size: 56))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                if let name = profile.name, !name.isEmpty {
                    LabeledContent("contribute.admin.detail.name".localized, value: name)
                }
                LabeledContent("contribute.admin.detail.email".localized, value: profile.email)
                LabeledContent("contribute.admin.detail.uid".localized, value: profile.uid)
                if let created = profile.createdAt {
                    LabeledContent(
                        "contribute.admin.detail.member_since".localized,
                        value: dateFormatter.string(from: created)
                    )
                }
                if !profile.signUpMethods.isEmpty {
                    LabeledContent(
                        "account.sign_up_method".localized,
                        value: profile.signUpMethods.joined(separator: ", ")
                    )
                }
            } else {
                LabeledContent(
                    "contribute.admin.detail.contributor".localized,
                    value: contribution.contributorEmail ?? contribution.contributorUserId
                )
                LabeledContent("contribute.admin.detail.uid".localized, value: contribution.contributorUserId)
            }

            Button {
                showContributorContributionsSheet = true
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("contribute.admin.detail.submission_count".localized)
                            .foregroundStyle(.primary)
                        Text("contribute.admin.contributor.view_all".localized(with: contributorSubmissionCount))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(contributorSubmissionCount)")
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .buttonStyle(.plain)
            .disabled(contributorContributions.isEmpty)
        } header: {
            Text("contribute.admin.section.contributor".localized)
        } footer: {
            Text("contribute.admin.contributor.footer".localized)
        }
    }

    @ViewBuilder
    private func deviceSection(_ contribution: PlaceContributionSubmission) -> some View {
        Section {
            LabeledContent("report.admin.detail.platform".localized, value: contribution.deviceInfo.platform)
            LabeledContent("report.admin.detail.os".localized, value: contribution.deviceInfo.osVersion)
            LabeledContent("report.admin.detail.app_version".localized, value: contribution.deviceInfo.appVersion)
            LabeledContent("report.admin.detail.device_model".localized, value: contribution.deviceInfo.deviceModel)
        } header: {
            Text("report.admin.section.device".localized)
        }
    }

    private var adminNotesSection: some View {
        Section {
            TextField("report.admin.detail.admin_notes_placeholder".localized, text: $adminNotes, axis: .vertical)
                .lineLimit(2...5)
            Button("Save Admin Notes", systemImage: "note.text") {
                Task { await saveAdminNotes() }
            }
            Button("Delete Contribution Record", systemImage: "trash", role: .destructive) {
                confirmDelete = true
            }
        } header: {
            Text("report.admin.detail.admin_notes".localized)
        }
    }

    @ViewBuilder
    private func actionsSection(_ contribution: PlaceContributionSubmission) -> some View {
        Section {
            Button {
                beginApproveAll(contribution)
            } label: {
                Label("contribute.admin.action.approve_all".localized, systemImage: "checkmark.seal.fill")
            }

            if !contribution.photoStoragePaths.isEmpty {
                Button {
                    Task { await approveAllPhotos(contribution) }
                } label: {
                    Label("contribute.admin.action.approve_photos".localized, systemImage: "photo.badge.checkmark")
                }
            }

            if hasSuggestedHours {
                Button {
                    openHoursEditor(for: contribution, mode: .approveHoursOnly)
                } label: {
                    Label("contribute.admin.action.edit_approve_hours".localized, systemImage: "clock.badge.checkmark")
                }
            }

            if hasAbout {
                Button {
                    Task { await approveAbout(contribution) }
                } label: {
                    Label("contribute.admin.action.approve_about".localized, systemImage: "text.badge.checkmark")
                }
            }

            if hasSuggestedAmenities {
                Button {
                    Task { await approveAmenities(contribution) }
                } label: {
                    Label("contribute.admin.action.approve_amenities".localized, systemImage: "checklist")
                }
            }

            Button {
                Task { await deny(contribution) }
            } label: {
                Label {
                    Text("contribute.admin.action.deny".localized)
                        .foregroundStyle(.red)
                } icon: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.red)
                }
            }
        } header: {
            Text("contribute.admin.section.actions".localized)
        } footer: {
            Text("contribute.admin.footer.actions".localized)
        }
    }

    @ViewBuilder
    private func statusSection(_ contribution: PlaceContributionSubmission) -> some View {
        if contribution.status != .pending {
            Section {
                LabeledContent("contribute.admin.detail.status".localized, value: statusLabel(contribution.status))
                if let resolvedAt = contribution.resolvedAt {
                    LabeledContent(
                        "contribute.admin.detail.resolved".localized,
                        value: dateFormatter.string(from: resolvedAt)
                    )
                }
                if let notes = contribution.adminNotes, !notes.isEmpty {
                    Text(notes)
                }
            } header: {
                Text("contribute.admin.section.resolution".localized)
            }
        }
    }

    // MARK: - Load

    private func saveAdminNotes() async {
        actionInProgress = true
        defer { actionInProgress = false }
        do {
            try await PlaceContributionManager.shared.saveAdminNotes(id: contributionId, notes: adminNotes)
            loadContribution()
        } catch {
            actionMessage = error.localizedDescription
            showActionAlert = true
        }
    }

    private func removeContribution(_ item: PlaceContributionSubmission) async {
        actionInProgress = true
        defer { actionInProgress = false }
        do {
            try await PlaceContributionManager.shared.deleteContribution(id: item.id, photoStoragePaths: item.photoStoragePaths)
            dismiss()
        } catch {
            actionMessage = error.localizedDescription
            showActionAlert = true
        }
    }

    private func loadContribution() {
        isLoading = true
        loadError = nil
        Task {
            do {
                let item = try await PlaceContributionManager.shared.fetchContribution(id: contributionId)
                guard let item else {
                    await MainActor.run {
                        loadError = "contribute.admin.detail.missing".localized
                        isLoading = false
                    }
                    return
                }

                var items: [ContributionPhotoItem] = []
                if !item.photoStoragePaths.isEmpty {
                    let images = (try? await PlaceContributionManager.shared.downloadImages(from: item.photoStoragePaths)) ?? []
                    for (path, image) in zip(item.photoStoragePaths, images) {
                        items.append(ContributionPhotoItem(path: path, image: image))
                    }
                }

                let profile = await loadUserProfile(userId: item.contributorUserId)
                let all = (try? await PlaceContributionManager.shared.fetchAllContributions()) ?? []
                let fromPerson = all
                    .filter { $0.contributorUserId == item.contributorUserId }
                    .sorted { $0.submittedAt > $1.submittedAt }

                await MainActor.run {
                    contribution = item
                    photoItems = items
                    selectedPaths = selectedPaths.intersection(Set(items.map(\.path)))
                    adminNotes = item.adminNotes ?? ""
                    userProfile = profile
                    contributorContributions = fromPerson
                    contributorSubmissionCount = fromPerson.count
                    isLoading = false
                }
            } catch {
                await MainActor.run {
                    loadError = error.localizedDescription
                    isLoading = false
                }
            }
        }
    }

    private func loadUserProfile(userId: String) async -> UserProfile? {
        do {
            let snapshot = try await Firestore.firestore().collection("users").document(userId).getDocument()
            guard snapshot.exists, let data = snapshot.data() else { return nil }
            let email = data["email"] as? String ?? ""
            return UserProfile(
                uid: userId,
                email: email,
                name: data["name"] as? String,
                profilePictureURL: data["profilePictureURL"] as? String,
                signUpMethods: AuthManager.signUpMethodsFromFirestore(data),
                createdAt: (data["createdAt"] as? Timestamp)?.dateValue(),
                role: data["role"] as? String
            )
        } catch {
            return nil
        }
    }

    // MARK: - Hours

    private func seedHoursSchedule(from contribution: PlaceContributionSubmission) {
        if let suggested = contribution.suggestedHours, !suggested.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let parsed = POPOSWeeklyHoursSchedule.parse(from: suggested)
            // If parse produced all-closed from prose, fall back to live/bundled hours.
            let allClosed = parsed.days.allSatisfy {
                if case .closed = $0 { return true }
                return false
            }
            if allClosed, let location = bundledLocation {
                weeklyHoursSchedule = POPOSWeeklyHoursSchedule.parse(
                    from: LocationOverrides.effectiveHours(for: location)
                )
            } else {
                weeklyHoursSchedule = parsed
            }
        } else if let location = bundledLocation {
            weeklyHoursSchedule = POPOSWeeklyHoursSchedule.parse(
                from: LocationOverrides.effectiveHours(for: location)
            )
        } else {
            weeklyHoursSchedule = POPOSWeeklyHoursSchedule.parse(from: contribution.locationHoursSnapshot)
        }
    }

    private func openHoursEditor(for contribution: PlaceContributionSubmission, mode: HoursEditorMode) {
        hoursEditorMode = mode
        seedHoursSchedule(from: contribution)
        showWeeklyHoursEditor = true
    }

    private func beginApproveAll(_ contribution: PlaceContributionSubmission) {
        if hasSuggestedHours {
            openHoursEditor(for: contribution, mode: .approveAll)
        } else {
            Task { await approveAllWithoutHoursEditor(contribution) }
        }
    }

    private func finishHoursEditor() async {
        guard let contribution else { return }
        actionInProgress = true
        do {
            try await publishHours(schedule: weeklyHoursSchedule, for: contribution)
            try await PlaceContributionManager.shared.recordReviewDecision(id: contribution.id, part: "hours", approved: true)
            try await PlaceContributionManager.shared.clearSuggestedHours(id: contribution.id)

            switch hoursEditorMode {
            case .approveHoursOnly:
                try await finalizeIfComplete(contributionId: contribution.id, userId: contribution.contributorUserId, locationName: contribution.locationName, forceReload: true)
                finishSuccess("contribute.admin.action.hours_approved".localized)
            case .approveAll:
                try await approveAllAfterHours(contribution)
            }
        } catch {
            finishError(error)
        }
    }

    private func publishHours(schedule: POPOSWeeklyHoursSchedule, for contribution: PlaceContributionSubmission) async throws {
        let serialized = schedule.serialize()
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            LocationOverrideManager.shared.applyOverride(
                locationName: contribution.locationName,
                hoursOverride: serialized
            ) { result in
                continuation.resume(with: result)
            }
        }
    }

    // MARK: - Photos

    private func toggleSelection(_ path: String) {
        if selectedPaths.contains(path) {
            selectedPaths.remove(path)
        } else {
            selectedPaths.insert(path)
        }
    }

    private func approveSelectedPhotos(_ contribution: PlaceContributionSubmission) async {
        let paths = Array(selectedPaths)
        guard !paths.isEmpty else { return }
        actionInProgress = true
        do {
            try await publishPhotoPaths(paths, for: contribution)
            await PlaceContributionManager.shared.deletePendingPhotos(paths)
            let remaining = contribution.photoStoragePaths.filter { !paths.contains($0) }
            try await PlaceContributionManager.shared.setPhotoStoragePaths(id: contribution.id, paths: remaining)
            try await PlaceContributionManager.shared.recordReviewDecision(id: contribution.id, part: "photos", approved: true)
            selectedPaths.removeAll()
            try await finalizeIfComplete(
                contributionId: contribution.id,
                userId: contribution.contributorUserId,
                locationName: contribution.locationName,
                forceReload: true
            )
            finishSuccess("contribute.admin.action.photos_approved".localized)
        } catch {
            finishError(error)
        }
    }

    private func denySelectedPhotos(_ contribution: PlaceContributionSubmission) async {
        let paths = Array(selectedPaths)
        guard !paths.isEmpty else { return }
        actionInProgress = true
        do {
            await PlaceContributionManager.shared.deletePendingPhotos(paths)
            let remaining = contribution.photoStoragePaths.filter { !paths.contains($0) }
            try await PlaceContributionManager.shared.setPhotoStoragePaths(id: contribution.id, paths: remaining)
            try await PlaceContributionManager.shared.recordReviewDecision(id: contribution.id, part: "photos", approved: false)
            selectedPaths.removeAll()
            try await finalizeIfComplete(
                contributionId: contribution.id,
                userId: contribution.contributorUserId,
                locationName: contribution.locationName,
                forceReload: true
            )
            finishSuccess("contribute.admin.action.photos_denied".localized)
        } catch {
            finishError(error)
        }
    }

    private func approveAllPhotos(_ contribution: PlaceContributionSubmission) async {
        selectedPaths = Set(contribution.photoStoragePaths)
        await approveSelectedPhotos(contribution)
    }

    private func publishPhotoPaths(_ paths: [String], for contribution: PlaceContributionSubmission) async throws {
        guard let location = bundledLocation else {
            throw PlaceContributionAdminError.locationMissing
        }
        let images: [UIImage]
        let matched = photoItems.filter { paths.contains($0.path) }.map(\.image)
        if matched.count == paths.count {
            images = matched
        } else {
            images = try await PlaceContributionManager.shared.downloadImages(from: paths)
        }
        guard !images.isEmpty else { return }
        try await AdminPOPOSPhotoService.shared.uploadPhotos(images, for: location)
    }

    // MARK: - About / All / Deny

    private func approveAbout(_ contribution: PlaceContributionSubmission) async {
        actionInProgress = true
        do {
            guard let about = contribution.about?.trimmingCharacters(in: .whitespacesAndNewlines), !about.isEmpty else {
                finishSuccess("contribute.admin.action.text_approved".localized)
                return
            }
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                LocationOverrideManager.shared.applyOverride(
                    locationName: contribution.locationName,
                    descriptionOverride: about
                ) { result in
                    continuation.resume(with: result)
                }
            }
            try await PlaceContributionManager.shared.recordReviewDecision(id: contribution.id, part: "about", approved: true)
            try await PlaceContributionManager.shared.clearAbout(id: contribution.id)
            try await finalizeIfComplete(
                contributionId: contribution.id,
                userId: contribution.contributorUserId,
                locationName: contribution.locationName,
                forceReload: true
            )
            finishSuccess("contribute.admin.action.about_approved".localized)
        } catch {
            finishError(error)
        }
    }

    private func approveAmenities(_ contribution: PlaceContributionSubmission) async {
        actionInProgress = true
        do {
            let catalog = ContributionAmenityOption.catalogString(from: contribution.suggestedAmenities)
            guard !catalog.isEmpty else {
                try await PlaceContributionManager.shared.recordReviewDecision(id: contribution.id, part: "amenities", approved: true)
                try await PlaceContributionManager.shared.clearSuggestedAmenities(id: contribution.id)
                try await finalizeIfComplete(
                    contributionId: contribution.id,
                    userId: contribution.contributorUserId,
                    locationName: contribution.locationName,
                    forceReload: true
                )
                finishSuccess("contribute.admin.action.amenities_approved".localized)
                return
            }
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                LocationOverrideManager.shared.applyOverride(
                    locationName: contribution.locationName,
                    amenitiesOverride: catalog
                ) { result in
                    continuation.resume(with: result)
                }
            }
            try await PlaceContributionManager.shared.recordReviewDecision(id: contribution.id, part: "amenities", approved: true)
            try await PlaceContributionManager.shared.clearSuggestedAmenities(id: contribution.id)
            try await finalizeIfComplete(
                contributionId: contribution.id,
                userId: contribution.contributorUserId,
                locationName: contribution.locationName,
                forceReload: true
            )
            finishSuccess("contribute.admin.action.amenities_approved".localized)
        } catch {
            finishError(error)
        }
    }

    private func approveAllWithoutHoursEditor(_ contribution: PlaceContributionSubmission) async {
        actionInProgress = true
        do {
            try await approveAllAfterHours(contribution)
        } catch {
            finishError(error)
        }
    }

    private func approveAllAfterHours(_ contribution: PlaceContributionSubmission) async throws {
        if !contribution.photoStoragePaths.isEmpty {
            try await publishPhotoPaths(contribution.photoStoragePaths, for: contribution)
            await PlaceContributionManager.shared.deletePendingPhotos(contribution.photoStoragePaths)
            try await PlaceContributionManager.shared.clearPhotoStoragePaths(id: contribution.id)
            try await PlaceContributionManager.shared.recordReviewDecision(id: contribution.id, part: "photos", approved: true)
        }
        if hasAbout, let about = contribution.about?.trimmingCharacters(in: .whitespacesAndNewlines), !about.isEmpty {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                LocationOverrideManager.shared.applyOverride(
                    locationName: contribution.locationName,
                    descriptionOverride: about
                ) { result in
                    continuation.resume(with: result)
                }
            }
            try await PlaceContributionManager.shared.recordReviewDecision(id: contribution.id, part: "about", approved: true)
            try await PlaceContributionManager.shared.clearAbout(id: contribution.id)
        }
        if hasSuggestedAmenities {
            let catalog = ContributionAmenityOption.catalogString(from: contribution.suggestedAmenities)
            if !catalog.isEmpty {
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                    LocationOverrideManager.shared.applyOverride(
                        locationName: contribution.locationName,
                        amenitiesOverride: catalog
                    ) { result in
                        continuation.resume(with: result)
                    }
                }
            }
            try await PlaceContributionManager.shared.recordReviewDecision(id: contribution.id, part: "amenities", approved: true)
            try await PlaceContributionManager.shared.clearSuggestedAmenities(id: contribution.id)
        }
        // Hours already cleared in finishHoursEditor when mode is approveAll; if no hours, nothing to clear.
        if hasSuggestedHours {
            try await PlaceContributionManager.shared.recordReviewDecision(id: contribution.id, part: "hours", approved: true)
            try await PlaceContributionManager.shared.clearSuggestedHours(id: contribution.id)
        }
        try await PlaceContributionManager.shared.updateContributionStatus(
            id: contribution.id,
            status: .approved,
            adminNotes: trimmedAdminNotes(),
            clearPhotoStoragePaths: true
        )
        finishSuccess("contribute.admin.action.approved".localized)
        loadContribution()
    }

    private func deny(_ contribution: PlaceContributionSubmission) async {
        actionInProgress = true
        do {
            try await PlaceContributionManager.shared.updateContributionStatus(
                id: contribution.id,
                status: .denied,
                adminNotes: trimmedAdminNotes(),
                clearPhotoStoragePaths: true
            )
            await PlaceContributionManager.shared.deletePendingPhotos(contribution.photoStoragePaths)
            try await PlaceContributionManager.shared.clearSuggestedHours(id: contribution.id)
            try await PlaceContributionManager.shared.clearAbout(id: contribution.id)
            try await PlaceContributionManager.shared.clearSuggestedAmenities(id: contribution.id)
            finishSuccess("contribute.admin.action.denied".localized)
            loadContribution()
        } catch {
            finishError(error)
        }
    }

    /// If nothing remains to triage, mark approved and notify.
    private func finalizeIfComplete(
        contributionId: String,
        userId: String,
        locationName: String,
        forceReload: Bool
    ) async throws {
        let latest = try await PlaceContributionManager.shared.fetchContribution(id: contributionId)
        guard let latest, latest.status == .pending else {
            if forceReload { loadContribution() }
            return
        }
        let remainingPhotos = !latest.photoStoragePaths.isEmpty
        let remainingHours = !(latest.suggestedHours?.isEmpty ?? true)
        let remainingAbout = !(latest.about?.isEmpty ?? true)
        let remainingAmenities = !latest.suggestedAmenities.isEmpty
        guard !remainingPhotos && !remainingHours && !remainingAbout && !remainingAmenities else {
            if forceReload { loadContribution() }
            return
        }
        try await PlaceContributionManager.shared.updateContributionStatus(
            id: contributionId,
            status: .approved,
            adminNotes: trimmedAdminNotes(),
            clearPhotoStoragePaths: true
        )
        if forceReload { loadContribution() }
    }

    private func trimmedAdminNotes() -> String? {
        let trimmed = adminNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func finishSuccess(_ message: String) {
        actionInProgress = false
        actionMessage = message
        showActionAlert = true
    }

    private func finishError(_ error: Error) {
        actionInProgress = false
        actionMessage = error.localizedDescription
        showActionAlert = true
    }

    private func statusLabel(_ status: PlaceContributionStatus) -> String {
        switch status {
        case .pending: return "contribute.status.pending".localized
        case .approved: return "contribute.status.approved".localized
        case .denied: return "contribute.status.denied".localized
        }
    }
}

private struct LightboxIndex: Identifiable {
    let value: Int
    var id: Int { value }
}

private struct ContributorContributionsSheet: View {
    let profile: UserProfile?
    let contributorUserId: String
    let contributorEmail: String?
    let contributions: [PlaceContributionSubmission]
    let currentContributionId: String

    @Environment(\.dismiss) private var dismiss

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }

    private var titleName: String {
        if let name = profile?.name, !name.isEmpty { return name }
        if let email = profile?.email ?? contributorEmail, !email.isEmpty { return email }
        return contributorUserId
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let profile {
                        if let name = profile.name, !name.isEmpty {
                            LabeledContent("contribute.admin.detail.name".localized, value: name)
                        }
                        LabeledContent("contribute.admin.detail.email".localized, value: profile.email)
                    } else if let contributorEmail, !contributorEmail.isEmpty {
                        LabeledContent("contribute.admin.detail.email".localized, value: contributorEmail)
                    }
                    LabeledContent("contribute.admin.detail.uid".localized, value: contributorUserId)
                    LabeledContent(
                        "contribute.admin.detail.submission_count".localized,
                        value: "\(contributions.count)"
                    )
                }

                Section {
                    ForEach(contributions, id: \.id) { item in
                        NavigationLink {
                            PlaceContributionDetailView(contributionId: item.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(item.locationName)
                                        .font(.headline)
                                        .lineLimit(1)
                                    Spacer(minLength: 8)
                                    statusBadge(item.status)
                                }
                                Text(dateFormatter.string(from: item.submittedAt))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Text("contribute.admin.list.photo_count".localized(with: item.photoStoragePaths.count))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                if item.id == currentContributionId {
                                    Text("contribute.admin.contributor.current".localized)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.orange)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                } header: {
                    Text("contribute.admin.contributor.all_header".localized)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(titleName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("button.done".localized) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder
    private func statusBadge(_ status: PlaceContributionStatus) -> some View {
        let (text, color): (String, Color) = {
            switch status {
            case .pending: return ("contribute.status.pending".localized, .orange)
            case .approved: return ("contribute.status.approved".localized, .green)
            case .denied: return ("contribute.status.denied".localized, .secondary)
            }
        }()
        Text(text)
            .font(.caption2)
            .fontWeight(.semibold)
            .foregroundStyle(color)
    }
}

private enum PlaceContributionAdminError: LocalizedError {
    case locationMissing

    var errorDescription: String? {
        switch self {
        case .locationMissing:
            return "contribute.admin.error.location_missing".localized
        }
    }
}
