//
//  InAppNotificationsListView.swift
//  SF POPOS
//

import SwiftUI

struct InAppNotificationsListView: View {
    @ObservedObject private var notificationManager = InAppNotificationManager.shared
    @ObservedObject private var authManager = AuthManager.shared

    @State private var selectedNotification: InAppNotificationItem?

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }

    var body: some View {
        Group {
            if notificationManager.notifications.isEmpty {
                ContentUnavailableView {
                    Label("notifications.list.empty".localized, systemImage: "bell.slash")
                } description: {
                    Text("notifications.list.empty.message".localized)
                }
            } else {
                List {
                    ForEach(notificationManager.notifications) { item in
                        Button {
                            selectedNotification = item
                            Task { await markRead(item) }
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: icon(for: item.type))
                                    .font(.title3)
                                    .foregroundStyle(color(for: item.type))
                                    .frame(width: 28)

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(item.title)
                                            .font(.headline)
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        if !item.read {
                                            Circle()
                                                .fill(Color.accentColor)
                                                .frame(width: 8, height: 8)
                                        }
                                    }
                                    Text(item.body)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.leading)
                                    Text(dateFormatter.string(from: item.createdAt))
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .sheet(item: $selectedNotification) { item in NotificationDetailSheet(item: item) }
        .navigationTitle("notifications.list.title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .hideTabBarWhenVisible()
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            if notificationManager.unreadCount > 0 {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("notifications.mark_all_read".localized) {
                        Task { await markAllRead() }
                    }
                    .tint(.primary)
                }
            }
        }
    }

    private func markRead(_ item: InAppNotificationItem) async {
        guard let uid = authManager.user?.uid, !item.read else { return }
        await notificationManager.markRead(id: item.id, userId: uid)
    }

    private func markAllRead() async {
        guard let uid = authManager.user?.uid else { return }
        await notificationManager.markAllRead(userId: uid)
    }

    private func icon(for type: InAppNotificationType) -> String {
        switch type {
        case .contributionApproved: return "checkmark.circle.fill"
        case .contributionDenied: return "xmark.circle.fill"
        case .contributionPartial: return "exclamationmark.circle.fill"
        case .submissionReceived: return "tray.fill"
        case .reportResolved: return "checkmark.circle.fill"
        case .reportDismissed: return "text.bubble.fill"
        case .inactivityReminder: return "leaf.fill"
        }
    }

    private func color(for type: InAppNotificationType) -> Color {
        switch type {
        case .contributionApproved: return .green
        case .contributionDenied: return .red
        case .contributionPartial: return .orange
        case .reportResolved: return .green
        case .submissionReceived, .reportDismissed, .inactivityReminder: return .primary
        }
    }
}
