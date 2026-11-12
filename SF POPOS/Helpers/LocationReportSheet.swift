//
//  LocationReportSheet.swift
//  SF POPOS
//

import SwiftUI
import UIKit
import POPOSShared

struct LocationReportSheet: View {
    let location: POPOSLocation
    let onDismiss: () -> Void
    let onSubmitted: () -> Void

    @State private var selectedIssues: [String: Bool] = [:]
    @State private var notes = ""
    @State private var isSubmitting = false
    @State private var submitError: String?
    @FocusState private var notesAreFocused: Bool

    private let reportGreen = Color.primary

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(LocationReportIssueKey.allKeys, id: \.self) { key in
                        Toggle(isOn: binding(for: key)) {
                            Label {
                                Text(issueLabel(for: key))
                                    .fixedSize(horizontal: false, vertical: true)
                            } icon: {
                                Image(systemName: issueIcon(for: key))
                                    .foregroundStyle(.primary)
                            }
                        }
                        .tint(Color("AccentColor"))
                        .accessibilityLabel(issueLabel(for: key))
                    }
                } header: {
                    Text("report.subtitle".localized)
                        .textCase(nil)
                } footer: {
                    Text("report.select_issue_hint".localized)
                }

                Section {
                    notesSection
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)

                Section {
                    privacyNotice
                    errorMessage
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            .listSectionSpacing(.compact)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("report.title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    cancelControl
                        .disabled(isSubmitting)
                }
                ToolbarItem(placement: .confirmationAction) {
                    submitButton
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("button.done".localized) {
                        notesAreFocused = false
                    }
                }
            }
        }
        .interactiveDismissDisabled()
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
    }

    private var hasChanges: Bool {
        hasSelectedIssue || !notes.isEmpty
    }

    @ViewBuilder
    private var cancelControl: some View {
        if hasChanges {
            Menu {
                Text("report.discard_confirmation".localized)
                Divider()
                Button(role: .destructive, action: onDismiss) {
                    Label {
                        Text("report.discard".localized)
                    } icon: {
                        discardIcon
                    }
                }
                Button {} label: {
                    Label("report.keep_editing".localized, systemImage: "pencil")
                }
            } label: {
                Text("button.cancel".localized)
            }
        } else {
            Button("button.cancel".localized, action: onDismiss)
        }
    }

    private var discardIcon: Image {
        let symbol = UIImage(systemName: "trash")?.withTintColor(.systemRed, renderingMode: .alwaysOriginal)
        return symbol.map { Image(uiImage: $0) } ?? Image(systemName: "trash")
    }

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("report.notes.label".localized)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            TextField("report.notes.placeholder".localized, text: $notes, axis: .vertical)
                .lineLimit(3...6)
                .focused($notesAreFocused)
                .padding(14)
                .frame(minHeight: 82, alignment: .topLeading)
                .background(Color(.systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(notesAreFocused ? reportGreen : Color(.separator).opacity(0.65), lineWidth: notesAreFocused ? 1.5 : 1)
                }
                .animation(.easeOut(duration: 0.18), value: notesAreFocused)
        }
    }

    private var privacyNotice: some View {
        Label {
            Text("report.device_notice".localized)
        } icon: {
            Image(systemName: "lock")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 2)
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

    private var submitButton: some View {
        Button(action: submitReport) {
            HStack(spacing: 6) {
                if isSubmitting {
                    ProgressView()
                }
                Text((isSubmitting ? "report.sending_short" : "report.submit_short").localized)
            }
        }
        .tint(reportGreen)
        .disabled(isSubmitting || !hasSelectedIssue)
        .accessibilityLabel((isSubmitting ? "report.submitting" : "report.submit").localized)
        .accessibilityIdentifier("report-submit")
    }

    private var hasSelectedIssue: Bool {
        selectedIssues.values.contains(true)
    }

    private func binding(for key: String) -> Binding<Bool> {
        Binding(
            get: { selectedIssues[key] ?? false },
            set: { selectedIssues[key] = $0 }
        )
    }

    private func issueLabel(for key: String) -> String {
        locationReportIssueLabel(for: key)
    }

    private func issueIcon(for key: String) -> String {
        switch key {
        case "closedDuringVisit":
            return "lock.square"
        case "placeNoLongerExists":
            return "building.2"
        case "imagesInaccurate":
            return "photo"
        case "imagesInappropriate":
            return "exclamationmark.circle"
        case "imagesNotRelated":
            return "link"
        case "hoursIncorrect":
            return "clock"
        case "addressIncorrect":
            return "mappin"
        case "amenitiesIncorrect":
            return "fork.knife"
        default:
            return "exclamationmark.bubble"
        }
    }

    private func submitReport() {
        guard hasSelectedIssue else { return }
        isSubmitting = true
        submitError = nil

        let user = AuthManager.shared.user
        let report = LocationReportSubmission(
            locationName: location.name,
            locationId: location.id.uuidString,
            locationAddressSnapshot: location.address,
            locationHoursSnapshot: LocationOverrides.effectiveHours(for: location),
            issues: selectedIssues,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notes,
            reporterUserId: user?.uid,
            reporterEmail: user?.email
        )

        LocationReportManager.shared.submitReport(report) { result in
            DispatchQueue.main.async {
                isSubmitting = false
                switch result {
                case .success:
                    onSubmitted()
                case .failure(let error):
                    submitError = error.localizedDescription
                }
            }
        }
    }
}

func locationReportIssueLabel(for key: String) -> String {
    switch key {
    case "closedDuringVisit":
        return "report.issue.closed_during_visit".localized
    case "placeNoLongerExists":
        return "report.issue.place_no_longer_exists".localized
    case "imagesInaccurate":
        return "report.issue.images_inaccurate".localized
    case "imagesInappropriate":
        return "report.issue.images_inappropriate".localized
    case "imagesNotRelated":
        return "report.issue.images_not_related".localized
    case "hoursIncorrect":
        return "report.issue.hours_incorrect".localized
    case "addressIncorrect":
        return "report.issue.address_incorrect".localized
    case "amenitiesIncorrect":
        return "report.issue.amenities_incorrect".localized
    default:
        return key
    }
}
