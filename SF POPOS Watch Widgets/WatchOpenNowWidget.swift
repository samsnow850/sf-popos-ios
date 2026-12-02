//
//  WatchOpenNowWidget.swift
//  SF POPOS Watch Widgets
//

import SwiftUI
import WidgetKit

struct WatchOpenNowProvider: TimelineProvider {
    func placeholder(in context: Context) -> WatchWidgetEntry { WatchWidgetData.entry(at: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (WatchWidgetEntry) -> Void) {
        completion(WatchWidgetData.entry(at: Date()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<WatchWidgetEntry>) -> Void) {
        completion(WatchWidgetData.timeline())
    }
}

struct WatchOpenNowWidget: Widget {
    let kind = "WatchOpenNowWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WatchOpenNowProvider()) { entry in
            WatchOpenNowView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("watch.widget.open_now".localized)
        .description("watch.widget.open_now.desc".localized)
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct WatchOpenNowView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WatchWidgetEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: Double(entry.open.count), in: 0...Double(max(entry.totalPlaces, 1))) {
                Image(systemName: "leaf.fill")
            } currentValueLabel: {
                Text("\(entry.open.count)")
            }
            .gaugeStyle(.accessoryCircular)

        case .accessoryCorner:
            Text("\(entry.open.count)")
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .widgetCurvesContent()
                .widgetLabel {
                    Text("watch.widget.open_now".localized)
                }

        case .accessoryInline:
            Label("watch.widget.open_count".localized(with: entry.open.count), systemImage: "leaf.fill")

        default:
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Image(systemName: "leaf.fill")
                    Text("watch.widget.open_count".localized(with: entry.open.count))
                        .fontWeight(.semibold)
                }
                .font(.caption)
                .widgetAccentable()

                if entry.open.isEmpty {
                    Text("watch.widget.nothing_open".localized)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(entry.open.prefix(2)) { place in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(place.name).font(.caption).lineLimit(1)
                            Text(place.summary).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
