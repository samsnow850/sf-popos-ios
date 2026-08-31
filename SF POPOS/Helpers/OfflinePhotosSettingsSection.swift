//
//  OfflinePhotosSettingsSection.swift
//  SF POPOS
//
//  The "Offline photos" section of Settings. All state comes from `OfflinePhotoPackManager`;
//  this file only decides what to show for each state.
//

import SwiftUI
import POPOSShared

struct OfflinePhotosSettingsSection: View {
    @ObservedObject private var pack = OfflinePhotoPackManager.shared
    @ObservedObject private var network = POPOSNetworkMonitor.shared
    @State private var showRemoveConfirmation = false
    @State private var pendingGuideAreas: Set<AreaFilter>?

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("Offline San Francisco guide").fontWeight(.semibold)
                Text(pack.selectedGuideAreas.isEmpty ? "Full city" : pack.selectedGuideAreas.map(\.localizedTitle).sorted().joined(separator: ", ")).font(.caption).foregroundStyle(.secondary)
                Menu("Choose guide scope") {
                    Button("Full city") { pendingGuideAreas = [] }
                    ForEach(AreaFilter.allCases.filter { $0 != .all }, id: \.self) { area in
                        Button { var next = pack.selectedGuideAreas; if !next.insert(area).inserted { next.remove(area) }; pendingGuideAreas = next } label: { Label(area.localizedTitle, systemImage: pack.selectedGuideAreas.contains(area) ? "checkmark" : "") }
                    }
                }
            }
            switch pack.status {
            case .loading:
                loadingRow
            case .downloading, .cancelling:
                downloadingRows
            case .notDownloaded:
                offerRows
            case .incomplete:
                incompleteRows
            case .complete:
                downloadedRows(showsUpdateBanner: false)
            case .updateAvailable:
                downloadedRows(showsUpdateBanner: true)
            }

            if pack.hasFailures {
                failureRows
            }

            if let blocker = pack.blocker {
                messageRow(blocker.message, systemImage: "exclamationmark.triangle.fill", tint: .orange)
            }

            if let errorMessage = pack.errorMessage {
                messageRow(errorMessage, systemImage: "exclamationmark.circle.fill", tint: .red)
            }

            if !pack.isDownloading {
                Toggle(isOn: $pack.restrictToWiFi) {
                    Label {
                        Text("settings.offline_photos.wifi_only".localized)
                    } icon: {
                        Image(systemName: "wifi")
                    }
                }
            }
        } header: {
            Text("settings.offline_photos.header".localized)
                .textCase(nil)
        }
        .task {
            network.start()
            await pack.refreshState()
        }
        .onChange(of: pack.selectedGuideAreas) { _, _ in Task { await pack.refreshState() } }
        .poposProgressAlert(
            config: downloadAlertConfiguration,
            isPresented: downloadAlertIsPresented,
            progress: downloadProgress
        ) {
            Button("button.cancel".localized, role: .cancel) {
                pack.cancelDownload()
            }
        }
        .confirmationDialog("Change offline guide scope?", isPresented: Binding(get: { pendingGuideAreas != nil }, set: { if !$0 { pendingGuideAreas = nil } }), titleVisibility: .visible) {
            Button("Change scope") { if let pendingGuideAreas { pack.selectedGuideAreas = pendingGuideAreas }; pendingGuideAreas = nil }
            Button("Cancel", role: .cancel) { pendingGuideAreas = nil }
        } message: { Text("Files outside the new scope are removed only after you confirm and update the guide.") }
    }

    private var downloadAlertConfiguration: POPOSProgressAlertConfiguration {
        POPOSProgressAlertConfiguration(
            tint: .accentColor,
            title: "settings.offline_photos.downloading".localized,
            message: "settings.offline_photos.progress_files".localized(
                with: pack.progress.finishedFileCount,
                pack.progress.totalFileCount
            )
        )
    }

    private var downloadAlertIsPresented: Binding<Bool> {
        Binding(
            get: { pack.status == .downloading },
            set: { isPresented in
                if !isPresented, pack.status == .downloading {
                    pack.cancelDownload()
                }
            }
        )
    }

    private var downloadProgress: Binding<Double> {
        Binding(
            get: { pack.progress.fractionCompleted },
            set: { _ in }
        )
    }

    // MARK: - States

    private var loadingRow: some View {
        HStack(spacing: 12) {
            ProgressView()
            Text("settings.offline_photos.checking".localized)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var offerRows: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text("settings.offline_photos.title".localized)
                    .fontWeight(.semibold)
            } icon: {
                Image(systemName: "arrow.down.circle")
            }
            Text("settings.offline_photos.description".localized)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if pack.estimatedTotalBytes > 0 {
                Text("settings.offline_photos.estimated_size".localized(
                    with: OfflineImageFormatting.byteSize(pack.estimatedTotalBytes)
                ))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)

        downloadButton(titleKey: "settings.offline_photos.download")
    }

    @ViewBuilder
    private var incompleteRows: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text("settings.offline_photos.incomplete_title".localized)
                    .fontWeight(.semibold)
            } icon: {
                Image(systemName: "exclamationmark.arrow.circlepath")
            }
            Text("settings.offline_photos.incomplete_detail".localized(
                with: pack.downloadedFileCount, pack.totalFileCount
            ))
            .font(.subheadline)
            .foregroundStyle(.secondary)
            if pack.pendingDownloadBytes > 0 {
                Text("settings.offline_photos.remaining_size".localized(
                    with: OfflineImageFormatting.byteSize(pack.pendingDownloadBytes)
                ))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)

        downloadButton(titleKey: "settings.offline_photos.resume")
        removeButton
    }

    @ViewBuilder
    private func downloadedRows(showsUpdateBanner: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text("settings.offline_photos.downloaded_title".localized)
                    .fontWeight(.semibold)
            } icon: {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
            if let date = pack.lastCompletedAt {
                Text("settings.offline_photos.updated".localized(with: OfflineImageFormatting.updatedDate(date)))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Text("settings.offline_photos.usage".localized(with: OfflineImageFormatting.byteSize(pack.usageBytes)))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if showsUpdateBanner {
                Text(updateAvailableText)
                    .font(.subheadline)
                    .foregroundStyle(.blue)
            }
        }
        .padding(.vertical, 2)

        if showsUpdateBanner {
            downloadButton(titleKey: "settings.offline_photos.update")
        }

        Button {
            Task { await pack.checkForUpdates() }
        } label: {
            HStack {
                Label("settings.offline_photos.check_updates".localized, systemImage: "arrow.triangle.2.circlepath")
                if pack.isCheckingForUpdates {
                    Spacer()
                    ProgressView()
                }
            }
        }
        .disabled(pack.isCheckingForUpdates)

        removeButton
    }

    private var updateAvailableText: String {
        guard pack.pendingDownloadBytes > 0 else {
            return "settings.offline_photos.update_available".localized
        }
        return "settings.offline_photos.update_size".localized(
            with: OfflineImageFormatting.byteSize(pack.pendingDownloadBytes)
        )
    }

    @ViewBuilder
    private var downloadingRows: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("settings.offline_photos.downloading".localized)
                .fontWeight(.semibold)

            Text("settings.offline_photos.progress_files".localized(
                with: pack.progress.finishedFileCount, pack.progress.totalFileCount
            ))
            .font(.subheadline)
            .foregroundStyle(.secondary)

            if pack.progress.totalBytes > 0 {
                Text("settings.offline_photos.progress_bytes".localized(
                    with: OfflineImageFormatting.byteSize(pack.progress.downloadedBytes),
                    OfflineImageFormatting.byteSize(pack.progress.totalBytes)
                ))
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("settings.offline_photos.downloading".localized)
        .accessibilityValue("settings.offline_photos.a11y.progress".localized(
            with: pack.progress.finishedFileCount,
            pack.progress.totalFileCount,
            OfflineImageFormatting.percent(pack.progress.fractionCompleted)
        ))

        Button(role: .destructive) {
            pack.cancelDownload()
        } label: {
            HStack {
                Label("button.cancel".localized, systemImage: "stop.circle")
                    .foregroundStyle(.red)
                if pack.status == .cancelling {
                    Spacer()
                    ProgressView()
                }
            }
        }
        .disabled(pack.status == .cancelling)
    }

    @ViewBuilder
    private var failureRows: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("settings.offline_photos.failed_header".localized(with: pack.failures.count))
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(.orange)
            ForEach(pack.failures.prefix(5)) { failure in
                Text("• \(failure.locationName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if pack.failures.count > 5 {
                Text("settings.offline_photos.failed_more".localized(with: pack.failures.count - 5))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)

        if !pack.isDownloading {
            Button {
                pack.retryFailedDownloads()
            } label: {
                Label("settings.offline_photos.retry_failed".localized, systemImage: "arrow.clockwise")
            }
        }
    }

    // MARK: - Buttons

    private func downloadButton(titleKey: String) -> some View {
        Button {
            pack.startDownload()
        } label: {
            Label(titleKey.localized, systemImage: "arrow.down.circle.fill")
        }
        .disabled(!pack.canStartDownload)
    }

    private var removeButton: some View {
        Button(role: .destructive) {
            showRemoveConfirmation = true
        } label: {
            Label("settings.offline_photos.remove".localized, systemImage: "trash")
                .foregroundStyle(.red)
        }
        .disabled(!pack.hasAnyDownloadedFiles)
        .alert(
            "settings.offline_photos.remove_confirm_title".localized,
            isPresented: $showRemoveConfirmation
        ) {
            Button("settings.offline_photos.remove_confirm_button".localized, role: .destructive) {
                Task { await pack.removeDownload() }
            }
            Button("button.cancel".localized, role: .cancel) {}
        } message: {
            Text("settings.offline_photos.remove_confirm_message".localized)
        }
    }

    private func messageRow(_ message: String, systemImage: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: systemImage)
                .foregroundStyle(tint)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
    }
}
