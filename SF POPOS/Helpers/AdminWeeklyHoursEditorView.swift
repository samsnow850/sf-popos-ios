//
//  AdminWeeklyHoursEditorView.swift
//  SF POPOS
//

import SwiftUI
import POPOSShared

struct AdminWeeklyHoursEditorView: View {
    @Binding var schedule: POPOSWeeklyHoursSchedule
    let onDone: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                WeeklyHoursToggleEditor(schedule: $schedule)
                    .padding(16)
            }
            .modifier(SoftHeaderScrollEdgeModifier())
            .background(Color(.systemGroupedBackground))
            .navigationTitle("report.admin.hours.editor.title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("button.cancel".localized) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("button.done".localized) {
                        dismiss()
                        DispatchQueue.main.async {
                            onDone()
                        }
                    }
                    .fontWeight(.semibold)
                }
            }
            .tint(.primary)
        }
    }
}
