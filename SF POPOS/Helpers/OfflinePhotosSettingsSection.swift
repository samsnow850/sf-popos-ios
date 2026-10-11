//
//  OfflinePhotosSettingsSection.swift
//  SF POPOS
//
//  Settings entry and dedicated offline guide screen. State comes from `OfflinePhotoPackManager`;
//  this file only decides what to show for each state.
//

import POPOSShared
import SwiftUI

struct OfflinePhotosSettingsSection: View {
    var body: some View {
        Section {
            NavigationLink(destination: OfflineGuideView()) {
                Label {
                    Text("settings.offline_guide.title".localized)
                } icon: {
                    Image(systemName: "arrow.down.circle")
                        .foregroundStyle(Color.primary)
                }
            }
        }
    }
}

struct OfflineGuideView: View {
    @ObservedObject private var pack = OfflinePhotoPackManager.shared
    @ObservedObject private var network = POPOSNetworkMonitor.shared
    @State private var deviceStorage: OfflineDeviceStorage?
    @Environment(\.scenePhase) private var scenePhase
    @State private var showRemoveConfirmation = false
    @State private var showDownloadConfirmation = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(spacing: 12) {
                    Image(systemName: "map")
                        .font(.system(size: 36, weight: .regular))
                        .foregroundStyle(Color.primary)
                        .accessibilityHidden(true)
                    Text(
                        pack.status == .complete || pack.status == .updateAvailable
                            ? "settings.offline_guide.ready".localized : "settings.offline_guide.explore".localized
                    )
                    .font(.title2.bold())
                    Text("settings.offline_guide.description".localized)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)

                deviceStorageCard

                VStack(spacing: 0) {
                    HStack {
                        Label {
                            Text("settings.offline_guide.area".localized)
                        } icon: {
                            Image(systemName: "square.grid.2x2")
                                .foregroundStyle(Color.primary)
                        }

                        Spacer(minLength: 12)

                        // Keep area selection consistent with the menu pickers in Settings.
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
                                    .multilineTextAlignment(.trailing)
                                Image(systemName: "chevron.up.chevron.down")
                                    .foregroundStyle(Color.primary)
                                    .font(.footnote)
                            }
                            .foregroundStyle(Color.primary)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .disabled(pack.isDownloading)
                        .accessibilityLabel("Download sections")
                        .accessibilityValue(selectedAreaSummary)
                    }

