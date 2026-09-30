//
//  WeeklyHoursToggleEditor.swift
//  SF POPOS
//
//  Shared weekly hours UI for contribute + admin flows.
//

import SwiftUI
import POPOSShared

private enum DayHoursMode: Int, CaseIterable, Identifiable {
    case closed
    case hours
    case open24

    var id: Int { rawValue }
}

/// Weekly hours editor: one row per day with a clear Closed / Hours / 24h menu
/// (no nested open/closed toggles).
struct WeeklyHoursToggleEditor: View {
    @Binding var schedule: POPOSWeeklyHoursSchedule
    var isEnabled: Bool = true

    @State private var modes: [DayHoursMode] = Array(repeating: .closed, count: 7)
    @State private var openDates: [Date] = Array(repeating: POPOSWeeklyHoursSchedule.date(fromMinutes: 9 * 60), count: 7)
    @State private var closeDates: [Date] = Array(repeating: POPOSWeeklyHoursSchedule.date(fromMinutes: 17 * 60), count: 7)
    @State private var isSyncingFromSchedule = false

    private let accent = Color(red: 0.18, green: 0.48, blue: 0.31)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("hours.editor.hint".localized)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { index in
                    dayRow(index: index)
                    if index < 6 {
                        Divider().padding(.leading, 16)
                    }
                }
            }
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            copyActions
        }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.55)
        .onAppear { loadFromSchedule() }
        .onChange(of: schedule) { _, _ in
            loadFromSchedule()
        }
    }

    private var copyActions: some View {
        Menu {
            Button("hours.editor.copy_weekdays".localized) {
                applyDay(1, to: 1...5)
                commitToSchedule()
            }
            Button("hours.editor.copy_all".localized) {
                applyDay(1, to: 0...6)
                commitToSchedule()
            }
        } label: {
            Label("hours.editor.copy_menu".localized, systemImage: "doc.on.doc")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .tint(accent)
        .disabled(!isEnabled)
    }

    @ViewBuilder
    private func dayRow(index: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                Text(localizedDayName(index))
                    .font(.body.weight(.semibold))
                    .frame(width: 96, alignment: .leading)

                Spacer(minLength: 8)

                Menu {
                    ForEach(DayHoursMode.allCases) { mode in
                        Button {
                            setMode(mode, for: index)
                        } label: {
                            if modes[index] == mode {
                                Label(statusTitle(mode), systemImage: "checkmark")
                            } else {
                                Text(statusTitle(mode))
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(statusSummary(for: index))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(modes[index] == .closed ? .secondary : .primary)
                            .multilineTextAlignment(.trailing)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color(.tertiarySystemFill))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .disabled(!isEnabled)
            }

            if modes[index] == .hours {
                HStack(spacing: 12) {
                    timeField(
                        label: "hours.editor.opens".localized,
                        date: Binding(
                            get: { openDates[index] },
                            set: {
                                openDates[index] = $0
                                commitToSchedule()
                            }
                        )
                    )
                    Image(systemName: "arrow.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .padding(.top, 18)
                    timeField(
                        label: "hours.editor.closes".localized,
                        date: Binding(
                            get: { closeDates[index] },
                            set: {
                                closeDates[index] = $0
                                commitToSchedule()
                            }
                        )
                    )
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func timeField(label: String, date: Binding<Date>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            DatePicker(
                "",
                selection: date,
                displayedComponents: .hourAndMinute
            )
            .labelsHidden()
            .datePickerStyle(.compact)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func localizedDayName(_ index: Int) -> String {
        let keys = [
            "day.sunday", "day.monday", "day.tuesday", "day.wednesday",
            "day.thursday", "day.friday", "day.saturday"
        ]
        return keys[index].localized
    }

    private func statusTitle(_ mode: DayHoursMode) -> String {
        switch mode {
        case .closed: return "hours.editor.status.closed".localized
        case .hours: return "hours.editor.status.hours".localized
        case .open24: return "hours.editor.status.open_24".localized
        }
    }

    private func statusSummary(for index: Int) -> String {
        switch modes[index] {
        case .closed:
            return "hours.editor.status.closed".localized
        case .open24:
            return "hours.editor.status.open_24".localized
        case .hours:
            let open = POPOSWeeklyHoursSchedule.formatMinutes(
                POPOSWeeklyHoursSchedule.minutes(from: openDates[index])
            )
            let close = POPOSWeeklyHoursSchedule.formatMinutes(
                POPOSWeeklyHoursSchedule.minutes(from: closeDates[index])
            )
            return "\(open)–\(close)"
        }
    }

    private func setMode(_ mode: DayHoursMode, for index: Int) {
        modes[index] = mode
        commitToSchedule()
    }

    private func loadFromSchedule() {
        isSyncingFromSchedule = true
        defer { isSyncingFromSchedule = false }
        for index in 0..<7 {
            switch schedule.days[index] {
            case .closed:
                modes[index] = .closed
            case .open24Hours:
                modes[index] = .open24
            case .timeRange(let open, let close):
                modes[index] = .hours
                openDates[index] = POPOSWeeklyHoursSchedule.date(fromMinutes: open)
                closeDates[index] = POPOSWeeklyHoursSchedule.date(fromMinutes: close)
            }
        }
    }

    private func commitToSchedule() {
        guard !isSyncingFromSchedule else { return }
        var days: [POPOSDayHours] = []
        for index in 0..<7 {
            switch modes[index] {
            case .closed:
                days.append(.closed)
            case .open24:
                days.append(.open24Hours)
            case .hours:
                let open = POPOSWeeklyHoursSchedule.minutes(from: openDates[index])
                let close = POPOSWeeklyHoursSchedule.minutes(from: closeDates[index])
                days.append(.timeRange(openMinutes: open, closeMinutes: close))
            }
        }
        schedule = POPOSWeeklyHoursSchedule(days: days)
    }

    private func applyDay(_ source: Int, to range: ClosedRange<Int>) {
        for index in range {
            modes[index] = modes[source]
            openDates[index] = openDates[source]
            closeDates[index] = closeDates[source]
        }
    }
}
