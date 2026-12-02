//
//  WatchSavedWidget.swift
//  SF POPOS Watch Widgets
//

import SwiftUI
import WidgetKit

struct WatchSavedWidget: Widget {
    let kind = "WatchSavedWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WatchOpenNowProvider()) { entry in
            WatchSavedView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("watch.widget.saved".localized)
        .description("watch.widget.saved.desc".localized)
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct WatchSavedView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WatchWidgetEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: Double(entry.savedOpenCount), in: 0...Double(max(entry.saved.count, 1))) {
                Image(systemName: "heart.fill")
            } currentValueLabel: {
                Text("\(entry.savedOpenCount)")
            }
            .gaugeStyle(.accessoryCircular)

        case .accessoryInline:
            Label(
                entry.saved.isEmpty
                    ? "watch.widget.no_saved".localized
                    : "watch.widget.saved_open".localized(with: entry.savedOpenCount, entry.saved.count),
                systemImage: "heart.fill"
            )

        default:
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Image(systemName: "heart.fill")
                    Text(entry.saved.isEmpty
                         ? "watch.widget.no_saved".localized
                         : "watch.widget.saved_open".localized(with: entry.savedOpenCount, entry.saved.count))
                        .fontWeight(.semibold)
                }
                .font(.caption)
                .widgetAccentable()

                ForEach(entry.saved.prefix(2)) { place in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(place.name).font(.caption).lineLimit(1)
                        Text(place.summary).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
