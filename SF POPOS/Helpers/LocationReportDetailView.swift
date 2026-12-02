//
//  LocationReportDetailView.swift
//  SF POPOS
//

import SwiftUI
import POPOSShared

// MARK: - Pending publish actions

private enum AdminPublishAction {
    case markClosed
    case applyCustomHours(String)
    case useReporterHours(String)
    case setPhotosUnderReview(Bool)
    case hidePlace
    case hidePhotos
    case showPhotos
    case undoAll
    case restoreHours
    case markResolved
    case dismiss
}

struct LocationReportDetailView: View {
    let reportId: String

    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    @ObservedObject private var overrideManager = LocationOverrideManager.shared
    @State private var relatedContributionID: String?
    @State private var report: LocationReportSubmission?
    @State private var isLoading = true
    @State private var loadError: String?
    @State private var adminNotes = ""
    @State private var weeklyHoursSchedule = POPOSWeeklyHoursSchedule.allClosed
    @State private var showWeeklyHoursEditor = false
    @State private var publishHoursAfterEditorSave = false
    @State private var actionInProgress = false
    @State private var actionMessage: String?
    @State private var showActionAlert = false
    @State private var pendingPublishConfirmation: AdminPublishConfirmation?
    @State private var pendingPublishAction: AdminPublishAction?
    @State private var imageRequests: [POPOSImageRequest] = []

    private var bundledLocation: POPOSLocation? {
        guard let report else { return nil }
        return LocationDataManager.shared.allLocations.first { $0.name == report.locationName }
    }

    private var effectiveHours: String {
        if let location = bundledLocation {
            return LocationOverrides.effectiveHours(for: location)
        }
        return report?.locationHoursSnapshot ?? ""
    }

    private var bundledHours: String {
        bundledLocation?.hours ?? report?.locationHoursSnapshot ?? ""
    }

    private var isPermanentlyClosed: Bool {
        if let location = bundledLocation {
            return LocationOverrides.isPermanentlyClosed(location)
        }
        return LocationOverrides.isPermanentlyClosed(name: report?.locationName ?? "")
    }

    private var hasActiveOverride: Bool {
        guard let name = report?.locationName else { return false }
        return LocationOverrides.override(for: name) != nil
    }

