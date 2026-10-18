//
//  LocationReportSheet.swift
//  SF POPOS
//

import SwiftUI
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
            VStack(spacing: 0) {
                reportNavigationBar

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("report.subtitle".localized)
                            .font(.title3)
                            .foregroundStyle(.secondary)

                        issuePicker
                            .padding(.top, -6)
                        notesSection
                        privacyNotice
                        errorMessage
                        submitButton
                            .padding(.top, -3)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 12)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .background(Color(.systemBackground))
            .toolbar(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("button.done".localized) {
                        notesAreFocused = false
                    }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var reportNavigationBar: some View {
        ZStack {
            Text("report.title".localized)
                .font(.headline)

            HStack {
                Button("button.cancel".localized) {
                    onDismiss()
                }
                .font(.body)
                .foregroundStyle(reportGreen)
                .disabled(isSubmitting)

                Spacer()
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 68)
    }

    private var issuePicker: some View {
        VStack(spacing: 0) {
            ForEach(Array(LocationReportIssueKey.allKeys.enumerated()), id: \.element) { index, key in
                IssueToggleRow(
                    title: issueLabel(for: key),
                    systemImage: issueIcon(for: key),
                    isOn: binding(for: key),
                    tint: reportGreen
                )

                if index < LocationReportIssueKey.allKeys.count - 1 {
                    Divider()
                        .padding(.leading, 62)
                }
            }
        }
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 14, y: 5)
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
                .frame(height: 82, alignment: .topLeading)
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
            ZStack {
                Text("report.submit".localized)
                    .font(.headline)
                    .opacity(isSubmitting ? 0 : 1)

                if isSubmitting {
                    ProgressView()
                        .tint(Color(.systemBackground))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 42)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 16))
        .tint(reportGreen)
        .disabled(isSubmitting)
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

private struct IssueToggleRow: View {
    let title: String
    let systemImage: String
    @Binding var isOn: Bool
    let tint: Color

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(tint)
                    .frame(width: 36, height: 36)
                    .background(tint.opacity(0.11))
                    .clipShape(Circle())

                Text(title)
                    .font(.system(size: 14.5))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(1)
                    .minimumScaleFactor(0.88)
            }
        }
        .toggleStyle(.switch)
        .tint(Color("AccentColor"))
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .accessibilityLabel(title)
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
