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
    @State private var showDownloadConfirmation = false

    var body: some View {
        Section {
            HStack {
                Label {
                    Text("Download Sections")
                } icon: {
                    Image(systemName: "square.grid.2x2")
                }

                Spacer(minLength: 12)

                // Matches the trailing control of the `.menu` pickers above (Theme, Default
                // Map, Language): only this label is tappable, never the whole row.
                Menu {
                    Button {
                        pack.selectedGuideAreas = []
                    } label: {
                        Label(
                            "Full city",
                            systemImage: pack.selectedGuideAreas.isEmpty ? "checkmark" : ""
                        )
                    }

                    Section {
                        ForEach(AreaFilter.allCases.filter { $0 != .all }, id: \.self) { area in
                            Button {
                                toggleGuideArea(area)
                            } label: {
                                Label(
                                    area.localizedTitle,
                                    systemImage: pack.selectedGuideAreas.contains(area) ? "checkmark" : ""
                                )
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(selectedAreaSummary)
                            .lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.footnote)
                    }
                    .foregroundStyle(Color.accentColor)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(pack.isDownloading)
                .accessibilityLabel("Download sections")
                .accessibilityValue(selectedAreaSummary)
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
        .neutralAlerts { host in
            host
                .alert(
                    "Download offline guide?",
                    isPresented: $showDownloadConfirmation
                ) {
                    Button("settings.offline_photos.download".localized) {
                        pack.startDownload()
                    }
                    Button("button.cancel".localized, role: .cancel) {}
                } message: {
                    Text(downloadConfirmationMessage)
                }
        }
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

    private var selectedAreaSummary: String {
        guard !pack.selectedGuideAreas.isEmpty else { return "Full city" }
        if pack.selectedGuideAreas.count == 1 {
            return pack.selectedGuideAreas.first?.localizedTitle ?? "Full city"
        }
        return "\(pack.selectedGuideAreas.count) areas"
    }

    private var selectedAreaList: String {
        pack.selectedGuideAreas.map(\.localizedTitle).sorted().formatted(.list(type: .and))
    }

    private var downloadConfirmationMessage: String {
        var parts: [String] = [
            pack.selectedGuideAreas.isEmpty
                ? "Place details and photos for the full city will be saved on this device."
                : "Place details and photos for \(selectedAreaList) will be saved on this device."
        ]

        let bytes = pack.pendingDownloadBytes > 0 ? pack.pendingDownloadBytes : pack.estimatedTotalBytes
        if bytes > 0 {
            parts.append("settings.offline_photos.estimated_size".localized(
                with: OfflineImageFormatting.byteSize(bytes)
            ))
        }

        if !pack.selectedGuideAreas.isEmpty, pack.hasAnyDownloadedFiles {
            parts.append("Downloaded files outside these sections are removed when the download finishes.")
        }

        return parts.joined(separator: "\n\n")
    }

    private func toggleGuideArea(_ area: AreaFilter) {
        var next = pack.selectedGuideAreas
        if !next.insert(area).inserted {
            next.remove(area)
        }
        pack.selectedGuideAreas = next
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
        downloadButton(
            title: "settings.offline_photos.title".localized,
            detail: pack.estimatedTotalBytes > 0
                ? OfflineImageFormatting.byteSize(pack.estimatedTotalBytes)
                : nil
        )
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

        downloadButton(
            title: "settings.offline_photos.resume".localized,
            detail: pack.pendingDownloadBytes > 0
                ? OfflineImageFormatting.byteSize(pack.pendingDownloadBytes)
                : nil,
            confirms: false
        )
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
            downloadButton(
                title: "settings.offline_photos.update".localized,
                detail: pack.pendingDownloadBytes > 0
                    ? OfflineImageFormatting.byteSize(pack.pendingDownloadBytes)
                    : nil
            )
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

    /// The one control that actually starts a download. Prominent and full width so it
    /// reads as an action rather than another list row; `confirms` adds the alert that
    /// spells out what gets saved (and what gets removed) before anything is fetched.
    private func downloadButton(title: String, detail: String? = nil, confirms: Bool = true) -> some View {
        Button {
            if confirms {
                showDownloadConfirmation = true
            } else {
                pack.startDownload()
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "arrow.down.circle.fill")
                    .imageScale(.large)
                Text(title)
                    .multilineTextAlignment(.leading)
                if let detail {
                    Spacer(minLength: 8)
                    Text(detail)
                        .font(.subheadline)
                        .opacity(0.8)
                }
            }
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .tint(.accentColor)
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
        .neutralAlerts { host in
            host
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