                    Divider()
                        .padding(.vertical, 12)
                    Toggle(isOn: $pack.restrictToWiFi) {
                        Label {
                            Text("settings.offline_photos.wifi_only".localized)
                        } icon: {
                            Image(systemName: "wifi")
                                .foregroundStyle(Color.primary)
                        }
                    }
                    .disabled(pack.isDownloading)
                }
                .padding(16)
                .background(
                    Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))

                Text("settings.offline_guide.options_detail".localized)
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 16) {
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

                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            }
            .padding(20)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .hideTabBarWhenVisible()
        .navigationTitle("settings.offline_guide.title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .tint(Color.primary)
        .onAppear { pack.downloadPageDidAppear() }
        .task {
            network.start()
            await pack.refreshState()
        }
        .task(id: pack.usageBytes) { refreshDeviceStorage() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshDeviceStorage() }
        }
        .onDisappear { pack.downloadPageDidDisappear() }
        .onChange(of: pack.selectedGuideAreas) { _, _ in Task { await pack.refreshState() } }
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

    private func refreshDeviceStorage() {
        deviceStorage = OfflineDeviceStorage.read()
    }

    private var deviceStorageCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("settings.offline_storage.title".localized, systemImage: "internaldrive")
                .font(.headline)

            if let storage = deviceStorage {
                Text("settings.offline_storage.capacity".localized(
                    with: OfflineImageFormatting.byteSize(storage.availableBytes),
                    OfflineImageFormatting.byteSize(storage.totalBytes)
                ))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .monospacedDigit()

                GeometryReader { geometry in
                    let offline = min(max(pack.usageBytes, 0), storage.usedBytes)
                    let other = storage.usedBytes - offline
                    HStack(spacing: 0) {
                        Rectangle().fill(Color.primary)
                            .frame(width: geometry.size.width * CGFloat(offline) / CGFloat(storage.totalBytes))
                        Rectangle().fill(Color.primary.opacity(0.3))
                            .frame(width: geometry.size.width * CGFloat(other) / CGFloat(storage.totalBytes))
                        Rectangle().fill(Color.primary.opacity(0.08))
                    }
                    .clipShape(Capsule())
                }
                .frame(height: 10)
                .accessibilityHidden(true)

                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 16) { storageLegend(storage) }
                    VStack(alignment: .leading, spacing: 10) { storageLegend(storage) }
                }
            } else {
                Text("settings.offline_storage.unavailable".localized)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private func storageLegend(_ storage: OfflineDeviceStorage) -> some View {
        let offline = min(max(pack.usageBytes, 0), storage.usedBytes)
        storageLegendItem("settings.offline_storage.photos".localized, bytes: offline, opacity: 1)
        storageLegendItem("settings.offline_storage.other".localized, bytes: storage.usedBytes - offline, opacity: 0.3)
        storageLegendItem("settings.offline_storage.available".localized, bytes: storage.availableBytes, opacity: 0.08)
    }

    private func storageLegendItem(_ title: String, bytes: Int64, opacity: Double) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Circle().fill(Color.primary.opacity(opacity))
                .frame(width: 7, height: 7)
                .padding(.top, 4)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                Text(OfflineImageFormatting.byteSize(bytes)).monospacedDigit()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityElement(children: .combine)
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
        if pack.estimatedTotalBytes > 0 {
            Text("settings.offline_photos.estimated_size".localized(
                with: OfflineImageFormatting.byteSize(pack.estimatedTotalBytes)
            ))
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        downloadButton(title: "settings.offline_guide.download".localized)
    }

    @ViewBuilder
    private var incompleteRows: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text("settings.offline_photos.incomplete_title".localized)
                    .fontWeight(.semibold)
            } icon: {
                Image(systemName: "exclamationmark.arrow.circlepath")
                        .foregroundStyle(Color.primary)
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
                    .foregroundStyle(Color.primary)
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
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)

        if showsUpdateBanner {
            downloadButton(
                title: "settings.offline_guide.update".localized,
                detail: pack.pendingDownloadBytes > 0
                    ? OfflineImageFormatting.byteSize(pack.pendingDownloadBytes)
                    : nil
            )
        }

        Button {
            Task { await pack.checkForUpdates() }
        } label: {
            HStack {
                Label {
                    Text("settings.offline_photos.check_updates".localized)
                } icon: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .foregroundStyle(Color.primary)
                }
                Spacer()
                if pack.isCheckingForUpdates {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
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

            ProgressView(value: pack.progress.fractionCompleted)
                .tint(Color.primary)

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
                Label {
                    Text("button.cancel".localized)
                } icon: {
                    Image(systemName: "stop.circle")
                }
                    .foregroundStyle(.red)
                Spacer()
                if pack.status == .cancelling {
                    ProgressView()
                }
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .tint(.red)
        .disabled(pack.status == .cancelling)

        Text("settings.offline_guide.keep_browsing".localized)
            .font(.footnote)
            .foregroundStyle(.secondary)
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
                Label {
                    Text("settings.offline_photos.retry_failed".localized)
                } icon: {
                    Image(systemName: "arrow.clockwise")
                        .foregroundStyle(Color.primary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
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
                Image(systemName: "arrow.down.circle")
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
            .foregroundStyle(Color(uiColor: .systemBackground))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .tint(Color.primary)
        .disabled(!pack.canStartDownload)
    }

    private var removeButton: some View {
        Button(role: .destructive) {
            showRemoveConfirmation = true
        } label: {
            Label {
                Text("settings.offline_photos.remove".localized)
            } icon: {
                Image(systemName: "trash")
                    .foregroundStyle(.red)
            }
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .tint(.red)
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

/// Local capacity information for the volume containing this app's downloaded files.
private struct OfflineDeviceStorage {
    let totalBytes: Int64
    let availableBytes: Int64
    var usedBytes: Int64 { totalBytes - availableBytes }

    static func read() -> Self? {
        guard let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first,
              let values = try? directory.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityKey]),
              let total = values.volumeTotalCapacity, total > 0,
              let available = values.volumeAvailableCapacity else { return nil }
        return Self(totalBytes: Int64(total), availableBytes: min(max(Int64(available), 0), Int64(total)))
    }
}
