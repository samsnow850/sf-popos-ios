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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("report.subtitle".localized)
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    VStack(spacing: 0) {
                        ForEach(LocationReportIssueKey.allKeys, id: \.self) { key in
                            Toggle(isOn: binding(for: key)) {
                                Text(issueLabel(for: key))
                                    .font(.subheadline)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            if key != LocationReportIssueKey.allKeys.last {
                                Divider()
                                    .padding(.leading, 16)
                            }
                        }
                    }
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    VStack(alignment: .leading, spacing: 6) {
                        Text("report.notes.label".localized)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        TextField("report.notes.placeholder".localized, text: $notes, axis: .vertical)
                            .lineLimit(2...4)
                            .textFieldStyle(.roundedBorder)
                    }

                    Text("report.device_notice".localized)
                        .font(.caption2)
                        .foregroundColor(.secondary)

                    if let submitError {
                        Text(submitError)
                            .font(.caption)
                            .foregroundColor(.red)
                    }

                    Button(action: submitReport) {
                        Group {
                            if isSubmitting {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text("report.submit".localized)
                                    .fontWeight(.semibold)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .disabled(isSubmitting || !hasSelectedIssue)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("report.title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("button.cancel".localized) {
                        onDismiss()
                    }
                    .disabled(isSubmitting)
                }
            }
        }
        .presentationDetents([.medium, .large])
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
