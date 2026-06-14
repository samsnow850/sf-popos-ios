//
//  AdminWeeklyHoursEditorView.swift
//  SF POPOS
//

import SwiftUI
import POPOSShared

private enum DayHoursMode: String, CaseIterable, Identifiable {
    case closed
    case open24Hours
    case custom

    var id: String { rawValue }

    var label: String {
        switch self {
        case .closed: return "report.admin.hours.mode.closed".localized
        case .open24Hours: return "report.admin.hours.mode.open_24_7".localized
        case .custom: return "report.admin.hours.mode.custom".localized
        }
    }
}

struct AdminWeeklyHoursEditorView: View {
    @Binding var schedule: POPOSWeeklyHoursSchedule
    let onDone: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var dayModes: [DayHoursMode] = Array(repeating: .closed, count: 7)
    @State private var openDates: [Date] = Array(repeating: POPOSWeeklyHoursSchedule.date(fromMinutes: 8 * 60), count: 7)
    @State private var closeDates: [Date] = Array(repeating: POPOSWeeklyHoursSchedule.date(fromMinutes: 18 * 60), count: 7)

    var body: some View {
        NavigationStack {
            List {
                copyActionsSection

                ForEach(0..<7, id: \.self) { index in
                    daySection(index: index)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("report.admin.hours.editor.title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("button.cancel".localized) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("button.done".localized) {
                        commitSchedule()
                        dismiss()
                        DispatchQueue.main.async {
                            onDone()
                        }
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear { loadFromSchedule() }
        }
    }

    private var copyActionsSection: some View {
        Section {
            Button {
                copyMondayToWeekdays()
            } label: {
                Label("report.admin.hours.copy_mon_weekdays".localized, systemImage: "doc.on.doc")
            }
            Button {
                copyMondayToAllDays()
            } label: {
                Label("report.admin.hours.copy_mon_all".localized, systemImage: "doc.on.doc.fill")
            }
        } header: {
            Text("report.admin.hours.copy_section".localized)
        }
    }

    @ViewBuilder
    private func daySection(index: Int) -> some View {
        Section {
            Picker("report.admin.hours.mode.label".localized, selection: $dayModes[index]) {
                ForEach(DayHoursMode.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }

            if dayModes[index] == .custom {
                DatePicker(
                    "report.admin.hours.opens".localized,
                    selection: $openDates[index],
                    displayedComponents: .hourAndMinute
                )
                DatePicker(
                    "report.admin.hours.closes".localized,
                    selection: $closeDates[index],
                    displayedComponents: .hourAndMinute
                )
            }
        } header: {
            Text(localizedDayName(index))
        }
    }

    private func localizedDayName(_ index: Int) -> String {
        let keys = [
            "day.sunday", "day.monday", "day.tuesday", "day.wednesday",
            "day.thursday", "day.friday", "day.saturday"
        ]
        return keys[index].localized
    }

    private func loadFromSchedule() {
        for index in 0..<7 {
            switch schedule.days[index] {
            case .closed:
                dayModes[index] = .closed
            case .open24Hours:
                dayModes[index] = .open24Hours
            case .timeRange(let open, let close):
                dayModes[index] = .custom
                openDates[index] = POPOSWeeklyHoursSchedule.date(fromMinutes: open)
                closeDates[index] = POPOSWeeklyHoursSchedule.date(fromMinutes: close)
            }
        }
    }

    private func commitSchedule() {
        var days: [POPOSDayHours] = []
        for index in 0..<7 {
            switch dayModes[index] {
            case .closed:
                days.append(.closed)
            case .open24Hours:
                days.append(.open24Hours)
            case .custom:
                let open = POPOSWeeklyHoursSchedule.minutes(from: openDates[index])
                let close = POPOSWeeklyHoursSchedule.minutes(from: closeDates[index])
                days.append(.timeRange(openMinutes: open, closeMinutes: close))
            }
        }
        schedule = POPOSWeeklyHoursSchedule(days: days)
    }

    private func copyMondayToWeekdays() {
        applyDay(1, to: 1...5)
    }

    private func copyMondayToAllDays() {
        applyDay(1, to: 0...6)
    }

    private func applyDay(_ source: Int, to range: ClosedRange<Int>) {
        for index in range {
            dayModes[index] = dayModes[source]
            openDates[index] = openDates[source]
            closeDates[index] = closeDates[source]
        }
    }
}
