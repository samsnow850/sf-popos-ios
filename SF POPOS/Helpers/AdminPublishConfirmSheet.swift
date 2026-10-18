//
//  AdminPublishConfirmSheet.swift
//  SF POPOS
//

import SwiftUI

struct AdminPublishConfirmation: Identifiable {
    let id = UUID()
    let title: String
    let beforeLines: [String]
    let afterLines: [String]
    let confirmButtonTitle: String
    let isDestructive: Bool
}

struct AdminPublishConfirmSheet: View {
    let confirmation: AdminPublishConfirmation
    let onPublish: () -> Void
    let onCancel: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(confirmation.beforeLines, id: \.self) { line in
                        Label(line, systemImage: "eye")
                            .font(.subheadline)
                    }
                } header: {
                    Text("report.admin.confirm.before".localized)
                }

                Section {
                    ForEach(confirmation.afterLines, id: \.self) { line in
                        Label(line, systemImage: "arrow.right.circle.fill")
                            .font(.subheadline)
                            .fontWeight(.medium)
                    }
                } header: {
                    Text("report.admin.confirm.after".localized)
                }

                Section {
                    Text("report.admin.confirm.undo_reminder".localized)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .listStyle(.insetGrouped)
            .modifier(SoftHeaderScrollEdgeModifier())
            .tint(.primary)
            .navigationTitle(confirmation.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("button.cancel".localized) {
                        onCancel()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(confirmation.confirmButtonTitle) {
                        onPublish()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(confirmation.isDestructive ? .red : .primary)
                    .tint(confirmation.isDestructive ? .red : .primary)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