    private var photosAreVisible: Bool {
        guard let report else { return true }
        let placeholder = POPOSLocation(
            name: report.locationName,
            address: "",
            description: "",
            imageName: POPOSLocation.placeholderImageName,
            distance: "",
            hours: ""
        )
        let loc = bundledLocation ?? placeholder
        return POPOSImageCatalogStore.showsImages(for: loc)
    }

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }

    var body: some View {
        Group {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let loadError = loadError {
                ContentUnavailableView {
                    Label("report.admin.list.error".localized, systemImage: "exclamationmark.triangle")
                } description: {
                    Text(loadError)
                } actions: {
                    Button("button.retry".localized) { loadReport() }
                }
            } else if let report {
                List {
                    summarySection(report: report)
                    userReportSection(report: report)
                    liveInAppSection(report: report)
                    activeOverridesSection(report: report)
                    if showsPhotos(report: report) && !imageRequests.isEmpty {
                        photosSection
                    }
                    reporterSection(report: report)
                    deviceSection(report: report)
                    adminNotesSection
                    changeHoursSection(report: report)
                    updateAppSection(report: report)
                    undoSection(report: report)
                    reportStatusSection(report: report)
                }
                .listStyle(.insetGrouped)
            }
        }
        .tint(.primary)
        .navigationTitle("report.admin.detail.title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .hideTabBarWhenVisible()
        .toolbar(.hidden, for: .tabBar)
        .confirmationDialog("Delete this report?", isPresented: $confirmDelete, titleVisibility: .visible) {
            if let report {
                Button("Delete Report", role: .destructive) {
                    deleteReport(report)
                }
            }
        }
        .onAppear { loadReport() }
        .task(id: report?.locationName) {
            guard let name = report?.locationName else { return }
            let id = try? await PlaceContributionManager.shared.latestPendingID(locationName: name)
            guard !Task.isCancelled else { return }
            relatedContributionID = id
        }
        .onChange(of: bundledLocation?.name) { _, _ in loadImages() }
        .onChange(of: overrideManager.lastUpdated) { _, _ in
            syncWeeklyScheduleFromEffectiveHours()
        }
        .sheet(isPresented: $showWeeklyHoursEditor) {
            AdminWeeklyHoursEditorView(schedule: $weeklyHoursSchedule) {
                if publishHoursAfterEditorSave, let report {
                    let serialized = weeklyHoursSchedule.serialize()
                    requestPublishConfirmation(report: report, action: .applyCustomHours(serialized))
                }
                publishHoursAfterEditorSave = false
            }
        }
        .neutralAlerts { host in
            host
                .alert(actionMessage ?? "", isPresented: $showActionAlert) {
                    Button("button.ok".localized, role: .cancel) { }
                }
        }
        .sheet(item: $pendingPublishConfirmation) { confirmation in
            AdminPublishConfirmSheet(
                confirmation: confirmation,
                onPublish: {
                    if let action = pendingPublishAction, let report {
                        performPublishAction(action, report: report)
                    }
                    pendingPublishAction = nil
                },
                onCancel: {
                    pendingPublishAction = nil
                }
            )
        }
        .disabled(actionInProgress)
    }

    // MARK: - Sections

    @ViewBuilder
    private func summarySection(report: LocationReportSubmission) -> some View {
        Section {
            LabeledContent("report.admin.detail.status".localized, value: statusLabel(report.status))
            LabeledContent("report.admin.detail.submitted".localized, value: dateFormatter.string(from: report.submittedAt))
            LabeledContent {
                Text("report.admin.list.issue_count".localized(with: report.selectedIssueCount))
            } label: {
                Text("report.admin.detail.issues".localized)
            }
            if let location = bundledLocation {
                NavigationLink {
                    AdminPlaceEditorView(locationName: location.name)
                } label: {
                    Label("Edit Place Details", systemImage: "square.and.pencil")
                }
                if !LocationOverrides.isHidden(location) {
                    NavigationLink {
                        LocationDetailView(location: LocationOverrides.resolved(location))
                    } label: {
                        Label("View Place in App", systemImage: "map")
                    }
                }
            }
            if let relatedContributionID {
                NavigationLink {
                    PlaceContributionDetailView(contributionId: relatedContributionID)
                } label: {
                    Label("Pending suggestion for this place", systemImage: "photo.badge.plus")
                }
            }
        } header: {
            Text(report.locationName)
        } footer: {
            if !report.locationAddressSnapshot.isEmpty {
                Text(report.locationAddressSnapshot)
            }
        }
    }

    @ViewBuilder
    private func userReportSection(report: LocationReportSubmission) -> some View {
        let selected = LocationReportIssueKey.allKeys.filter { report.issues[$0] == true }
        if !selected.isEmpty || !(report.notes?.isEmpty ?? true) {
            Section {
                ForEach(selected, id: \.self) { key in
                    Label(locationReportIssueLabel(for: key), systemImage: "checkmark.circle.fill")
                }
                if let notes = report.notes, !notes.isEmpty {
                    Text(notes)
                }
            } header: {
                Text("report.admin.section.user_report".localized)
            }
        }
    }

    @ViewBuilder
    private func liveInAppSection(report: LocationReportSubmission) -> some View {
        Section {
            LabeledContent("report.admin.detail.effective_hours".localized, value: effectiveHours)
            LabeledContent("report.admin.detail.permanently_closed".localized) {
                Text(isPermanentlyClosed ? "report.admin.detail.yes".localized : "report.admin.detail.no".localized)
                    .foregroundStyle(isPermanentlyClosed ? .red : .primary)
            }
            LabeledContent("report.admin.detail.photos".localized) {
                Text(photosAreVisible ? "report.admin.detail.photos_shown".localized : "report.admin.detail.photos_hidden".localized)
            }
            ForEach(activeOverrideDetailLines(locationName: report.locationName), id: \.self) { line in
                Label(line, systemImage: "bolt.fill")
                    .font(.subheadline)
                    .foregroundStyle(.orange)
            }
        } header: {
            Text("report.admin.section.live_in_app".localized)
        } footer: {
            Text("report.admin.footer.live_in_app".localized)
        }
    }

    /// Shown when Firestore overrides exist — quick undo without scrolling.
    @ViewBuilder
    private func activeOverridesSection(report: LocationReportSubmission) -> some View {
        if hasActiveOverride {
            Section {
                adminListButton(
                    title: "report.admin.quick_undo_all".localized,
                    subtitle: "report.admin.quick_undo_all.subtitle".localized,
                    systemImage: "arrow.uturn.backward.circle.fill",
                    tint: .orange
                ) {
                    requestPublishConfirmation(report: report, action: .undoAll)
                }
            } header: {
                Text("report.admin.section.active_overrides".localized)
            } footer: {
                Text("report.admin.active_overrides.footer".localized)
            }
        }
    }

    private var photosSection: some View {
        Section {
            TabView {
                ForEach(Array(imageRequests.enumerated()), id: \.offset) { _, request in
                    POPOSPhotoView(request: request, placeholderIconSize: 26, showsPlaceholderSubtitle: false)
                        .frame(height: 160)
                        .clipped()
                        .listRowInsets(EdgeInsets())
                }
            }
            .frame(height: 160)
            .tabViewStyle(.page(indexDisplayMode: .automatic))
            .listRowInsets(EdgeInsets())
        } header: {
            Text("report.admin.detail.photos".localized)
        }
    }

    @ViewBuilder
    private func reporterSection(report: LocationReportSubmission) -> some View {
        Section {
            if (report.reporterEmail?.isEmpty ?? true) && (report.reporterUserId?.isEmpty ?? true) {
                Text("report.admin.detail.anonymous".localized)
                    .foregroundStyle(.secondary)
            } else {
                if let email = report.reporterEmail, !email.isEmpty {
                    LabeledContent("account.email".localized, value: email)
                        .contextMenu {
                            Button {
                                UIPasteboard.general.string = email
                                actionMessage = "report.admin.copied".localized
                                showActionAlert = true
                            } label: {
                                Label("account.copy_email".localized, systemImage: "doc.on.doc")
                            }
                        }
                }
                if let uid = report.reporterUserId, !uid.isEmpty {
                    LabeledContent("account.user_id".localized, value: uid)
                        .fontDesign(.monospaced)
                        .contextMenu {
                            Button {
                                UIPasteboard.general.string = uid
                                actionMessage = "report.admin.copied".localized
                                showActionAlert = true
                            } label: {
                                Label("account.copy_user_id".localized, systemImage: "doc.on.doc")
                            }
                        }
                }
            }
        } header: {
            Text("report.admin.section.reporter".localized)
        } footer: {
            Text("report.admin.reporter_copy_hint".localized)
        }
    }

    @ViewBuilder
    private func deviceSection(report: LocationReportSubmission) -> some View {
        Section {
            LabeledContent("report.admin.detail.platform".localized, value: report.deviceInfo.platform)
            LabeledContent("report.admin.detail.os".localized, value: report.deviceInfo.osVersion)
            LabeledContent("report.admin.detail.app_version".localized, value: report.deviceInfo.appVersion)
            LabeledContent("report.admin.detail.device_model".localized, value: report.deviceInfo.deviceModel)
        } header: {
            Text("report.admin.section.device".localized)
        }
    }

    private var adminNotesSection: some View {
        Section {
            TextField("report.admin.detail.admin_notes_placeholder".localized, text: $adminNotes, axis: .vertical)
                .lineLimit(2...5)
        } header: {
            Text("report.admin.section.your_notes".localized)
        }
    }

    @ViewBuilder
    private func changeHoursSection(report: LocationReportSubmission) -> some View {
        Section {
            LabeledContent("report.admin.hours_at_submit".localized, value: report.locationHoursSnapshot)
            LabeledContent("report.admin.bundled_hours".localized, value: bundledHours)
            ForEach(weeklyHoursSchedule.summaryLines(), id: \.self) { line in
                Text(line)
                    .font(.subheadline)
                    .fontDesign(.monospaced)
            }
            Button {
                publishHoursAfterEditorSave = false
                showWeeklyHoursEditor = true
            } label: {
                Label("report.admin.hours.edit_by_day".localized, systemImage: "calendar")
            }
        } header: {
            Text("report.admin.section.change_hours".localized)
        } footer: {
            Text("report.admin.footer.change_hours".localized)
        }
    }

    @ViewBuilder
    private func updateAppSection(report: LocationReportSubmission) -> some View {
        Section {
            if report.reportType == .confirmation {
                adminListButton(
                    title: "Approve and mark verified",
                    subtitle: "Publish this community confirmation as the latest verification.",
                    systemImage: "checkmark.seal.fill",
                    tint: .green
                ) { approveConfirmation(report) }
            }
            adminListButton(
                title: "report.admin.action.mark_closed.title".localized,
                subtitle: "report.admin.action.mark_closed.subtitle".localized,
                systemImage: "xmark.octagon.fill",
                tint: .red
            ) {
                requestPublishConfirmation(report: report, action: .markClosed)
            }

            adminListButton(
                title: "report.admin.action.apply_custom_hours.title".localized,
                subtitle: "report.admin.action.apply_custom_hours.subtitle".localized,
                systemImage: "clock.fill"
            ) {
                publishHoursAfterEditorSave = true
                showWeeklyHoursEditor = true
            }

            adminListButton(
                title: "report.admin.action.use_reporter_hours.title".localized,
                subtitle: String(
                    format: "report.admin.action.use_reporter_hours.subtitle".localized,
                    report.locationHoursSnapshot
                ),
                systemImage: "clock.arrow.circlepath"
            ) {
                requestPublishConfirmation(report: report, action: .useReporterHours(report.locationHoursSnapshot))
            }

            let underReview = LocationOverrides.override(for: report.locationName)?.photosUnderReview == true
            adminListButton(
                title: (underReview ? "photos.review.remove" : "photos.review.mark").localized,
                subtitle: "photos.review.notice".localized,
                systemImage: underReview ? "checkmark.circle" : "exclamationmark.triangle"
            ) {
                requestPublishConfirmation(report: report, action: .setPhotosUnderReview(!underReview))
            }

            adminListButton(
                title: "report.admin.action.hide_photos.title".localized,
                subtitle: "report.admin.action.hide_photos.subtitle".localized,
                systemImage: "photo.fill.on.rectangle.fill"
            ) {
                requestPublishConfirmation(report: report, action: .hidePhotos)
            }

            if !LocationOverrides.isHidden(name: report.locationName) {
                adminListButton(
                    title: "Hide Place Completely",
                    subtitle: "Remove the place from the app catalog",
                    systemImage: "eye.slash",
                    tint: .red
                ) {
                    requestPublishConfirmation(report: report, action: .hidePlace)
                }
            }

            adminListButton(
                title: "report.admin.action.show_photos.title".localized,
                subtitle: "report.admin.action.show_photos.subtitle".localized,
                systemImage: "photo.on.rectangle"
            ) {
                requestPublishConfirmation(report: report, action: .showPhotos)
            }
        } header: {
            Text("report.admin.section.update_app".localized)
        } footer: {
            Text("report.admin.footer.update_app".localized)
        }
    }

    @ViewBuilder
    private func undoSection(report: LocationReportSubmission) -> some View {
        Section {
            adminListButton(
                title: "report.admin.action.undo_all.title".localized,
                subtitle: "report.admin.action.undo_all.subtitle".localized,
                systemImage: "arrow.uturn.backward.circle.fill",
                tint: .orange
            ) {
                requestPublishConfirmation(report: report, action: .undoAll)
            }

            adminListButton(
                title: "report.admin.action.restore_hours.title".localized,
                subtitle: "report.admin.action.restore_hours.subtitle".localized,
                systemImage: "arrow.counterclockwise"
            ) {
                requestPublishConfirmation(report: report, action: .restoreHours)
            }
        } header: {
            Text("report.admin.section.undo".localized)
        } footer: {
            Text("report.admin.footer.undo".localized)
        }
    }

    @ViewBuilder
    private func reportStatusSection(report: LocationReportSubmission) -> some View {
        Section {
            Button("Save Admin Notes", systemImage: "note.text") {
                runAction(message: "Admin notes saved.") { completion in
                    LocationReportManager.shared.saveAdminNotes(id: report.id, notes: adminNotes, completion: completion)
                }
            }
            if report.status == .pending {
                adminListButton(
                    title: "report.admin.action.mark_resolved".localized,
                    subtitle: "report.admin.action.mark_resolved.subtitle".localized,
                    systemImage: "checkmark.circle.fill",
                    tint: .green
                ) {
                    requestPublishConfirmation(report: report, action: .markResolved)
                }
                adminListButton(
                    title: "report.admin.action.dismiss".localized,
                    subtitle: "report.admin.action.dismiss.subtitle".localized,
                    systemImage: "xmark.circle",
                    tint: .secondary
                ) {
                    requestPublishConfirmation(report: report, action: .dismiss)
                }
            } else {
                Button("Reopen (Mark as Pending)", systemImage: "arrow.counterclockwise") {
                    updateStatus(report: report, status: .pending)
                }
            }
            Button("Delete Report", systemImage: "trash", role: .destructive) {
                confirmDelete = true
            }
        } header: {
            Text("report.admin.section.report_status".localized)
        } footer: {
            Text("report.admin.footer.report_status".localized)
        }
    }

    // MARK: - Row UI

    private func adminListButton(
        title: String,
        subtitle: String,
        systemImage: String,
        tint: Color = .accentColor,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(tint)
                    .frame(width: 28, alignment: .center)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Publish confirmation

    private func requestPublishConfirmation(report: LocationReportSubmission, action: AdminPublishAction) {
        guard let confirmation = buildPublishConfirmation(report: report, action: action) else { return }
        pendingPublishAction = action
        pendingPublishConfirmation = confirmation
    }

    private func buildPublishConfirmation(
        report: LocationReportSubmission,
        action: AdminPublishAction
    ) -> AdminPublishConfirmation? {
        let publishTitle = "report.admin.confirm.publish.title".localized
        let publishButton = "report.admin.confirm.publish.button".localized
        let closedYes = "report.admin.detail.yes".localized
        let closedNo = "report.admin.detail.no".localized
        let photosShown = "report.admin.detail.photos_shown".localized
        let photosHidden = "report.admin.detail.photos_hidden".localized

        switch action {
        case .markClosed:
            let beforeSchedule = POPOSWeeklyHoursSchedule.parse(from: effectiveHours)
            return AdminPublishConfirmation(
                title: publishTitle,
                beforeLines: [
                    "\("report.admin.detail.permanently_closed".localized): \(isPermanentlyClosed ? closedYes : closedNo)",
                    "\("report.admin.detail.effective_hours".localized):"
                ] + beforeSchedule.summaryLines() + [
                    "\("report.admin.detail.photos".localized): \(photosAreVisible ? photosShown : photosHidden)"
                ],
                afterLines: [
                    "\("report.admin.detail.permanently_closed".localized): \(closedYes)",
                    "\("report.admin.detail.effective_hours".localized): \("report.admin.hours.hidden_when_closed".localized)",
                    "\("report.admin.detail.photos".localized): \(photosAreVisible ? photosShown : photosHidden)"
                ],
                confirmButtonTitle: publishButton,
                isDestructive: true
            )

        case .applyCustomHours(let hours):
            let beforeSchedule = POPOSWeeklyHoursSchedule.parse(from: effectiveHours)
            let afterSchedule = POPOSWeeklyHoursSchedule.parse(from: hours)
            return AdminPublishConfirmation(
                title: publishTitle,
                beforeLines: [
                    "\("report.admin.detail.effective_hours".localized):"
                ] + beforeSchedule.summaryLines(),
                afterLines: [
                    "\("report.admin.detail.effective_hours".localized):"
                ] + afterSchedule.summaryLines(),
                confirmButtonTitle: publishButton,
                isDestructive: false
            )

        case .useReporterHours(let hours):
            let beforeSchedule = POPOSWeeklyHoursSchedule.parse(from: effectiveHours)
            let afterSchedule = POPOSWeeklyHoursSchedule.parse(from: hours)
            return AdminPublishConfirmation(
                title: publishTitle,
                beforeLines: [
                    "\("report.admin.hours_at_submit".localized): \(report.locationHoursSnapshot)",
                    "\("report.admin.detail.effective_hours".localized):"
                ] + beforeSchedule.summaryLines(),
                afterLines: [
                    "\("report.admin.detail.effective_hours".localized):"
                ] + afterSchedule.summaryLines(),
                confirmButtonTitle: publishButton,
                isDestructive: false
            )

        case .setPhotosUnderReview(let enabled):
            let underReview = LocationOverrides.override(for: report.locationName)?.photosUnderReview == true
            return AdminPublishConfirmation(
                title: publishTitle,
                beforeLines: [(underReview ? "photos.review.notice" : "photos.review.none").localized],
                afterLines: [(enabled ? "photos.review.notice" : "photos.review.none").localized],
                confirmButtonTitle: publishButton,
                isDestructive: false
            )

        case .hidePlace:
            return AdminPublishConfirmation(
                title: "Hide Place Completely",
                beforeLines: ["Visible in the app"],
                afterLines: ["Hidden from the app catalog"],
                confirmButtonTitle: "Hide Place",
                isDestructive: true
            )

        case .hidePhotos:
            return AdminPublishConfirmation(
                title: publishTitle,
                beforeLines: [
                    "\("report.admin.detail.photos".localized): \(photosAreVisible ? photosShown : photosHidden)"
                ],
                afterLines: [
                    "\("report.admin.detail.photos".localized): \(photosHidden)"
                ],
                confirmButtonTitle: publishButton,
                isDestructive: false
            )

        case .showPhotos:
            return AdminPublishConfirmation(
                title: publishTitle,
                beforeLines: [
                    "\("report.admin.detail.photos".localized): \(photosAreVisible ? photosShown : photosHidden)"
                ],
                afterLines: [
                    "\("report.admin.detail.photos".localized): \(photosShown)"
                ],
                confirmButtonTitle: publishButton,
                isDestructive: false
            )

        case .undoAll:
            var before = activeOverrideDetailLines(locationName: report.locationName)
            if before.isEmpty {
                before = [
                    "\("report.admin.detail.permanently_closed".localized): \(isPermanentlyClosed ? closedYes : closedNo)",
                    "\("report.admin.detail.effective_hours".localized): \(effectiveHours)"
                ]
            }
            return AdminPublishConfirmation(
                title: publishTitle,
                beforeLines: before,
                afterLines: [
                    "\("report.admin.detail.permanently_closed".localized): \(bundledClosedLabel(for: report.locationName))",
                    "\("report.admin.detail.effective_hours".localized): \(bundledHours)",
                    "\("report.admin.detail.photos".localized): \(bundledLocation?.hasBundledImage == true ? photosShown : photosHidden)"
                ],
                confirmButtonTitle: publishButton,
                isDestructive: false
            )

        case .restoreHours:
            return AdminPublishConfirmation(
                title: publishTitle,
                beforeLines: [
                    "\("report.admin.detail.effective_hours".localized): \(effectiveHours)"
                ],
                afterLines: [
                    "\("report.admin.detail.effective_hours".localized): \(bundledHours)"
                ],
                confirmButtonTitle: publishButton,
                isDestructive: false
            )

        case .markResolved:
            return AdminPublishConfirmation(
                title: "report.admin.confirm.status.title".localized,
                beforeLines: [
                    "\("report.admin.confirm.status.before".localized): \(statusLabel(report.status))"
                ],
                afterLines: [
                    "\("report.admin.confirm.status.after".localized): \(statusLabel(.resolved))"
                ],
                confirmButtonTitle: publishButton,
                isDestructive: false
            )

        case .dismiss:
            return AdminPublishConfirmation(
                title: "report.admin.confirm.status.title".localized,
                beforeLines: [
                    "\("report.admin.confirm.status.before".localized): \(statusLabel(report.status))"
                ],
                afterLines: [
                    "\("report.admin.confirm.status.after".localized): \(statusLabel(.dismissed))"
                ],
                confirmButtonTitle: publishButton,
                isDestructive: false
            )
        }
    }

    private func performPublishAction(_ action: AdminPublishAction, report: LocationReportSubmission) {
        switch action {
        case .markClosed:
            applyPermanentlyClosed(report: report)
        case .applyCustomHours(let hours):
            setHoursOverride(report: report, hours: hours)
        case .useReporterHours(let hours):
            weeklyHoursSchedule = POPOSWeeklyHoursSchedule.parse(from: hours)
            setHoursOverride(report: report, hours: hours)
        case .setPhotosUnderReview(let enabled):
            runAction(message: "report.admin.action.applied".localized) { completion in
                overrideManager.applyOverride(locationName: report.locationName, photosUnderReview: enabled, completion: completion)
            }
        case .hidePlace:
            runAction(message: "Place hidden.") { completion in
                overrideManager.applyOverride(locationName: report.locationName, hidden: true, completion: completion)
            }
        case .hidePhotos:
            setSuppressImages(report: report, suppress: true)
        case .showPhotos:
            setSuppressImages(report: report, suppress: false)
        case .undoAll:
            undoAllOverrides(report: report)
        case .restoreHours:
            restoreHours(report: report)
        case .markResolved:
            updateStatus(report: report, status: .resolved)
        case .dismiss:
            updateStatus(report: report, status: .dismissed)
        }
    }

    // MARK: - Helpers

    private func activeOverrideDetailLines(locationName: String) -> [String] {
        guard let override = LocationOverrides.override(for: locationName) else { return [] }
        var lines: [String] = []
        if override.permanentlyClosed {
            lines.append("report.admin.override.closed_yes".localized)
        }
        if let hours = override.hoursOverride, !hours.isEmpty {
            lines.append("\("report.admin.override.hours".localized): \(hours)")
        }
        if override.photosUnderReview { lines.append("photos.review.notice".localized) }
        if override.suppressImages {
            lines.append("report.admin.override.photos_hidden".localized)
        }
        return lines
    }

    private func bundledClosedLabel(for locationName: String) -> String {
        if LocationOverrides.isPermanentlyClosed(name: locationName)
            && LocationOverrides.override(for: locationName)?.permanentlyClosed != true {
            return "report.admin.detail.yes".localized + " (bundled)"
        }
        return "report.admin.detail.no".localized
    }

    private func syncWeeklyScheduleFromEffectiveHours() {
        weeklyHoursSchedule = POPOSWeeklyHoursSchedule.parse(from: effectiveHours)
    }

    private func statusLabel(_ status: LocationReportStatus) -> String {
        switch status {
        case .pending: return "report.status.pending".localized
        case .resolved: return "report.status.resolved".localized
        case .dismissed: return "report.status.dismissed".localized
        }
    }

    private func showsPhotos(report: LocationReportSubmission) -> Bool {
        let placeholder = POPOSLocation(
            name: report.locationName,
            address: "",
            description: "",
            imageName: POPOSLocation.placeholderImageName,
            distance: "",
            hours: ""
        )
        return bundledLocation.map { POPOSImageCatalogStore.showsImages(for: $0) }
            ?? POPOSImageCatalogStore.showsImages(for: placeholder)
    }

    private func loadReport() {
        isLoading = true
        loadError = nil
        LocationReportManager.shared.fetchReport(id: reportId) { result in
            DispatchQueue.main.async {
                isLoading = false
                switch result {
                case .success(let fetched):
                    report = fetched
                    adminNotes = fetched?.adminNotes ?? ""
                    syncWeeklyScheduleFromEffectiveHours()
                    loadImages()
                case .failure(let error):
                    loadError = error.localizedDescription
                }
            }
        }
    }

    private func loadImages() {
        guard let location = bundledLocation else {
            imageRequests = []
            return
        }
        imageRequests = POPOSImageRequest.detailCarousel(for: location)
    }

    private func runAction(message: String, work: @escaping (@escaping (Result<Void, Error>) -> Void) -> Void) {
        actionInProgress = true
        work { result in
            DispatchQueue.main.async {
                actionInProgress = false
                switch result {
                case .success:
                    actionMessage = message
                    showActionAlert = true
                    loadReport()
                case .failure(let error):
                    actionMessage = error.localizedDescription
                    showActionAlert = true
                }
            }
        }
    }

    private func applyPermanentlyClosed(report: LocationReportSubmission) {
        runAction(message: "report.admin.action.applied".localized) { completion in
            overrideManager.applyOverride(locationName: report.locationName, permanentlyClosed: true) { result in
                switch result {
                case .success:
                    LocationReportManager.shared.updateReportStatus(
                        id: report.id,
                        status: .resolved,
                        adminNotes: adminNotes.isEmpty ? nil : adminNotes,
                        completion: completion
                    )
                case .failure(let error):
                    completion(.failure(error))
                }
            }
        }
    }

    private func setHoursOverride(report: LocationReportSubmission, hours: String) {
        runAction(message: "report.admin.action.applied".localized) { completion in
            overrideManager.applyOverride(
                locationName: report.locationName,
                hoursOverride: hours,
                completion: completion
            )
        }
    }

    private func restoreHours(report: LocationReportSubmission) {
        runAction(message: "report.admin.action.applied".localized) { completion in
            overrideManager.removeOverrideField(
                locationName: report.locationName,
                removeHoursOverride: true,
                completion: completion
            )
        }
    }

    private func undoAllOverrides(report: LocationReportSubmission) {
        runAction(message: "report.admin.action.applied".localized) { completion in
            overrideManager.clearAllOverrides(locationName: report.locationName, completion: completion)
        }
    }

    private func setSuppressImages(report: LocationReportSubmission, suppress: Bool) {
        runAction(message: "report.admin.action.applied".localized) { completion in
            overrideManager.applyOverride(
                locationName: report.locationName,
                suppressImages: suppress,
                completion: completion
            )
        }
    }

    private func deleteReport(_ report: LocationReportSubmission) {
        actionInProgress = true
        LocationReportManager.shared.deleteReport(id: report.id) { result in
            DispatchQueue.main.async {
                actionInProgress = false
                switch result {
                case .success: dismiss()
                case .failure(let error):
                    actionMessage = error.localizedDescription
                    showActionAlert = true
                }
            }
        }
    }

    private func updateStatus(report: LocationReportSubmission, status: LocationReportStatus) {
        runAction(message: "report.admin.action.updated".localized) { completion in
            LocationReportManager.shared.updateReportStatus(
                id: report.id,
                status: status,
                adminNotes: adminNotes,
                completion: completion
            )
        }
    }

    private func approveConfirmation(_ report: LocationReportSubmission) {
        runAction(message: "Information marked verified.") { completion in
            overrideManager.applyOverride(locationName: report.locationName, lastVerifiedAt: Date(), verificationSource: .communityReport) { result in
                switch result {
                case .success:
                    LocationReportManager.shared.updateReportStatus(id: report.id, status: .resolved, adminNotes: adminNotes.isEmpty ? nil : adminNotes, completion: completion)
                case .failure(let error): completion(.failure(error))
                }
            }
        }
    }
}
