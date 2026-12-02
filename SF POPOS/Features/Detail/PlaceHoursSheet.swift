import POPOSShared
import SwiftUI

struct PlaceHoursDay: Identifiable {
    let id: String
    let hours: String
    let isToday: Bool

    var title: String { "day.\(id.lowercased())".localized }

    static func week(hours: String, permanentlyClosed: Bool, date: Date = .now) -> [Self] {
        let values = POPOSHoursStatus.dayValues(hours)
        let weekday = POPOSHoursStatus.sanFranciscoCalendar.component(.weekday, from: date)
        return (1...7).map { offset in
            let index = offset % 7
            let day = POPOSWeeklyHoursSchedule.dayNames[index]
            let value: POPOSDayHours? = permanentlyClosed ? .closed : values[index]
            let text: String
            switch value {
            case .closed?: text = "status.closed".localized
            case .open24Hours?: text = "status.open_24_7".localized
            case let .some(hours): text = localizeHours(POPOSWeeklyHoursSchedule.allClosed.displayString(for: hours))
            case nil: text = "status.hours_unknown".localized
            }
            return Self(id: day, hours: text, isToday: index == weekday - 1)
        }
    }
}

struct PlaceHoursRow: View {
    let day: PlaceHoursDay
    let todayColor: Color

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(day.title)
                .foregroundStyle(day.isToday ? todayColor : .primary)
            Spacer(minLength: 0)
            Text(day.hours)
                .foregroundStyle(day.isToday ? todayColor : .secondary)
                .multilineTextAlignment(.trailing)
        }
        .fontWeight(day.isToday ? .semibold : .regular)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(day.isToday ? .isSelected : [])
    }
}

struct PlaceHoursSheet: View {
    let placeName: String
    let days: [PlaceHoursDay]
    let todayColor: Color
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(days) { day in
                        PlaceHoursRow(day: day, todayColor: todayColor)
                    }
                } header: {
                    Text(placeName).textCase(nil)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .navigationTitle("detail.hours".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("button.done".localized, systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                        .accessibilityIdentifier("place-hours-close")
                }
            }
        }
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(420), .large])
        .presentationDragIndicator(.visible)
        .presentationContentInteraction(.scrolls)
    }
}
